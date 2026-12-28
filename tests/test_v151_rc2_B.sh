#!/bin/bash
# Release candidate 2: where the cover shield sends probes, the Web UI after a restart of
# the server and on a full disk, and the bot welcome in an administrator group.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${T:?}"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$CONFIG_DIR"
SCRIPT="${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
trap 'rm -rf "${T:?}"' EXIT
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$(tail -c 400 <<< "$3")" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$(tail -c 400 <<< "$3")" ;; *) check "$1" no no ;; esac; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }

check_root() { :; }
docker() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
curl() { return 1; }
timeout() { shift; "$@"; }
telegram_service_running() { return 0; }
get_public_ip() { echo 203.0.113.1; }
# What the site in s_client answers: "ok", "other" (certificate), "refuse", "dead", "old" (openssl)
SITE=ok
openssl() {
    [ "$1" = s_client ] || { command openssl "$@"; return; }
    cat >/dev/null; echo "$*" >> "$T/openssl"
    case "$SITE" in
        ok) printf 'CONNECTED(00000003)\n-----BEGIN CERTIFICATE-----\n' ;;
        other) printf 'verify error:num=62:hostname mismatch\nCONNECTED(00000003)\n-----BEGIN CERTIFICATE-----\n' ;;
        refuse) printf 'CONNECTED(00000003)\nssl/tls alert handshake failure\n'; return 1 ;;
        old) printf 'unknown option -verify_hostname\nusage: s_client args\n'; return 1 ;;
        *) printf 'connect:errno=111\n'; return 1 ;;
    esac
}
printf 'ann|0123456789abcdef0123456789abcdef|1700000000|true|0|0|0|0||\n' > "$SECRETS_FILE"
load_secrets
settings() {
    printf "%s\n" "PROXY_PORT='443'" "PROXY_DOMAIN='www.cover.example, two.example'" "MASKING_ENABLED='true'" "MASKING_HOST=''" \
        "MASKING_PORT='443'" "UNKNOWN_SNI_ACTION='mask'" "COVER_SHIELD_ENABLED='false'" "COVER_PREV_MASK=''" \
        "COVER_FALLBACK_TARGET='https://cloudflare.com'" "$@" > "$SETTINGS_FILE"
    load_settings
}
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g'; exit "${PIPESTATUS[0]}"); RC=$?; }
# The site and port for a probe with the name of the first cover domain: mask_host, or
# without it the engine uses the domain itself
engine() {
    quiet load_settings; quiet _render_telemt_config "$T/engine.toml"
    local _site; _site=$(sed -n 's/^mask_host = "\(.*\)"/\1/p' "$T/engine.toml")
    [ -n "$_site" ] || _site=$(sed -n 's/^tls_domain = "\(.*\)"/\1/p' "$T/engine.toml")
    printf '%s ' "$_site"; sed -n 's/^mask_port = //p' "$T/engine.toml"
}
OLD_ON="COVER_SHIELD_ENABLED='true'" # as v1.5 left it: no MASKING_HOST, target cloudflare.com

echo "Cover shield: the site"
settings; cli cover-shield on
check "on without a site works" 0 "$RC"
check "and uses the cover domain" "www.cover.example 443" "$(engine)"
has "and says so" "forwarded to www.cover.example:443" "$OUT"
hasnt "without a warning" "gives the proxy away" "$OUT"
quiet cli_main domain-pool new.example
check "it follows a new cover domain" "new.example 443" "$(engine)"
settings; cli cover-shield on https://site.example:8443
check "a given site is used" "site.example 8443" "$(engine)"
cli cover-shield off; check "off goes back" "www.cover.example 443" "$(engine)"
cli cover-shield status; has "status names the site for the next time" "Fallback Site: site.example:8443" "$OUT"
cli cover-shield on; check "which on without a site uses again" "site.example 8443" "$(engine)"
settings; cli cover-shield on https://cloudflare.com; cli cover-shield off; cli cover-shield on
check "also when the admin chose cloudflare.com" "cloudflare.com 443" "$(engine)"
settings "MASKING_HOST='127.0.0.1'" "MASKING_PORT='8443'"; cli cover-shield on
check "a site from mask-backend stays" "127.0.0.1 8443" "$(engine)"
settings "MASKING_ENABLED='false'" "UNKNOWN_SNI_ACTION='drop'"; cli cover-shield on; cli cover-shield off; load_settings
check "off brings the settings from before back" "false drop" "$MASKING_ENABLED $UNKNOWN_SNI_ACTION"

echo "Cover shield: turned on by v1.5"
SITE=refuse
settings "$OLD_ON"; quiet save_settings
check "an update changes nothing" "cloudflare.com 443" "$(engine)"
cli cover-shield status
has "status names the real site" "forwarded to cloudflare.com:443" "$OUT"
has "also in the other line" "Fallback Site: cloudflare.com:443" "$OUT"
has "and warns" "Probes go to cloudflare.com:443, which refuses the TLS handshake when a censor asks for www.cover.example" "$OUT"
has "with the way out" "mtproxymax mask-backend default" "$OUT"
for c in "decoy status" "honeypot status" "mask-backend"; do
    # shellcheck disable=SC2086
    cli $c; has "$c names the real site" "cloudflare.com:443" "$OUT"
