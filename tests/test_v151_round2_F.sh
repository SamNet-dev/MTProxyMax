#!/bin/bash
# Menus that ask before they change something, commands that report what really happened,
# and breaks that no other test noticed.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"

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

LOG="$TEST_ROOT/commands.log"
: > "$LOG"
STATE=running
docker() {
    echo "docker $*" >> "$LOG"
    case "$*" in
        *StartedAt*) date -u '+%Y-%m-%dT%H:%M:%SZ' ;;
        *State.Running*) [ "$STATE" = stopped ] && echo false || echo true ;;
        # The container that keeps crashing is up at this moment
        "ps --format"*) [ "$STATE" = stopped ] || echo mtproxymax ;;
        *) return 1 ;;
    esac
}
curl() { echo "curl $*" >> "$LOG"; return 7; }
clear() { :; }
sleep() { :; }
check_root() { :; }
proxy_state() { echo "$STATE"; }
is_proxy_running() { [ "$STATE" != stopped ]; }
reload_proxy_config() { quiet generate_telemt_config; }
apply_engine_settings() { save_settings; }
sync_domain_cert_len() { :; }
get_public_ip() { echo 203.0.113.1; }
get_telemt_version() { echo test; }
flush_traffic_to_disk() { :; }
_engine_rejects_config() { return 1; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
rc() { "$@" </dev/null >/dev/null 2>&1; echo $?; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
cli() { (cli_main "$@") </dev/null 2>&1 | plain; }
cli_rc() { (set -eo pipefail; cli_main "$@") </dev/null >/dev/null 2>&1; echo $?; }
saved() { sed -n "s/^$1='\(.*\)'\$/\1/p" "$SETTINGS_FILE"; }
row() { awk -F'|' -v l="$1" -v f="$2" '$1 == l { print $f }' "$SECRETS_FILE"; }
has() { grep -c -- "$1" >/dev/null && echo yes || echo no; }

KEY=0123456789abcdef0123456789abcdef
TAG=fedcba9876543210fedcba9876543210
PROXY_DOMAIN=cover.example AD_TAG=$TAG
quiet save_settings
quiet secret_add alice "$KEY"

echo "Menus and honest results"

# ── Settings menu ────────────────────────────────────────────
# The real ones throw away input that was typed ahead
read_choice() { local c; read -r c || c=""; echo "${c:-${2:-}}"; }
press_any_key() { :; }
# Lines typed in the main menu, then Ctrl-D
menu() { (printf "$1" | show_main_menu) >"$TEST_ROOT/screen" 2>&1; load_settings; load_secrets; }

menu '6\n6\n\n'
check "Enter at the ad-tag prompt keeps the ad-tag" "$TAG" "$(saved AD_TAG)"
menu '6\n6\nremove\n'
check "remove deletes the ad-tag" "" "$(saved AD_TAG)"

menu '6\n5\n'
check "Ctrl-D does not turn masking off" true "$(saved MASKING_ENABLED)"
menu '6\n5\n\n'
check "Enter still means yes at [Y/n]" false "$(saved MASKING_ENABLED)"
menu '6\n5\ny\n'
menu '6\n8\n'
check "Ctrl-D does not turn the PROXY protocol on" false "$(saved PROXY_PROTOCOL)"
STATE=stopped
menu '6\n8\n'
check "Ctrl-D does not turn it on while the proxy is stopped" false "$(saved PROXY_PROTOCOL)"
STATE=running
menu '6\n3\n1\n'
check "Ctrl-D does not change the domain" cover.example "$(saved PROXY_DOMAIN)"
menu '6\n3\n\ny\n'
check "Enter at the domain list does not change the domain" cover.example "$(saved PROXY_DOMAIN)"
menu '6\n9\n1\n'
check "Ctrl-D does not build the engine again" 0 "$(grep -c 'docker build' "$LOG")"
check "a command without a terminal has nobody to ask and goes on" 0 "$(rc confirm_settings_restart x)"

quiet secret_set_limits alice 20 4 5G 2099-01-01
BEFORE=$(cat "$SECRETS_FILE")
menu '2\n5\nalice\n\n\n\n\n'
check "Enter at every limit keeps the limits" "$BEFORE" "$(cat "$SECRETS_FILE")"
menu '2\n5\nalice\n\n7\n\n\n'
check "one new limit leaves the others alone" "20 7 5368709120" "$(row alice 5) $(row alice 6) $(row alice 7)"

# ── Mask backend ─────────────────────────────────────────────
backend() { echo "$(saved MASKING_HOST) $(saved MASKING_PORT)"; }
menu '6\nm\n127.0.0.1:9999\ny\n'
check "the menu understands host:port" "127.0.0.1 9999" "$(backend)"
menu '6\nm\nweb.example\n8443\ny\n'
check "the menu asks for a missing port" "web.example 8443" "$(backend)"
for bad in -x 'a"b' 'web.example:0' 'web.example:99999' ':443' '2001:db8::/32'; do
    menu "6\nm\n${bad}\n\ny\n"
    quiet cli_main mask-backend "$bad"; set +e
done
check "a bad host or port changes nothing" "web.example 8443" "$(backend)"
quiet cli_main mask-backend 2001:db8::1; set +e
check "an IPv6 address is not split" "2001:db8::1 8443" "$(backend)"
quiet cli_main mask-backend '[2001:db8::1]:444'; set +e
check "an IPv6 address with a port" "2001:db8::1 444" "$(backend)"
quiet cli_main mask-backend 127.0.0.1:443; set +e
check "the loop warning appears in the menu" yes \
    "$(menu '6\nm\n127.0.0.1:443\ny\n'; has 'may loop' < "$TEST_ROOT/screen")"
quiet cli_main mask-backend default; set +e
check "default is the cover domain" " 443" "$(backend)"
sed -i "s/^MASKING_HOST=.*/MASKING_HOST='127.0.0.1:9999'/" "$SETTINGS_FILE"; load_settings
check "a host:port that an older menu saved is repaired" "127.0.0.1 9999" "$MASKING_HOST $MASKING_PORT"
quiet cli_main mask-backend default; set +e

# ── A crash loop is not "running" ────────────────────────────
STATE=restarting
check "digest shows a crash loop" "yes no" "$(cli digest | has 'CRASH LOOP') $(cli digest | has RUNNING)"
check "uptime shows a crash loop" "crash loop" "$(cli uptime)"
check "info shows a crash loop" yes "$(cli info | has 'Proxy: *crash loop')"
(
    telegram_send_message() { echo "$1" > "$TEST_ROOT/report"; }
    TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=1; quiet save_settings
    quiet run_daily_report run
    TELEGRAM_ENABLED=false; quiet save_settings
)
load_settings
check "the daily report shows a crash loop" yes "$(has 'Crash loop' < "$TEST_ROOT/report")"
STATE=stopped
check "digest shows a stopped proxy" yes "$(cli digest | has STOPPED)"
check "uptime of a stopped proxy" stopped "$(cli uptime)"
STATE=running
check "digest shows a running proxy" yes "$(cli digest | has RUNNING)"

# ── Cover domains ────────────────────────────────────────────
UP=""
curl() {
    echo "curl $*" >> "$LOG"
    case "$*" in
        *hook.example/good*) printf 200 ;;
        *hook.example/bad*) printf 404 ;;
        *hook.example*) printf 000; return 7 ;;
        *) [ -n "$UP" ] && [[ "$*" == *"$UP"* ]] || return 7
           case "$*" in *http_code*) echo "200 0.01" ;; esac ;;
    esac
}
PROXY_DOMAIN=one.example,two.example; quiet save_settings
PROXY_DOMAIN=cloudflare.com UP=two.example
OUT=$(cli cover-watchdog test); RC=$(cli_rc cover-watchdog test)
check "the watchdog tests the saved domains" "yes yes no 0" \
    "$(echo "$OUT" | has 'one.example *TIMEOUT') $(echo "$OUT" | has 'two.example *ONLINE') $(echo "$OUT" | has cloudflare) $RC"
