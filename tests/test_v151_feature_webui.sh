#!/bin/bash
# Web UI pages for traffic, vouchers and backups: what the server gives, to whom, and
# that it runs the same commands as the menu.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ] ||
    { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]:-0}" -lt 2 ]; }; then
    echo "SKIP: bash 4.2+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi
command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 required" >&2; exit 0; }

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/server" CONFIG_DIR="$TEST_ROOT/server/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"
SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"

# The real commands, without root and engine
cat > "$TEST_ROOT/cli" <<CLI
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$TEST_ROOT/calls"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
set +e
check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
cli_main "\$@"
CLI
chmod 700 "$TEST_ROOT/cli"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
set +e
check_root() { :; }
save_settings
SECRETS_LABELS=(alice) SECRETS_KEYS=(00000000000000000000000000000001) SECRETS_CREATED=(1) SECRETS_ENABLED=(true)
printf -v TODAY '%(%Y-%m-%d)T' -1
printf '*|%s|5|70\nalice|%s|5|70\n' "$TODAY" "$TODAY" > "$INSTALL_DIR/relay_stats/daily_traffic_now"
token=$(webui_ensure_token)
_webui_write_server
echo outside > "$TEST_ROOT/secret"
printf 'the backup' > "$INSTALL_DIR/backups/mtproxymax-v1-20260105-000000.tar.gz"
ln -s "$TEST_ROOT/secret" "$INSTALL_DIR/backups/mtproxymax-link.tar.gz"
echo no > "$INSTALL_DIR/backups/notes.txt"

cat > "$TEST_ROOT/test.py" <<'PY'
import hashlib, base64, http.client, json, os, re, socket, subprocess, sys, threading, time
root, token, server = sys.argv[1:4]
install = root + "/server"
failed = total = 0


def check(name, want, got):
    global failed, total
    total += 1
    if want == got:
        print("  PASS  " + name)
    else:
        failed += 1
        print("  FAIL  %s (want=%r got=%r)" % (name, want, got))