done
cli verify; has "verify names the cause" "Probes go to cloudflare.com:443" "$OUT"
cli doctor; has "doctor warns" "Probes go to cloudflare.com:443" "$OUT"
SITE=other; cli cover-shield status; has "a certificate of another site is a warning" "shows the certificate of another site" "$OUT"
SITE=dead; cli cover-shield status; has "so is a dead site" "does not answer" "$OUT"
for SITE in ok old; do cli cover-shield status; hasnt "no warning when the answer is: $SITE" "Warning" "$OUT"; done
SITE=refuse; cli mask-backend default
check "the advised command moves the probes" "www.cover.example 443" "$(engine)"
load_settings; check "and leaves the shield on" true "$COVER_SHIELD_ENABLED"
: > "$T/openssl"; cli cover-shield status
hasnt "no warning then" "Warning" "$OUT"
check "and nobody is asked for it" "" "$(cat "$T/openssl")"
settings "$OLD_ON"; cli cover-shield on
check "turning it on again uses the cover domain" "www.cover.example 443" "$(engine)"
settings; cli cover-shield on https://bad.example; check "a site that refuses is still set" "0 bad.example 443" "$RC $(engine)"
has "with a warning" "Probes go to bad.example:443, which refuses" "$OUT"
settings "MASKING_ENABLED='false'" "MASKING_HOST='bad.example'"; cli cover-shield status
hasnt "no warning while nothing is forwarded" "gives the proxy away" "$OUT"

if command -v python3 >/dev/null 2>&1; then
    echo "Web UI: the address"
    _web_bind_check() { :; }; _check_not_redirected() { :; }; _web_server_kill() { :; }; _web_service_start() { :; }; _web_server_wait() { :; }
    settings; OUT=$(webui_start --bind ::1 --port 8440 2>&1)
    has "IPv6 has brackets" "http://[::1]:8440 " "$OUT"
    has "and a tunnel" "ssh -N -L 8440:[::1]:8440 root@" "$OUT"
    OUT=$(webui_start --bind 127.0.0.1 --port 8440 2>&1)
    has "IPv4 has none" "http://127.0.0.1:8440 " "$OUT"
    has "and its tunnel" "ssh -N -L 8440:127.0.0.1:8440 root@" "$OUT"

    echo "Web UI: the page and the full disk"
    _webui_write_server
    printf '%064d' 7 > "$T/token"; chmod 600 "$T/token"
    cat > "$T/ask.py" <<'PY'
import http.client, os, resource, socket, subprocess, sys, time
t, server = sys.argv[1:]
with socket.socket() as s:
    s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
env = dict(os.environ, MTPROXYMAX_CLI="/bin/false", MTPROXYMAX_INSTALL_DIR=t + "/app", MTPROXYMAX_WEBUI_TOKEN_FILE=t + "/token", MTPROXYMAX_WEBUI_PORT=str(port),
           MTPROXYMAX_SETTINGS_FILE=t + "/app/settings.conf", MTPROXYMAX_SECRETS_FILE=t + "/app/secrets.conf", MTPROXYMAX_AUDIT_LOG=t + "/app/audit.log")
# No file can grow, as on a full disk
p = subprocess.Popen([sys.executable, "-I", server], env=env, stderr=subprocess.DEVNULL, preexec_fn=lambda: resource.setrlimit(resource.RLIMIT_FSIZE, (0, 0)))
def ask(path):
    c = http.client.HTTPConnection("127.0.0.1", port, timeout=20)
    try:
        c.request("GET", path, headers={"X-MTProxyMax-Token": "7".zfill(64)})
        r = c.getresponse(); return r.status, r.read().decode()
    except (OSError, http.client.HTTPException) as e:
        return 0, type(e).__name__
try:
    for _ in range(100):
        try: socket.create_connection(("127.0.0.1", port), 1).close(); break
        except OSError: time.sleep(0.1)
    print(*ask("/api/export?format=csv"))
    open(t + "/page.js", "w").write(ask("/")[1].split("<script>")[1].split("</script>")[0])
finally:
    p.kill(); p.wait()
PY
    has "an export on a full disk gets an answer" "500 {\"error\": \"Could not write the report (is the disk full?)" "$(python3 -I "$T/ask.py" "$T" "$INSTALL_DIR/webui_server.py")"
    # The functions of the page, in a page that is hardly there
    if command -v node >/dev/null 2>&1; then
        cat > "$T/run.js" <<'JS'
