#!/bin/bash
# The manager side of the Telegram bot: messages, their result, the setup wizard,
# administrators, broadcast and the update.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy"
mkdir -p "$INSTALL_DIR/relay_stats" "$CONFIG_DIR"
cp "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}" "$INSTALL_DIR/mtproxymax"
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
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

check_root() { :; }
clear_screen() { :; }
press_any_key() { :; }
get_public_ip() { echo 203.0.113.7; }
is_proxy_running() { return 0; }
setup_telegram_service() { :; }
telegram_service_running() { return 0; }
ensure_background_service() { :; }
telegram_notify_proxy_started() { :; }
get_telemt_version() { echo "${TELEMT_MIN_VERSION}-${TELEMT_COMMIT}"; }
sleep() { echo "$1" >> "$T/sleeps"; }
docker() { return 1; }

# Requests go to $T/calls as "<method> <chat> <mode> <text>"; the answer depends on $T/mode
curl() {
    local a prev="" url="" chat="" text="" pm=plain out="" mode; mode=$(cat "$T/mode" 2>/dev/null)
    for a in "$@"; do
        case "$prev" in -K) url=$(sed -n 's/^url = "\(.*\)"$/\1/p' "$a") ;; -o) out="$a" ;; esac
        case "$a" in http*) url="$a" ;; chat_id=*) chat="${a#chat_id=}" ;; text=*) text="${a#text=}" ;; parse_mode=*) pm=md ;; esac
        prev="$a"
    done
    case "$url" in
        *raw.githubusercontent.com*) cp "$T/remote" "$out"; return ;;
        *getMe) echo '{"ok":true,"result":{"username":"my_bot"}}'; return ;;
        *getUpdates*) echo x >> "$T/polls"; [ -x "$T/updates" ] && "$T/updates"; return ;;
        *api.telegram.org*) ;;
        *) return 1 ;;
    esac
    url="${url##*/}"
    [ "$url" = setMyCommands ] || printf '%s %s %s %s\n' "$url" "$chat" "$pm" "${text//$'\n'/|}" >> "$T/calls"
    case "$mode:$pm:$chat" in
        *:*:555) echo '{"ok":false,"error_code":403,"description":"Forbidden: bot was blocked by the user"}' ;;
        fail:*) echo '{"ok":false,"error_code":401,"description":"Unauthorized"}' ;;
        once:*) rm -f "$T/mode"; echo '{"ok":false,"error_code":429,"parameters":{"retry_after":4}}' ;;
        md:md:*) echo '{"ok":false,"error_code":400,"description":"Bad Request: cannot parse entities"}' ;;
        *) echo '{"ok":true,"result":{}}' ;;
    esac
}
fresh() { : > "$T/calls"; : > "$T/sleeps"; }
calls() { cat "$T/calls"; }
lines() { wc -l < "$1" | tr -d ' '; }

TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=111 TELEGRAM_SERVER_LABEL=my_srv
save_settings

echo "Telegram, manager side"

# ── Messages and their result ────────────────────────────────
fresh; telegram_send_message "hello *all*\nline2"
check "the header is valid Markdown" 'sendMessage 111 md \[my\_srv | 203.0.113.7] hello *all*|line2' "$(calls)"
echo md > "$T/mode"; fresh; telegram_send_message "a_b my\\\\_x"; check "refused Markdown is sent as text" "0 2" "$? $(lines "$T/calls")"
has "without escape characters" "plain [my_srv | 203.0.113.7] a_b my_x" "$(calls)"
echo once > "$T/mode"; fresh; telegram_send_message hi; check "a message is sent again after the wait" "0 2 4" "$? $(lines "$T/calls") $(cat "$T/sleeps")"
fresh; telegram_send_message "$(for i in $(seq 1 900); do echo "word $i"; done)"
check "a long message is sent in parts" "0 yes" "$? $([ "$(lines "$T/calls")" -gt 1 ] && echo yes)"
has "to its end" "word 900" "$(calls)"
echo fail > "$T/mode"
for c in "telegram test" "notify hi" "broadcast hi" "backup send-tg"; do
    ( cli_main $c ) >/dev/null 2>&1; check "'$c' fails when nothing was sent" yes "$([ $? -ne 0 ] && echo yes)"
done
rm -f "$T/mode"
( cli_main telegram test ) >/dev/null 2>&1; check "'telegram test' succeeds when it was sent" 0 $?

# ── Broadcast ────────────────────────────────────────────────
printf '111\n222\n555\n666\n' > "$INSTALL_DIR/bot_users.txt"
fresh; out=$(run_broadcast "we_move")
has "a broadcast says how many got it" "3 of 4" "$out"
check "a chat that blocked the bot is removed" "111 222 666" "$(tr '\n' ' ' < "$INSTALL_DIR/bot_users.txt" | sed 's/ $//')"
check "the administrator gets it once" 1 "$(calls | grep -c '^sendMessage 111 ')"

