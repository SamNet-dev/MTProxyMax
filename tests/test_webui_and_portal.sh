#!/bin/bash
# Regression tests for Portal v2, Admin WebUI, Executive Report, QR Sheet, and WEB TUI/completion.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ] || \
   { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]:-0}" -lt 2 ]; }; then
    echo "SKIP: bash 4.2+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_TMPDIR=$(mktemp -d)
INSTALL_DIR="$TEST_TMPDIR/install"
mkdir -p "$INSTALL_DIR"

MTPROXYMAX_SOURCE_ONLY=true source "$(dirname "$0")/../mtproxymax.sh"
set +e
trap 'webui_stop 2>/dev/null; portal_stop 2>/dev/null; rm -rf "$TEST_TMPDIR"' EXIT

INSTALL_DIR="$TEST_TMPDIR/install"
CONFIG_DIR="$TEST_TMPDIR/mtproxy"
SETTINGS_FILE="${INSTALL_DIR}/settings.conf"
SECRETS_FILE="${INSTALL_DIR}/secrets.conf"
PORTAL_DIR="${INSTALL_DIR}/portal"
PORTAL_WWW="${PORTAL_DIR}/www"
PORTAL_DATA="${PORTAL_WWW}/data.json"
PORTAL_PID_FILE="${PORTAL_DIR}/portal.pid"
WEBUI_PID_FILE="${INSTALL_DIR}/webui.pid"
WEBUI_TOKEN_FILE="${INSTALL_DIR}/.webui_token"
_AUDIT_LOG="${INSTALL_DIR}/audit.log"

mkdir -p "$INSTALL_DIR" "$CONFIG_DIR" "$PORTAL_WWW"

get_public_ip() { echo "203.0.113.10"; }
get_cached_ip() { echo "203.0.113.10"; }
_qr_data_uri() { echo ""; }
check_root() { :; }
log_info() { :; }
log_success() { :; }
log_warn() { :; }
log_error() { echo "ERR: $*" >&2; }

TESTS_RUN=0
TESTS_FAILED=0

assert_ok() {
    local name="$1" rc="$2"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$rc" -eq 0 ]; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (rc=%s)\n' "$name" "$rc"
    fi
}

assert_eq() {
    local name="$1" want="$2" got="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$want" = "$got" ]; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (want=%q got=%q)\n' "$name" "$want" "$got"
    fi
}

assert_contains_text() {
    local name="$1" haystack="$2" needle="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    case "$haystack" in
        *"$needle"*)
            printf '  PASS  %s\n' "$name"
            ;;
        *)
            TESTS_FAILED=$((TESTS_FAILED + 1))
            printf '  FAIL  %s (missing %q)\n' "$name" "$needle"
            ;;
    esac
}

assert_not_contains_text() {
    local name="$1" haystack="$2" needle="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    case "$haystack" in
        *"$needle"*)
            TESTS_FAILED=$((TESTS_FAILED + 1))
            printf '  FAIL  %s (unexpected %q)\n' "$name" "$needle"
            ;;
        *)
            printf '  PASS  %s\n' "$name"
            ;;
    esac
}

echo "Portal v2, Admin WebUI, and Report regression tests"

PROXY_PORT=443
PROXY_DOMAIN="cloudflare.com"
MASKING_ENABLED="true"
TELEGRAM_SERVER_LABEL='Edge "Alpha" <Test>'
save_settings

RAW_KEY="0123456789abcdef0123456789abcdef"
cat > "$SECRETS_FILE" <<EOF
alice|${RAW_KEY}|2026-01-01|true|10|3|1073741824|2027-01-15|VIP <note>|
EOF

# Legacy cleartext roster file must be removed upon portal regeneration.
printf '{"users":{"leaked":true}}\n' > "$PORTAL_DATA"

# ── Test 1: Portal v2 generation removes data.json & hashes lookup tokens ──
portal_generate >/dev/null
assert_ok "portal_generate removes legacy cleartext data.json" "$([ ! -e "$PORTAL_DATA" ] && echo 0 || echo 1)"
assert_ok "portal_generate writes meta.json" "$([ -f "${PORTAL_WWW}/meta.json" ] && echo 0 || echo 1)"
assert_ok "portal_generate writes u/index.html anti-listing guard" "$([ -f "${PORTAL_WWW}/u/index.html" ] && echo 0 || echo 1)"

EXPECTED_FS=$(build_faketls_secret "$RAW_KEY")
HASH_FS=$(_sha256_hex "$EXPECTED_FS")
HASH_RAW=$(_sha256_hex "$RAW_KEY")
assert_ok "portal creates hashed lookup JSON for FakeTLS secret" "$([ -f "${PORTAL_WWW}/u/${HASH_FS}.json" ] && echo 0 || echo 1)"
assert_ok "portal creates hashed lookup JSON for raw secret" "$([ -f "${PORTAL_WWW}/u/${HASH_RAW}.json" ] && echo 0 || echo 1)"