UP=one.example
check "auto says that the first domain is fine" yes "$(cli cover-watchdog auto | has "'one.example' answers")"
UP=""
check "no domain answers" "1 1" "$(cli_rc cover-watchdog test) $(cli_rc cover-watchdog auto)"
check "and the pool stays" one.example,two.example "$(saved PROXY_DOMAIN)"
UP=two.example
quiet cli_main cover-watchdog auto; set +e
check "auto puts the domain that answers first" two.example,one.example "$(saved PROXY_DOMAIN)"

# ── Webhooks ─────────────────────────────────────────────────
HOOKS="$INSTALL_DIR/webhooks.conf"
check "a test without webhooks fails" 1 "$(cli_rc webhook test)"
quiet run_webhooks add https://hook.example/good
check "a webhook that is not there cannot be removed" "1 https://hook.example/good" \
    "$(cli_rc webhook remove https://hook.example/goo) $(cat "$HOOKS")"
check "a test that arrives" 0 "$(cli_rc webhook test)"
quiet run_webhooks add https://hook.example/bad
quiet run_webhooks add https://hook.example/closed
OUT=$(cli webhook test)
check "a test names every webhook that did not take it" "yes yes 1" \
    "$(echo "$OUT" | has 'bad.*HTTP 404') $(echo "$OUT" | has 'closed.*no answer') $(cli_rc webhook test)"
