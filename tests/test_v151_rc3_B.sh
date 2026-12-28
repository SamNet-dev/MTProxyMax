#!/bin/bash
# Release candidate 3: probes for every cover domain, and diagnostics, exports and texts
# that say what was really tested.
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
timeout() { shift; "$@"; }
telegram_service_running() { return 0; }
is_port_available() { return 1; }
ADDRESS=203.0.113.1
get_public_ip() { echo "$ADDRESS"; }
# What a server answers: ok, silent (connection open, no data), dead
NET=ok
curl() {
    echo "$*" >> "$T/curl"
    case "$NET $*" in
        *" -sv "*) [ "$NET" != ok ] || echo "* Connected to ${ADDRESS} (${ADDRESS}) port 443" >&2; [ "$NET" = ok ]; return ;;
        "ok "*time_connect*) printf 0.050000 ;;
        "silent "*time_connect*) printf 0.050000; return 28 ;;
        "dead "*time_connect*) printf 0.000000; return 28 ;;
        *) return 7 ;;
    esac
}
# A site that has a certificate for one.example only
openssl() {
    [ "$1" = s_client ] || { command openssl "$@"; return; }
    cat >/dev/null; echo "$*" >> "$T/openssl"
    case "$*" in
        *"-servername one.example "*) printf 'CONNECTED(00000003)\n-----BEGIN CERTIFICATE-----\n' ;;
        *) printf 'CONNECTED(00000003)\nssl/tls alert handshake failure\n'; return 1 ;;
    esac
}
printf 'ann|0123456789abcdef0123456789abcdef|1700000000|true|0|0|0|0||\n' > "$SECRETS_FILE"
load_secrets
settings() {
    printf "%s\n" "PROXY_PORT='443'" "PROXY_DOMAIN='one.example, two.example'" "MASKING_ENABLED='true'" "MASKING_HOST=''" \
        "MASKING_PORT='443'" "UNKNOWN_SNI_ACTION='mask'" "COVER_SHIELD_ENABLED='false'" "COVER_PREV_MASK=''" \
        "COVER_FALLBACK_TARGET=''" "PROXY_PROTOCOL='false'" "$@" > "$SETTINGS_FILE"
    load_settings
}
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g'; exit "${PIPESTATUS[0]}"); RC=$?; }
mask() {
    quiet load_settings; quiet _render_telemt_config "$T/engine.toml"
    sed -nE 's/^(mask|mask_host|mask_port) = //p' "$T/engine.toml" | tr '\n' ' '
}

echo "Probes with several cover domains"
settings; check "the engine chooses the site by name" "true 443 " "$(mask)"
has "both domains are accepted" 'tls_domains = ["one.example", "two.example"]' "$(cat "$T/engine.toml")"
settings "COVER_SHIELD_ENABLED='true'"; check "also with the cover shield" "true 443 " "$(mask)"
settings "HONEYPOT_ENABLED='true'"; check "and with the honeypot switch" "true 443 " "$(mask)"
settings "MASKING_PORT='8443'"; check "another port stays" "true 8443 " "$(mask)"
settings "MASKING_ENABLED='false'"; check "nothing without masking" "false 443 " "$(mask)"
settings "PROXY_DOMAIN='one.example'"; check "one domain is written as before" 'true 443 "one.example" ' "$(mask)"
settings "MASKING_HOST='own.example'"; check "a site from mask-backend gets all probes" 'true 443 "own.example" ' "$(mask)"
settings "MASKING_HOST='one.example'"; check "also when it is the first domain" 'true 443 "one.example" ' "$(mask)"
settings "COVER_SHIELD_ENABLED='true'" "COVER_FALLBACK_TARGET='https://own.example:8443'"
check "so does the site of the shield" 'true 8443 "own.example" ' "$(mask)"
settings; for c in "cover-shield status" "decoy status" "honeypot status" mask-backend; do
    # shellcheck disable=SC2086
    cli $c; has "$c says where they go" "one.example:443, or the cover domain that the probe asks for" "$OUT"
done
settings "PROXY_DOMAIN='one.example'"; cli mask-backend; hasnt "not with one domain" "or the cover domain" "$OUT"

echo "Warning for every cover domain"
settings "MASKING_HOST='own.example'"
for c in "cover-shield status" verify doctor; do
    # shellcheck disable=SC2086
    cli $c; has "$c finds the second domain" "Probes go to own.example:443, which refuses the TLS handshake when a censor asks for two.example" "$OUT"
