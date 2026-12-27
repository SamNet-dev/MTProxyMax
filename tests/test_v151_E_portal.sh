#!/bin/bash
# Portal pages are fresh after every user change, old pages go away, and the two web servers
# never touch a foreign process.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'kill $(cat "$TEST_ROOT"/server/webui.pid "$TEST_ROOT"/server/portal/portal.pid 2>/dev/null) 2>/dev/null; rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/server" CONFIG_DIR="$TEST_ROOT/server/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"

SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
set +e

TESTS_RUN=0
TESTS_FAILED=0
check() {
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$2" = "$3" ]; then
        printf '  PASS  %s\n' "$1"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (want=%q got=%q)\n' "$1" "$2" "$3"
    fi
}
has() { if grep -c -- "$1" "$2" >/dev/null 2>&1; then echo yes; else echo no; fi; }
there() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }

check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
restart_proxy_container() { return 0; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }

echo "Portal and Web UI"
if ! command -v python3 >/dev/null 2>&1; then echo "SKIP: python3 is required"; exit 0; fi

detect_init_system() { echo none; }
# On the PC of a developer there is nothing to clean up
SYSTEMD_DIR="$TEST_ROOT/systemd" INITD_DIR="$TEST_ROOT/init.d"
page() { echo "$PORTAL_WWW/u/$(_sha256_hex "$1").json"; }
state() { sed -n 's/^ *"status": "\([A-Za-z]*\)".*/\1/p' "$(page "$1")" 2>/dev/null; }
free_port() { python3 -I -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }

for i in 1 2 3; do quiet secret_add "u$i" "$(key "$i")" true; done
quiet cli_main portal enable
check "enable writes a page for every user" Active "$(state "$(key 1)")"
check "the page is valid JSON" u1 "$(python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1]))["label"])' "$(page "$(key 1)")")"

quiet cli_main secret disable u1
check "a disabled user is shown at once" Disabled "$(state "$(key 1)")"
quiet cli_main secret setlimit u2 expires 2020-01-01
check "an expired user is shown as expired" Expired "$(state "$(key 2)")"
quiet cli_main secret rotate u3
check "the page of an old key is deleted" no "$(there "$(page "$(key 3)")")"
new=$(grep '^u3|' "$SECRETS_FILE" | cut -d'|' -f2)
check "the new key has a page" Active "$(state "$new")"
quiet cli_main secret add u4 "$(key 4)"
quiet cli_main secret remove u4
check "a removed user has no page" no "$(there "$(page "$(key 4)")")"

sed -i 's/^u1|/u-one|/' "$SECRETS_FILE"
load_secrets
SECRETS_NOTES[0]='unsaved'
_refresh_portal
check "refreshing does not touch unsaved changes" unsaved "${SECRETS_NOTES[0]}"

rm -f "$INSTALL_DIR/.public_ip"
get_public_ip() { return 1; }
quiet portal_export_data
check "without an address there is no broken link" yes "$(has '"link": ""' "$(page "$(key 1)")")"
echo 203.0.113.7 > "$INSTALL_DIR/.public_ip"; touch -t 202001010000 "$INSTALL_DIR/.public_ip"
quiet portal_export_data
check "the last known address is used when the lookup fails" yes "$(has 'server=203.0.113.7&' "$(page "$(key 1)")")"

# ── Report ───────────────────────────────────────────────────
load_secrets
quiet run_export_report csv "$TEST_ROOT/report.csv"
check "the report knows expired users" yes "$(has '^u2,.*EXPIRED' "$TEST_ROOT/report.csv")"

# ── The server ───────────────────────────────────────────────
port=$(free_port)
quiet cli_main portal serve "$port" --bind 127.0.0.1
check "portal serve works" 0 "$?"
check "it runs" yes "$(if portal_is_running; then echo yes; fi)"
check "the port and address are saved" "$port 127.0.0.1" "$(load_settings; echo "$PORTAL_PORT $PORTAL_BIND")"
quiet cli_main portal serve "$port" --bind 203.0.113.9
check "an address of another server is an error" 1 "$?"
sleep 1
check "the portal that worked runs again" yes "$(if portal_is_running; then echo yes; fi)"
check "with its old address" 127.0.0.1 "$(load_settings; echo "$PORTAL_BIND")"
quiet cli_main portal disable
check "disable stops it" no "$(if portal_is_running; then echo yes; else echo no; fi)"
check "disable deletes all user pages" no "$(there "$PORTAL_WWW/u")"
quiet cli_main secret enable u-one
check "no new pages after that" no "$(there "$PORTAL_WWW/u")"

sleep 60 &
victim=$!
for file in "$PORTAL_PID_FILE" "$WEBUI_PID_FILE"; do echo "$victim" > "$file"; done
check "a reused PID is not the portal" no "$(if portal_is_running; then echo yes; else echo no; fi)"
quiet portal_stop
quiet webui_stop
check "stop does not kill another program" yes "$(if kill -0 "$victim" 2>/dev/null; then echo yes; fi)"
kill "$victim" 2>/dev/null

for option in --port --bind; do
    timeout 20 bash -c "MTPROXYMAX_SOURCE_ONLY=true source '$SCRIPT'; check_root() { :; }; webui_start $option" >/dev/null 2>&1
    check "webui start $option without a value is an error" 1 "$?"
done

if command -v curl >/dev/null 2>&1; then
    unset -f curl
    port=$(free_port)
    quiet webui_start --port "$port"
    token=$(cat "$WEBUI_TOKEN_FILE")
    ask() { curl -s -m 10 -H "X-MTProxyMax-Token: $1" "http://127.0.0.1:${port}/api/users"; }
    check "the Web UI shows the real status" "Active Expired" "$(ask "$token" | python3 -I -c 'import json, sys; print(*[u["status"] for u in json.load(sys.stdin)["native"]][:2])')"
    ask wrong >/dev/null
    ask wrong >/dev/null
    check "a wrong token is in the audit log, once a minute" 1 "$(grep -c 'webui | SECURITY: wrong admin token' "$_AUDIT_LOG")"
    quiet webui_stop
fi

# ── As a service ─────────────────────────────────────────────
detect_init_system() { echo systemd; }
id() { echo 0; }
mkdir -p "$SYSTEMD_DIR"
cp "$SCRIPT" "$INSTALL_DIR/mtproxymax" && chmod +x "$INSTALL_DIR/mtproxymax"
systemctl() { echo "$*" >> "$TEST_ROOT/systemctl"; }
quiet _web_service_start webui "Admin Web UI"
check "it is a service that starts at boot" yes "$(has '^enable mtproxymax-webui.service' "$TEST_ROOT/systemctl")"
check "the service runs the server in the foreground" yes "$(has "^ExecStart=/bin/bash $INSTALL_DIR/mtproxymax _run-webui" "$SYSTEMD_DIR/mtproxymax-webui.service")"
quiet webui_stop
check "stop removes it from the boot" yes "$(has '^disable --now mtproxymax-webui.service' "$TEST_ROOT/systemctl")"
check "and deletes the unit" no "$(there "$SYSTEMD_DIR/mtproxymax-webui.service")"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