# ── Report interval ──────────────────────────────────────────
( cli_main telegram interval 08 ) >/dev/null 2>&1
check "an interval is saved without leading zeros" "TELEGRAM_INTERVAL='8'" "$(grep '^TELEGRAM_INTERVAL=' "$SETTINGS_FILE")"
sed -i "s/^TELEGRAM_INTERVAL=.*/TELEGRAM_INTERVAL='09'/" "$SETTINGS_FILE"; load_settings
check "and an old value is corrected" 9 "$TELEGRAM_INTERVAL"

# ── Administrators ───────────────────────────────────────────
( cli_main admin add 222 boss ) >/dev/null 2>&1
check "an unknown role is refused" "yes 0" "$([ $? -ne 0 ] && echo yes) $(cat "$ADMINS_FILE" 2>/dev/null | grep -c '^222|')"
( cli_main admin add 222 reseller "My | shop" ) >/dev/null 2>&1
check "the label is stored" "222|reseller|My   shop" "$(grep '^222|' "$ADMINS_FILE" | cut -d'|' -f1-3)"
check "checkrole knows the roles" "superadmin reseller none" "$(for i in 111 222 333; do ( cli_main admin checkrole $i ) 2>/dev/null; done | tr '\n' ' ' | sed 's/ $//')"

# ── Command list ─────────────────────────────────────────────
check "/redeem offers no label" 0 "$(telegram_print_commands public | grep -c '\[label\]')"

# ── Setup wizard ─────────────────────────────────────────────
# Somebody else writes last; only the right code counts
cat > "$T/updates" <<'STUB'
#!/bin/bash
code=$(cat "$(dirname "$0")/code" 2>/dev/null)
echo '{"ok":true,"result":[{"update_id":1,"message":{"message_id":1,"from":{"id":777,"first_name":"Ann"},"chat":{"id":777,"first_name":"Ann \"id\":1","username":"ann_u","type":"private"},"text":"/start '"$code"'"}},{"update_id":2,"message":{"message_id":2,"from":{"id":666},"chat":{"id":666,"first_name":"Eve","type":"private"},"text":"/start MTP00"}}]}'
STUB
chmod +x "$T/updates"
# The code is known only after the wizard has shown it
wizard() {
    rm -f "$T/code"; : > "$T/out"
    { echo 1:NEW; for i in $(seq 1 100); do grep -c 'start=MTP' "$T/out" >/dev/null && break; command sleep 0.1; done
      [ "$1" != code ] || sed -n 's/.*start=\(MTP[0-9a-f]*\).*/\1/p' "$T/out" > "$T/code"
      echo; shift; printf '%s\n' "$@"; } | telegram_setup_wizard > "$T/out" 2>&1
}
echo 500 > "$INSTALL_DIR/relay_stats/tg_offset"
wizard code 12 lab >/dev/null
load_settings
check "the chat with the code is connected" "777 12" "$TELEGRAM_CHAT_ID $TELEGRAM_INTERVAL"
has "and shown" "@ann_u" "$(cat "$T/out")"
check "a new bot starts with its own message counter" no "$([ -f "$INSTALL_DIR/relay_stats/tg_offset" ] && echo yes || echo no)"
check "the mark for the running bot is removed" no "$([ -f "$INSTALL_DIR/relay_stats/.tg_setup" ] && echo yes || echo no)"
wizard none "" >/dev/null
check "without the code nobody is taken" 777 "$(grep '^TELEGRAM_CHAT_ID=' "$SETTINGS_FILE" | tr -dc '0-9')"
sed -i 's/"id":777,"first_name":"Ann \\"id\\":1"/"id":-100777,"title":"Team"/' "$T/updates"
wizard code n >/dev/null
check "a group is taken only after a yes" 777 "$(grep '^TELEGRAM_CHAT_ID=' "$SETTINGS_FILE" | tr -dc '0-9')"
has "and the wizard says what it means" "every member can read" "$(cat "$T/out")"

# ── Update ───────────────────────────────────────────────────
{ sed 's/^VERSION="[^"]*"/VERSION="9.9"/' "$INSTALL_DIR/mtproxymax"; } > "$T/remote"
installed() { grep -m1 '^VERSION="' "$INSTALL_DIR/mtproxymax" | cut -d'"' -f2; }
out=$(self_update --check </dev/null 2>&1)
has "--check tells about the new version" "9.9" "$out"
check "and installs nothing" "$VERSION" "$(installed)"
self_update --yes </dev/null >/dev/null 2>&1
check "--yes installs without a question" 9.9 "$(installed)"

# ── Servers for the bot ──────────────────────────────────────
get_proxy_stats() { echo "0 0 3"; }
get_cumulative_proxy_stats() { echo "5 7 3"; }
check "fleet nodes gives one line per server" "|203.0.113.7|3|12|" "$(fleet_nodes | sed 's/^[^|]*//; s/\([0-9]|12|\).*/\1/')"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