done
settings "MASKING_HOST='own.example'" "PROXY_DOMAIN='one.example'"; cli cover-shield status
hasnt "no warning when the site knows all of them" "gives the proxy away" "$OUT"
: > "$T/openssl"; settings; cli cover-shield status
hasnt "none by default" "gives the proxy away" "$OUT"
check "and nobody is asked" "" "$(cat "$T/openssl")"

if command -v python3 >/dev/null 2>&1 &&
   python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    echo "Imported WEB configuration"
    # $1: site in the imported config; the rest: settings at import. Then two domains.
    after_import() {
        local _site="$1"; shift
        rm -f "$CONFIG_DIR"/config.toml "$CONFIG_DIR"/.web-import.json
        settings "PROXY_DOMAIN='one.example'" "$@"; quiet generate_telemt_config
        { sed -e "s/^mask_host = .*/mask_host = \"$_site\"/" -e "/^\[access.users\]/a web-w = \"$(printf '2%.0s' {1..32})\"" "$CONFIG_DIR/config.toml"
          printf '%s\n' '[[server.listeners]]' 'ip = "0.0.0.0"' '[[server.listeners]]' 'ip = "127.0.0.1"' 'port = 18080' 'transport = "web"' \
              'web_trusted_proxy_cidrs = ["127.0.0.1/32"]' '[web]' 'enabled = true' '[[web.vhosts]]' 'host = "proxy.example.com"' \
              'public_addr = "203.0.113.10:443"' '[[web.vhosts.profiles]]' 'user = "web-w"' 'secret_mode = "dd"'
        } > "$T/live.toml"
        cat "$T/live.toml" > "$CONFIG_DIR/config.toml"
        quiet cli_main web import || echo "import failed"
    }
    site() { quiet generate_telemt_config || echo failed; sed -n 's/^mask_host = //p' "$CONFIG_DIR/config.toml"; }
    after_import one.example; settings
    check "the default site goes when there are two domains" "" "$(site)"
    after_import kept.example; settings
    check "a site of the imported config stays" '"kept.example"' "$(site)"
    settings "PROXY_DOMAIN='one.example'"; check "also when it is one domain again" '"kept.example"' "$(site)"
    settings "MASKING_HOST='own.example'"; check "a site set later replaces it" '"own.example"' "$(site)"

    settings "PROXY_DOMAIN='one.example'"; quiet generate_telemt_config
    cli web add bob; has "add says saved" "WEB access saved for bob" "$OUT"
    cli web setlimit bob expires 2020-01-01; has "a past date gets a warning" "'bob' is off now" "$OUT"
    has "with the WEB command" "web setlimit bob expires 30" "$OUT"
    cli web setlimit bob quota 5G; hasnt "another limit does not" "is off now" "$OUT"
    cli web info bob; check "web info stays as it is for scripts" "bob||0|true|0|0|5368709120|2020-01-01T23:59:59Z||" "$OUT"
    OUT=$(show_web_info bob); has "people can read it" "Quota:       5.00 GB" "$OUT"
    cli web remove bob; has "remove says removed" "WEB access removed for bob" "$OUT"
fi
rm -f "$CONFIG_DIR"/config.toml "$CONFIG_DIR"/.web-import.json

echo "port-check"
settings; cli port-check
check "an open port is fine" 0 "$RC"
has "it says who tested" "answers on 203.0.113.1, tested from this server itself" "$OUT"
has "and names the test from outside" "mtproxymax reach" "$OUT"
hasnt "it claims nothing about outside" "reachable from outside" "$OUT"
NET=dead; cli port-check; check "no answer is a failure" 1 "$RC"
has "with the same limits" "does not answer on 203.0.113.1, tested from this server itself" "$OUT"
NET=ok ADDRESS=2001:db8::1; : > "$T/curl"; cli port-check; has "IPv6 has brackets" "https://[2001:db8::1]:443" "$(cat "$T/curl")"
ADDRESS=203.0.113.1

echo "Past expiry dates"
cli secret setlimits ann 50 30 10G 2020-06-01
has "setlimits warns" "The expiry date 2020-06-01 is in the past: 'ann' is off now" "$OUT"
check "and still does it" 0 "$RC"
cli secret setlimit ann expires 2020-06-01; has "setlimit too" "'ann' is off now" "$OUT"
cli secret setlimit ann expires "$(date -u +%Y-%m-%d)"; hasnt "today is not over" "is off now" "$OUT"
cli secret setlimits ann 50 30 10G; hasnt "no date, no warning" "is off now" "$OUT"
cli secret setlimit ann expires 0; hasnt "never is no past date" "is off now" "$OUT"