USER_JSON=$(cat "${PORTAL_WWW}/u/${HASH_FS}.json")
assert_contains_text "portal token payload has FakeTLS tg:// link" "$USER_JSON" "tg://proxy?server=203.0.113.10&port=443&secret=${EXPECTED_FS}"
assert_contains_text "portal token payload includes max IP limit" "$USER_JSON" "3 IPs"

PORTAL_HTML=$(cat "${PORTAL_WWW}/index.html")
assert_contains_text "portal v2 HTML includes offline SHA-256 helper" "$PORTAL_HTML" "function sha256Hex"
assert_not_contains_text "portal v2 HTML never fetches legacy data.json" "$PORTAL_HTML" "fetch('data.json')"

# ── Test 2: Masking disabled switches portal secret prefix to dd ──
MASKING_ENABLED="false"
save_settings
portal_generate >/dev/null
PLAIN_FS=$(build_faketls_secret "$RAW_KEY")
HASH_PLAIN=$(_sha256_hex "$PLAIN_FS")
assert_ok "portal masking=false creates hashed lookup JSON for dd secret" "$([ -f "${PORTAL_WWW}/u/${HASH_PLAIN}.json" ] && echo 0 || echo 1)"
assert_eq "plain secret uses dd prefix" "dd${RAW_KEY}" "$PLAIN_FS"
MASKING_ENABLED="true"
save_settings

# ── Test 3: Executive report HTML & CSV fixes ──
REPORT_HTML="${TEST_TMPDIR}/report.html"
run_export_report html "$REPORT_HTML" >/dev/null
REPORT_CONTENT=$(cat "$REPORT_HTML")
assert_not_contains_text "export-report html has no literal \$(date)" "$REPORT_CONTENT" '$(date)'
assert_contains_text "export-report html escapes HTML notes" "$REPORT_CONTENT" 'VIP &lt;note&gt;'
assert_contains_text "export-report html escapes server label" "$REPORT_CONTENT" 'Edge &quot;Alpha&quot; &lt;Test&gt;'
assert_contains_text "export-report html renders MTProto badge" "$REPORT_CONTENT" '>MTProto<'

# ── Test 4: QR voucher sheet uses full FakeTLS secret and HTML escaping ──
assert_eq "_html_escape escapes HTML entities reliably across bash versions" '&lt;a &amp; &quot;b&quot; &#39;c&#39;&gt;' "$(_html_escape "<a & \"b\" 'c'>")"
cat > "$SECRETS_FILE" <<EOF
alice|${RAW_KEY}|2026-01-01|true|0|0|0|never||
EOF
QR_HTML="${TEST_TMPDIR}/qr.html"
_qr_data_uri() { printf 'data:text/plain,%s' "$1"; }
run_qr_sheet "$QR_HTML" >/dev/null
QR_CONTENT=$(cat "$QR_HTML")
assert_contains_text "qr-sheet renders card title" "$QR_CONTENT" '<h3>alice</h3>'
assert_contains_text "qr-sheet encodes full FakeTLS secret (not raw key only)" "$QR_CONTENT" "secret=${EXPECTED_FS}"
_qr_data_uri() { echo ""; }

# ── Test 5: Admin WebUI token lifecycle ──
TOK1=$(webui_ensure_token)
assert_ok "webui_ensure_token returns 64-hex token" "$([[ "$TOK1" =~ ^[0-9a-f]{64}$ ]] && echo 0 || echo 1)"
TOK2=$(webui_rotate_token)
assert_ok "webui_rotate_token returns new 64-hex token" "$([[ "$TOK2" =~ ^[0-9a-f]{64}$ ]] && [ "$TOK1" != "$TOK2" ] && echo 0 || echo 1)"

case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *)
        assert_eq "webui token file enforces 0600 mode" "600" "$(stat -c '%a' "$WEBUI_TOKEN_FILE" 2>/dev/null)"
        if command -v python3 >/dev/null 2>&1; then
            TEST_WEBUI_PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
            echo "9.8.7-abcdef0" > "${INSTALL_DIR}/.telemt_version"
            webui_start --port "$TEST_WEBUI_PORT" --bind 127.0.0.1 >/dev/null 2>&1
            assert_ok "webui_start leaves running server" "$(webui_is_running && echo 0 || echo 1)"
            HTTP_RES=$(python3 - "$TEST_WEBUI_PORT" "$TOK2" <<'PY'
import json, urllib.request, urllib.error, sys
port, tok = sys.argv[1], sys.argv[2]
base = f"http://127.0.0.1:{port}"
with urllib.request.urlopen(base + "/") as r:
    c_home = r.status
try:
    urllib.request.urlopen(base + "/api/summary")
    c_unauth = 200
except urllib.error.HTTPError as e:
    c_unauth = e.code
req = urllib.request.Request(base + "/api/summary", headers={"X-MTProxyMax-Token": tok})
with urllib.request.urlopen(req) as r:
    c_auth = r.status
    body = r.read().decode()
print(f"{c_home}|{c_unauth}|{c_auth}|{'server_label' in body}|{json.loads(body)['engine_version']}")
PY
)
            assert_eq "webui enforces 200 HTML / 401 unauth API / 200 token API" "200|401|200|True" "${HTTP_RES%|*}"
            assert_eq "webui shows the installed engine version" "9.8.7" "${HTTP_RES##*|}"
            webui_stop >/dev/null
            assert_ok "webui_stop cleanly terminates server" "$(! webui_is_running && echo 0 || echo 1)"
        fi
        ;;