const code = require('fs').readFileSync(process.argv[2], 'utf8');
const el = () => new Proxy(function () {}, { get: (t, k) => k in t ? t[k] : k === Symbol.toPrimitive ? () => '' : (t[k] = el()), set: (t, k, v) => (t[k] = v, true), apply: () => el() });
const nodes = {}, document = { getElementById: id => nodes[id] || (nodes[id] = el()), querySelectorAll: () => [], createElement: el, createElementNS: el, addEventListener() {} };
globalThis.Option = function () {};
const asked = [], answers = { output: '' };
const fetch = async (path, o) => { asked.push(path); return { ok: true, status: 200, json: async () => path === '/api/action' ? answers : path === '/api/users' ? { native: [], web: [] } : path.startsWith('/api/traffic') ? { users: [], daily: [], download: 0, upload: 0 } : { vouchers: [], backups: [], lines: [] } }; };
const test = `
const said = [];
say = (text, bad) => said.push(text);
drawDays = drawLive = renderUsers = () => {};
(async () => {
  const at = (t, n) => ({ t, engines: { 9090: { in: n, out: n * 10, conns: 3 } } }), last = () => LIVE[LIVE.length - 1];
  addLive(at(500, 1000), 1000); addLive(at(505, 1500), 6000);
  console.log('rate', last().down, last().up);
  addLive(at(505, 1500), 7000);
  console.log('cached', LIVE.length);
  addLive(at(50, 10), 12000);
  console.log('restarted', LIVE.length, last().conns, last().down, lastLive.t);
  addLive(at(55, 110), 17000);
  console.log('again', last().down, last().up);
  UNLOCKED = true;
  for (const name of ['users', 'overview']) { asked.length = 0; TAB = name; await loadTab(); console.log(name, asked.join(' ')); }
  for (const name of ['users', 'overview', 'vouchers']) { asked.length = 0; TAB = name; await refreshAll(); console.log('refresh', name, asked.filter(p => p === '/api/users').length); }
  said.length = 0; TAB = 'users'; answers.output = 'WEB access saved for w.\\nNo WEB user is left, so the WEB endpoint is off. More'; await doAction('web_remove', 'w');
  answers.output = 'WEB access saved for w.'; await doAction('web_remove', 'w');
  console.log('said', JSON.stringify(said));
})();`;
new Function('document', 'fetch', 'asked', 'answers', 'sessionStorage', 'location', 'window', 'addEventListener', 'navigator', code + test)(
  document, fetch, asked, answers, { getItem: () => '', setItem() {}, removeItem() {} }, { hash: '' }, { addEventListener() {} }, () => {}, {});
JS
        OUT=$(node "$T/run.js" "$T/page.js" 2>&1)
        has "live: the rate" "rate 1000 100" "$OUT"
        has "live: a cached answer is no new point" "cached 2" "$OUT"
        has "live: after a restart of the server the numbers go on" "restarted 3 3 null 50" "$OUT"
        has "live: and so does the rate" "again 200 20" "$OUT"
        has "Users asks for the users" "users /api/summary /api/users" "$OUT"
        has "Overview renews the cards too" "overview /api/summary /api/users /api/traffic" "$OUT"
        has "Refresh asks only once" "refresh users 1
refresh overview 1
refresh vouchers 1" "$OUT"
        has "the page says that the WEB endpoint is off, and nothing else" 'said ["No WEB user is left, so the WEB endpoint is off. More"]' "$OUT"
    fi
fi

echo "Bot: the welcome in an administrator group"
G=-100777
telegram_generate_service_script
(
    sed '/^exec 7>/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh" > "$T/functions.sh"
    source "$T/functions.sh"
    set +e
    printf '%s\n' "TELEGRAM_CHAT_ID='$G'" "TELEGRAM_BOT_TOKEN='1:x'" "TELEGRAM_ENABLED='true'" > "$SETTINGS_FILE"
    load_tg_settings
    _TG_GROUP_ADMINS["$G"]=" 111 "
    tg_send_to_kb() { printf 'text %s\nkeyboard <%s>\n' "${2:0:200}" "$3"; }
    welcome() { _TG_FROM="$2" _TG_LANG=fa; echo "$3"; _process_cmd 1 "$1" "/start"; }
    welcome $G 444 member; welcome $G 111 administrator; welcome -100888 444 elsewhere; welcome 444 444 private
) > "$T/bot" 2>/dev/null
OUT=$(sed -n '/^member/,/^administrator/p' "$T/bot")
has "a member gets the welcome in his language" "خوش آمدید" "$OUT"
has "without buttons that would be refused" "keyboard <>" "$OUT"
for c in administrator elsewhere private; do has "buttons stay: $c" '"callback_data":"m"' "$(sed -n "/^$c/,/^keyboard/p" "$T/bot")"; done

echo ""
echo "Tests: ${TESTS_RUN}, failed: ${TESTS_FAILED}"
[ "$TESTS_FAILED" -eq 0 ]
