#!/bin/bash
# No known address, a broadcast and a setup that are cut off, alerts without Telegram, and
# input that a command must refuse as a whole.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$CONFIG_DIR" "$T/bin"
SCRIPT="${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
cp "$SCRIPT" "$INSTALL_DIR/mtproxymax"
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
trap 'rm -rf "$T"' EXIT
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$3" ;; *) check "$1" no no ;; esac; }

check_root() { :; }
reload_proxy_config() { :; }
is_proxy_running() { return 1; }
docker() { return 1; }
curl() { return 1; } # no lookup site answers
K=0123456789abcdef0123456789abcdef
users() { printf 'ann|%s|1700000000|true|0|0|0|0||\nbob|%s|1700000000|true|0|0|0|0||\n' "$K" "$K" > "$SECRETS_FILE"; }
row() { grep "^$1|" "$SECRETS_FILE"; }
# A command as the CLI runs it: with errexit. Output in $OUT, status in $RC
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1); RC=$?; }

echo "Round 2: Telegram bot"

# ── No known address ─────────────────────────────────────────
users
printf "CUSTOM_IP=''\nPROXY_PORT='443'\n" > "$SETTINGS_FILE"
HINT="mtproxymax ip <address>"
cli secret rotate ann
check "rotate without an address succeeds" 0 "$RC"
check "and has a new key" yes "$(row ann | grep -c "$K" >/dev/null && echo no || echo yes)"
has "and says so" "Secret 'ann' rotated" "$OUT"
has "and how to get a link" "$HINT" "$OUT"
hasnt "and prints no link" "server=" "$OUT"
cli secret clone ann ann2
check "clone succeeds" 0 "$RC"
has "with the hint" "$HINT" "$OUT"
cli secret add cat
check "add succeeds" 0 "$RC"
has "with the hint" "$HINT" "$OUT"
hasnt "and without a broken link" "server=" "$OUT"
cli secret info ann
check "info succeeds" 0 "$RC"
has "with the hint" "$HINT" "$OUT"
for c in "link ann" "qr ann" "qr" "generate-links" "sub"; do
    cli secret $c
    check "secret $c fails" 1 "$RC"
    has "and says why" "$HINT" "$OUT"
    hasnt "without a link" "server=" "$OUT"
done
cli export-client ann tg
check "export-client fails" 1 "$RC"
hasnt "instead of a link to 127.0.0.1" "127.0.0.1" "$OUT"
cli qr-sheet "$T/q.html"
check "qr-sheet fails and writes nothing" "1 no" "$RC $([ -e "$T/q.html" ] && echo yes || echo no)"
cli ip
check "ip fails" 1 "$RC"
printf "CUSTOM_IP='203.0.113.7'\nPROXY_PORT='443'\n" > "$SETTINGS_FILE"
cli secret rotate ann
has "with an address there is a link" "server=203.0.113.7&port=443&secret=ee" "$OUT"

# ── Several limits in one call ───────────────────────────────
users
cli secret setlimit ann conns 7 ips 3 quota 2G expires 30
check "a bad date refuses all limits" 1 "$RC"
has "and changes none" "|true|0|0|0|0|" "$(row ann)"
cli secret setlimit ann conns 7 quota 2G
has "good ones are saved, the others stay" "|true|7|0|2147483648|0|" "$(row ann)"
cli secret setlimit ann conns 8 --no-restart
has "one field works as before" "|true|8|0|2147483648|0|" "$(row ann)"
cli secret setlimit ann foo 8
check "an unknown field is refused" 1 "$RC"

# ── Vouchers ─────────────────────────────────────────────────
cli voucher create 08 5G 010
check "a count of 08 makes 8 vouchers" "0 8" "$RC $(grep -c '^MTP-' "$VOUCHERS_FILE")"
for c in 0 00 101 x 1x; do
    cli voucher create "$c"
    check "a count of $c is refused" "1 8" "$RC $(grep -c '^MTP-' "$VOUCHERS_FILE")"
done

# ── Result of an update without a new version ────────────────
_line() {
    telegram_service_running() { return 0; }
    _started_by_background_service() { return 0; }
    _update_engine() { :; }
    _finish_update
}
printf '%s %s\n' "$VERSION" "$(cksum < "$INSTALL_DIR/mtproxymax")" > "$INSTALL_DIR/.migrate.lock"
hasnt "no restart is announced when the bot runs this script" "restarts" "$(_line)"
echo "1.0 1 1" > "$INSTALL_DIR/.migrate.lock"
has "but it is when the bot runs an older one" "restarts" "$(_line)"