echo "Telegram data centres"
: > "$T/curl"; cli ping-dc; has "a time for each" "DC5 (SIN)    (91.108.56.130  )  50.0 ms" "$OUT"
cli upload-test; hasnt "nothing blocked" "blocked or silent" "$OUT"
cli net-grade; check "net-grade finds all three" 3 "$(grep -c '✅' <<< "$OUT")"
has "in the right places" "DC1 (Miami)" "$OUT"
check "every request has a time limit" "" "$(grep time_connect "$T/curl" | grep -v -e '--max-time')"
NET=silent; cli ping-dc; check "silence is no time" 5 "$(grep -c 'NO ANSWER' <<< "$OUT")"
hasnt "and no winner" "Fastest" "$OUT"
cli upload-test; has "upload-test counts it" "5 DC(s) blocked or silent" "$OUT"
cli net-grade; check "net-grade too" 3 "$(grep -c '❌' <<< "$OUT")"
NET=dead; cli ping-dc; check "no connection" 5 "$(grep -c 'TIMEOUT / BLOCKED' <<< "$OUT")"
NET=ok

echo "Exports"
for f in clash singbox sing-box; do
    cli export-client ann $f; check "$f is refused" 1 "$RC"; has "with the reason" "cannot connect to MTProto" "$OUT"
done
for a in "" all ann "all tg"; do
    # shellcheck disable=SC2086
    cli export-client $a; check "export-client $a gives a link" "0 1" "$RC $(grep -c 'tg://proxy?server=203.0.113.1&port=443&secret=ee' <<< "$OUT")"
done
cli export-client zzz; check "an unknown user is an error" 1 "$RC"
cli export-lb; check "export-lb works" 0 "$RC"
has "HAProxy forwards to this server" "server mtproxymax1 203.0.113.1:443 check" "$OUT"
has "so does nginx" "server 203.0.113.1:443;" "$OUT"
hasnt "never to the machine of the load balancer" "127.0.0.1" "$OUT"
has "it says for which machine" "For a separate load balancer machine" "$OUT"
get_public_ip() { return 1; }
cli export-lb nginx; has "an unknown address is a gap to fill" "server ADDRESS_OF_THIS_SERVER:443;" "$OUT"

echo "Bot: past expiry dates"
quiet telegram_generate_service_script
sed '/^exec 7>/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh" > "$T/functions.sh"
cat > "$INSTALL_DIR/mtproxymax" <<'FAKE'
#!/bin/bash
[ ! -f "$T/answer" ] || cat "$T/answer" >&2
FAKE
chmod +x "$INSTALL_DIR/mtproxymax"
(
    trap - EXIT
    source "$T/functions.sh"
    set +e
    printf '%s\n' "TELEGRAM_CHAT_ID='111'" "TELEGRAM_BOT_TOKEN='1:x'" "TELEGRAM_ENABLED='true'" > "$SETTINGS_FILE"
    load_tg_settings
    tg_send_to() { printf '%s\n' "$2"; }
    _cb_apply_limit setx ann 2020-06-01 >/dev/null 2>&1; echo "past: $_CB_TOAST"
    _cb_apply_limit setx ann 2099-06-01 >/dev/null 2>&1; echo "later: $_CB_TOAST"
    _process_cmd 1 111 "/mp_setlimit ann 5 5 5G 2099-06-01" | sed 's/^/command later: /'
    echo "The expiry date 2020-06-01 is in the past: 'ann' is off now." > "$T/answer"
    _process_cmd 1 111 "/mp_setlimit ann 5 5 5G 2020-06-01" | sed 's/^/command past: /'
) > "$T/bot" 2>/dev/null
has "the button says it" "the user is off now" "$(grep '^past' "$T/bot")"
check "only for a past date" "later: Expiry set to 2099-06-01" "$(grep '^later' "$T/bot")"
has "/mp_setlimit says it" "the user is off now" "$(grep '^command past' "$T/bot")"
has "and works as before with a later date" "expires = 2099-06-01" "$(grep '^command later' "$T/bot")"
hasnt "without the remark" "off now" "$(grep '^command later' "$T/bot")"

echo ""
echo "Tests run: $TESTS_RUN, failed: $TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