# A pretend engine on a free port
import http.server
class Engine(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        body = ('telemt_uptime_seconds 5\n'
                'telemt_user_octets_from_client_total{user="alice"} 100\n'
                'telemt_user_octets_from_client_total{user="bob"} 11\n'
                'telemt_user_octets_to_client_total{user="alice"} 2000\n'
                'telemt_user_connections_current{user="alice"} 3\n').encode()
        self.send_response(200); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
engine = http.server.HTTPServer(("127.0.0.1", 0), Engine)
threading.Thread(target=engine.serve_forever, daemon=True).start()
with open(install + "/settings.conf", "a") as f:
    f.write("PROXY_METRICS_PORT='%d'\n" % engine.server_port)

with socket.socket() as s:
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
env = dict(os.environ, MTPROXYMAX_CLI=root + "/cli", MTPROXYMAX_INSTALL_DIR=install, MTPROXYMAX_CONFIG_DIR=install + "/mtproxy",
           MTPROXYMAX_SETTINGS_FILE=install + "/settings.conf", MTPROXYMAX_SECRETS_FILE=install + "/secrets.conf",
           MTPROXYMAX_AUDIT_LOG=install + "/audit.log", MTPROXYMAX_BACKUP_DIR=install + "/backups",
           MTPROXYMAX_WEBUI_TOKEN_FILE=install + "/.webui_token", MTPROXYMAX_WEBUI_PORT=str(port), MTPROXYMAX_NO_HELP="true")
process = subprocess.Popen([sys.executable, "-I", server], env=env)
try:
    for _ in range(100):
        try:
            socket.create_connection(("127.0.0.1", port), 1).close()
            break
        except OSError:
            time.sleep(0.1)

    def ask(path, body=None, key=token, method=None):
        c = http.client.HTTPConnection("127.0.0.1", port, timeout=120)
        headers = {"X-MTProxyMax-Token": key} if key else {}
        c.request(method or ("GET" if body is None else "POST"), path, None if body is None else json.dumps(body), headers)
        r = c.getresponse()
        data = r.read()
        c.close()
        return r.status, r.headers, data

    def act(**body):
        status, _, data = ask("/api/action", body)
        return status, json.loads(data)

    def text(path):
        try:
            with open(path) as f:
                return f.read()
        except OSError:
            return ""

    # The page
    status, headers, page = ask("/", key=None)
    page = page.decode()
    script = page.split("<script>")[1].split("</script>")[0]
    csp = headers["Content-Security-Policy"]
    check("the page is served", 200, status)
    check("the policy allows its script", True, base64.b64encode(hashlib.sha256(script.encode()).digest()).decode() in csp)
    check("and no other one", (1, True, False), (page.count("<script"), "default-src 'none'" in csp, "unsafe-eval" in csp))
    check("no code in the attributes, which the policy would block", [], re.findall(r"<[^>]*\son[a-z]+\s*=", page))
    check("it names the restore command for both kinds of files", (True, True), ("mtproxymax restore &lt;file&gt;" in page, "mtproxymax backup restore-encrypted &lt;file&gt;" in page))
    check("nothing comes from outside", [], [u for u in re.findall(r"(?:src|href)=[\"'](?!#)[^\"']+", page)])

    for path in ("/api/live", "/api/traffic", "/api/vouchers", "/api/backups", "/api/backup?name=mtproxymax-v1-20260105-000000.tar.gz"):
        check("needs the token: " + path.split("?")[0], 401, ask(path, key=None)[0])
    check("a token in the address does not count", 401, ask("/api/backups?token=" + token, key=None)[0])
    check("actions need it too", 401, ask("/api/action", {"action": "backup_create"}, key=None)[0])

    # Traffic
    live = json.loads(ask("/api/live")[2])
    check("the live numbers are the sums of the engine", {str(engine.server_port): {"in": 111, "out": 2000, "conns": 3}}, live["engines"])
    status, _, data = ask("/api/traffic?days=7&user=")
    data = json.loads(data)
    check("the days of the server", (200, 70, 5), (status, data["download"], data["upload"]))
    for bad in ("days=0", "days=91", "days=x", "days=7&user=no%7Cbody", "days=7&user=nobody", "days=7&user=--json"):
        check("refused: " + bad, 400, ask("/api/traffic?" + bad)[0])

    # Vouchers
    status, answer = act(action="voucher_create", count="2", quota="5G", days="30", conns="3", ips="2")
    codes = answer.get("codes", [])
    check("two vouchers are made", (200, 2), (status, len(codes)))
    vouchers = json.loads(ask("/api/vouchers")[2])["vouchers"]
    check("and listed", sorted(codes), sorted(v["code"] for v in vouchers))
    check("with their limits", (5 * 1024 ** 3, 30, 3, 2), tuple(vouchers[0][k] for k in ("quota", "days", "conns", "ips")))
    before = text(install + "/vouchers.conf")
    good = dict(count="1", quota="5G", days="30", conns="3", ips="2")
    for name, value in (("count", "0"), ("count", "51"), ("count", ""), ("quota", "-5"), ("quota", "5G|x"), ("days", "1;id"), ("conns", "-1"), ("ips", "--help"), ("days", "\u0663")):
        check("refused: %s %r" % (name, value), 400, act(action="voucher_create", **dict(good, **{name: value}))[0])
    check("and nothing is written", before, text(install + "/vouchers.conf"))
    check("revoke", 200, act(action="voucher_revoke", code=codes[0])[0])
    check("only that one goes", [codes[1]], [v["code"] for v in json.loads(ask("/api/vouchers")[2])["vouchers"] if v["state"] != "REVOKED"])
    check("a wrong code is refused", 400, act(action="voucher_revoke", code="../x")[0])
    log = text(install + "/audit.log")
    check("both are in the audit log", (True, True), ("voucher create" in log, "voucher revoke " + codes[0] in log))

    # Backups
    names = lambda: [b["name"] for b in json.loads(ask("/api/backups")[2])["backups"]]
    first = "mtproxymax-v1-20260105-000000.tar.gz"
    check("only backups are listed, no links", [first], names())
    status, headers, data = ask("/api/backup?name=" + first)
    check("a download", (200, b"the backup", 'attachment; filename="%s"' % first), (status, data, headers["Content-Disposition"]))
    for bad in ("../settings.conf", "notes.txt", "mtproxymax-link.tar.gz", "%2Fetc%2Fpasswd", "", first + "%00", "..%2Fbackups%2F" + first):
        check("no download: " + bad, 404, ask("/api/backup?name=" + bad)[0])
    check("downloads are in the audit log", True, "backup %s downloaded" % first in text(install + "/audit.log"))
    status, answer = act(action="backup_create")
    check("a new backup", (200, 2), (status, len(names())))
    check("restore is not offered", 400, act(action="backup_restore", name=first)[0])

    # A slave takes its users from the master
    with open(install + "/settings.conf", "a") as f:
        f.write("REPLICATION_ROLE='slave'\n")
    with open(install + "/.replicated_files", "w") as f:
        f.write("vouchers.conf\n")
    before = text(install + "/vouchers.conf")
    status, answer = act(action="voucher_create", **good)
    check("a slave refuses new vouchers", (400, True), (status, bool(answer["error"])))
    check("and keeps its file", before, text(install + "/vouchers.conf"))
finally:
    process.terminate()
    process.wait()
print("\nRan %d checks, %d failed" % (total, failed))
sys.exit(failed > 0)
PY
echo "Web UI: traffic, vouchers, backups"
echo secret > "$TEST_ROOT/mtproxymax-v1.tar.gz.enc"
answer=$(restore_backup "$TEST_ROOT/mtproxymax-v1.tar.gz.enc" < /dev/null 2>&1)
if [[ "$answer" == *"backup restore-encrypted $TEST_ROOT/mtproxymax-v1.tar.gz.enc"* ]]; then
    echo "  PASS  restore names the command for an encrypted file"
else
    echo "  FAIL  restore names the command for an encrypted file"
    exit 1
fi
env -u http_proxy -u https_proxy python3 -I "$TEST_ROOT/test.py" "$TEST_ROOT" "$token" "$INSTALL_DIR/webui_server.py"