# ── Ctrl-C in the setup wizard ───────────────────────────────
cat > "$T/wizard.sh" <<'W'
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
curl() { echo '{"ok":true,"result":{"username":"my_bot"}}'; }
clear_screen() { :; }
telegram_setup_wizard
W
mkfifo "$T/in"
bash "$T/wizard.sh" < "$T/in" > "$T/wizard.out" 2>&1 &
W=$!
exec 5> "$T/in"
echo "1:x" >&5
for _ in $(seq 100); do grep -c "Press Enter" "$T/wizard.out" >/dev/null && break; sleep 0.1; done
check "the wizard holds the bot back" yes "$([ -f "$INSTALL_DIR/relay_stats/.tg_setup" ] && echo yes)"
kill -TERM "$W"; exec 5>&-; wait "$W" 2>/dev/null
check "and no longer when it is stopped" no "$([ -f "$INSTALL_DIR/relay_stats/.tg_setup" ] && echo yes || echo no)"

# ── The bot ──────────────────────────────────────────────────
telegram_generate_service_script
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
# Calls of the manager are recorded; $T/fail holds the message of a failing one
printf '%s\n' '#!/bin/bash' 'echo "$* ${MTPROXYMAX_NO_HELP:-}" >> "$T/calls"' \
    '[ "$1" != broadcast ] || { until [ -f "$T/go" ]; do sleep 0.05; done; echo "  [x] all done"; }' \
    '[ ! -f "$T/fail" ] || { cat "$T/fail" >&2; exit 1; }' > "$INSTALL_DIR/mtproxymax"
chmod +x "$INSTALL_DIR/mtproxymax"
sed '/^exec 7>/,$d' "$BOT" > "$T/functions.sh"
(
    trap - EXIT
    source "$T/functions.sh"
    curl() { return 1; }
    tg_send_to() { printf '%s\n' "$1 $2" >> "$T/sent"; }
    send_proxy_qr_to() { :; }
    users
    printf "%s='%s'\n" TELEGRAM_ENABLED true TELEGRAM_BOT_TOKEN 1:x TELEGRAM_CHAT_ID 111 PROXY_PORT 443 > "$SETTINGS_FILE"
    load_tg_settings
    say() { : > "$T/sent"; : > "$T/calls"; _process_cmd 1 111 "$1" >/dev/null 2>&1; cat "$T/sent"; }

    out=$(say "/mp_rotate ann")
    has "bot: rotate without an address is a success" "rotated" "$out"
    has "bot: with the hint" "$HINT" "$out"
    has "bot: /mp_link has the hint" "$HINT" "$(say /mp_link)"
    has "bot: so has a user from the add button" "$HINT" "$(_tg_new_secret_link ann)"
    printf '  [\xe2\x9c\x97] Could not write to my_dir\n' > "$T/fail"
    for c in rotate enable disable add; do
        out=$(say "/mp_$c ann")
        has "bot: a failed $c gives the reason" 'Could not write to my\_dir' "$out"
        hasnt "bot: not another one" "not found" "$out"
    done
    has "bot: failed limits give the reason" 'Could not write' "$(say '/mp_setlimit ann 7 3 2G 30')"
    has "bot: and were one call" "secret setlimit ann conns 7 ips 3 quota 2G expires 30" "$(cat "$T/calls")"
    check "bot: exactly one" 1 "$(grep -c . "$T/calls")"
    rm -f "$T/fail"
    say "/mp_rotate --all" >/dev/null
    # What the manager does with it is in test_v151_round2_merge.sh
    check "bot: /mp_rotate --all goes to the manager as text, not as an option" "secret rotate --all true" "$(cat "$T/calls")"
    has "bot: a new user cannot look like an option" "Invalid label" "$(say "/mp_add --help")"
    check "bot: and the manager is not asked" "" "$(cat "$T/calls")"
    say "/redeem --help" >/dev/null
    check "bot: text from users is no request for help" "voucher redeem --help tg_111 true" "$(cat "$T/calls")"

    printf 'MTP-1|0|7|5|2|vip_gold|ACTIVE|x|-|-\n' > "$INSTALL_DIR/vouchers.conf"
    has "bot: a tier name is escaped" 'vip\_gold' "$(_tg_voucher_lines)"

    # A broadcast that is running, then cut off
    : > "$T/sent"
    _tg_broadcast 111 "hi"
    for _ in $(seq 50); do ls "$INSTALL_DIR"/relay_stats/.broadcast.* >/dev/null 2>&1 && break; sleep 0.1; done
    _cb_render_update() { :; }
    : > "$T/calls"
    _cb_exec_global update ""
    has "bot: no update during a broadcast" "broadcast is running" "$_CB_TOAST"
    hasnt "bot: nothing was started" "update" "$(cat "$T/calls")"
    touch "$T/go"; wait
    has "bot: the result arrives" "111 📢 all done" "$(cat "$T/sent")"
    check "bot: and leaves no mark" "" "$(ls "$INSTALL_DIR"/relay_stats/.broadcast.* 2>/dev/null)"
    _cb_exec_global update ""
    has "bot: then the update runs" "update --yes" "$(cat "$T/calls")"
    : > "$T/sent"; echo 111 > "$INSTALL_DIR/relay_stats/.broadcast.999999999"
    _tg_report_cut_broadcasts
    has "bot: a cut broadcast is reported" "only a part of the users" "$(cat "$T/sent")"
    : > "$T/sent"; _tg_report_cut_broadcasts
    check "bot: once" "" "$(cat "$T/sent")"
    printf '%s %s\n' "$TESTS_RUN" "$TESTS_FAILED" > "$T/count"
)
read -r TESTS_RUN TESTS_FAILED < "$T/count"