esac

# ── Test 6: Completion includes portal & webui subcommands ──
comp_script=$(emit_completion)
eval "$comp_script"
COMP_WORDS=(mtproxymax "")
COMP_CWORD=1
COMPREPLY=()
_mtproxymax_completion
assert_contains_text "completion top-level includes portal" " ${COMPREPLY[*]} " " portal "
assert_contains_text "completion top-level includes webui" " ${COMPREPLY[*]} " " webui "

COMP_WORDS=(mtproxymax portal "")
COMP_CWORD=2
COMPREPLY=()
_mtproxymax_completion
assert_contains_text "completion portal includes stop" " ${COMPREPLY[*]} " " stop "

COMP_WORDS=(mtproxymax webui "")
COMP_CWORD=2
COMPREPLY=()
_mtproxymax_completion
assert_contains_text "completion webui includes token" " ${COMPREPLY[*]} " " token "

# ── Test 7: Wave 3-5 security & serialization regressions ──
# 7a. Portal JS SHA-256 matches _sha256_hex across multi-block inputs (zero-filled words[])
if command -v node >/dev/null 2>&1; then
    portal_generate >/dev/null
    JS_SHA_CHECK=$(node -e '
const fs = require("fs");
const html = fs.readFileSync(process.argv[1], "utf8");
const m = html.match(/function sha256Hex\(str\) \{[\s\S]*?\n\}/);
eval(m[0]);
const inputs = ["short", "x".repeat(56), "longtoken_".repeat(10)];
process.stdout.write(inputs.map(s => sha256Hex(s)).join("\n"));
' "${PORTAL_WWW}/index.html")
    EXPECTED_SHAS=$(printf '%s\n%s\n%s' "$(_sha256_hex "short")" "$(_sha256_hex "$(printf 'x%.0s' {1..56})")" "$(_sha256_hex "$(printf 'longtoken_%.0s' {1..10})")")
    assert_eq "portal JS sha256Hex matches shell _sha256_hex across block sizes" "$EXPECTED_SHAS" "$JS_SHA_CHECK"
fi

# 7b. Admin WebUI eliminates inline onclick XSS and escapes status JSON
_webui_write_server
WEBUI_PY=$(cat "${INSTALL_DIR}/webui_server.py")
assert_not_contains_text "webui HTML removes inline onclick JS injection" "$WEBUI_PY" 'onclick="doAction'
assert_contains_text "webui HTML uses delegated click handler" "$WEBUI_PY" "addEventListener('click'"

# 7c. show_status_json produces valid JSON with special chars in domain/notes
if command -v python3 >/dev/null 2>&1; then
    PROXY_DOMAIN='bad"domain\test'
    cat > "$SECRETS_FILE" <<EOF
bob|${RAW_KEY}|2026-01-01|true|0|0|1000|0|note "with" \quotes||
EOF
    load_secrets
    STATUS_JSON_OUT=$(show_status_json)
    JSON_VALID=$(python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert d["domain"]=="bad\"domain\\test"; assert d["secrets"][0]["notes"]=="note \"with\" \\quotes"; print("ok")' <<< "$STATUS_JSON_OUT" 2>/dev/null || echo "bad")
    assert_eq "show_status_json emits valid JSON with escaped domain/notes" "ok" "$JSON_VALID"
fi

# 7d. admin_remove deletes the last admin in admins.conf without failing grep -v
ADMINS_FILE="${INSTALL_DIR}/admins.conf"
printf '123456|reseller|Seller1|2026-01-01\n' > "$ADMINS_FILE"
telegram_clear_commands() { :; }
admin_remove "123456" >/dev/null
assert_ok "admin_remove removes last entry cleanly" "$?"
assert_eq "admins.conf is now empty" "0" "$(wc -l < "$ADMINS_FILE" | tr -d ' ')"

# 7e. secret rotate --all --dry-run preserves existing keys
cat > "$SECRETS_FILE" <<EOF
alice|${RAW_KEY}|2026-01-01|true|0|0|0|0||
EOF
load_secrets
secret_rotate_all "true" >/dev/null
load_secrets
assert_eq "secret_rotate_all dry-run keeps existing secret unchanged" "$RAW_KEY" "${SECRETS_KEYS[0]}"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