check "a webhook is removed" "0 0" "$(cli_rc webhook remove https://hook.example/bad) $(grep -c /bad "$HOOKS")"
check "the others stay" 2 "$(grep -c . "$HOOKS")"

# ── Tuning ───────────────────────────────────────────────────
rm -f "$_TUNE_FILE"
check "tune get without any tuning" "0 yes" "$(cli_rc tune get tg_connect) $(cli tune get tg_connect | has 'tg_connect: not set')"
echo 'conntrack_control|true' > "$_TUNE_FILE"
check "a stored option without effect is marked" yes "$(cli tune list | has 'conntrack_control = true.*no effect')"
check "clear of a tuning that is not set" 1 "$(cli_rc tune clear tg_connect)"
check "clear of a stored tuning" "0 0" "$(cli_rc tune clear conntrack_control) $(grep -c conntrack "$_TUNE_FILE")"

# ── Breaks that no test noticed ──────────────────────────────
value() { sed -n "s/^$1 = //p" "$CONFIG_DIR/config.toml"; }
MASKING_ENABLED=true; quiet save_settings; quiet generate_telemt_config
check "with masking, only FakeTLS links work" "false true" "$(value secure) $(value tls)"
MASKING_ENABLED=false; quiet save_settings; quiet generate_telemt_config
check "without masking, dd links work too" "true true" "$(value secure) $(value tls)"
MASKING_ENABLED=true STEALTH_PRESET=normal; quiet save_settings; quiet generate_telemt_config
check "a replayed handshake is recognised for a while" yes "$([ "$(value replay_window_secs)" -ge 60 ] && echo yes)"
STEALTH_PRESET=ultra; quiet save_settings; quiet generate_telemt_config
check "also with the stealth preset" yes "$([ "$(value replay_window_secs)" -ge 60 ] && echo yes)"
STEALTH_PRESET=normal; quiet save_settings

printf 'direct|direct|10||||true\n' > "$UPSTREAMS_FILE"
load_upstreams
quiet upstream_add chain socks5 192.0.2.1:1080 joe 's3 cret#x' 20
quiet generate_telemt_config
check "the SOCKS5 login reaches the engine" '"joe" "s3 cret#x"' "$(value username) $(value password)"

# A stop that fails leaves no mark outside the test folder
: > "$LOG"
check "a failed stop is an error" 1 "$(rc stop_proxy_container)"
check "stop stops the container and its restarts" "1 1" \
    "$(grep -c '^docker stop .*mtproxymax$' "$LOG") $(grep -c '^docker update --restart=no mtproxymax$' "$LOG")"

check "keys and links are hidden in shown text" "key <hidden> <link hidden> end" \
    "$(echo "key $KEY tg://proxy?server=x&secret=ee$KEY end" | _hide_secrets)"

quiet secret_set_limits alice "" "" "" 2099-01-01
quiet secret_add bob; quiet secret_toggle bob disable
OUT=$(cli secret bulk-extend 40); load_secrets
check "bulk-extend names the users that stay off" yes "$(echo "$OUT" | has 'Still off.*: bob')"
check "bulk-extend adds whole days" 2099-02-10 "$(row alice 8 | cut -dT -f1)"

quiet voucher_create 1 10G 30
code=$(awk -F'|' '/^MTP-/ { print $1; exit }' "$VOUCHERS_FILE")
quiet voucher_redeem "$code" bob; RC=$?
check "a voucher does not switch on a user that the admin switched off" "1 false ACTIVE" \
    "$RC $(row bob 4) $(awk -F'|' -v c="$code" '$1 == c { print $7 }' "$VOUCHERS_FILE")"

printf '\n%d checks, %d failed\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