# ── Alerts to webhooks without Telegram ──────────────────────
# One pass of the main loop with a stopped proxy and a user with 2 days left
pass() {
    local soon; soon=$(_utc_now_plus 172800 '+%Y-%m-%dT%H:%M:%SZ')
    printf 'ann|%s|1700000000|true|0|0|0|%s||\n' "$K" "$soon" > "$SECRETS_FILE"
    printf "%s='%s'\n" TELEGRAM_ENABLED "$1" TELEGRAM_BOT_TOKEN "" TELEGRAM_CHAT_ID "" TELEGRAM_ALERTS_ENABLED true > "$SETTINGS_FILE"
    rm -f "$INSTALL_DIR/relay_stats/.expiry_alerts_sent"; : > "$T/hook"; : > "$T/calls"
    {
        cat "$T/functions.sh"
        echo 'is_running() { return 1; }; curl() { return 1; }; sleep() { [ "$1" = 10 ] || exit 0; }'
        echo '_tg_send_pieces() { echo telegram >> "$T/hook"; }; process_commands() { echo poll >> "$T/hook"; }'
        echo 'webhook_send() { printf "%s\n" "$1" >> "$T/hook"; }'
        sed -n '/^exec 7>/,$p' "$BOT" | sed 's/_last_enforcement)) -ge 300 \]/_last_enforcement)) -ge 0 ]/; s/_last_health)) -ge 300 \]/_last_health)) -ge 0 ]/'
    } > "$T/loop.sh"
    timeout 20 bash "$T/loop.sh" >/dev/null 2>&1
}
if [ ! -f /tmp/.mtproxymax_stopped ]; then
    echo "https://hook.example.org/x" > "$INSTALL_DIR/webhooks.conf"
    pass false
    has "a webhook gets the expiry warning without Telegram" "Expiry Warning" "$(cat "$T/hook")"
    has "and hears that the proxy is down" "Proxy is down" "$(cat "$T/hook")"
    hasnt "Telegram is not asked for messages" "poll" "$(cat "$T/hook")"
    hasnt "nor used" "telegram" "$(cat "$T/hook")"
    has "the proxy is started again" "start true" "$(cat "$T/calls")"
    : > "$INSTALL_DIR/webhooks.conf"
    pass false
    check "without webhooks nothing is sent" "" "$(cat "$T/hook")"
    hasnt "and nothing is started" "start true" "$(cat "$T/calls")"
fi

echo ""
echo "----------------------------------------"
echo "Passed: $((TESTS_RUN - TESTS_FAILED)) / ${TESTS_RUN}"
[ "$TESTS_FAILED" -eq 0 ]
