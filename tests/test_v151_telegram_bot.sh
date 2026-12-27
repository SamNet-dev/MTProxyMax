#!/bin/bash
# The Telegram bot daemon as it is generated: who may do what, where answers go, what
# reaches a webhook, and that every reply is text that Telegram accepts.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app"
mkdir -p "$INSTALL_DIR/relay_stats"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
set +e
telegram_generate_service_script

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

# The functions of the daemon, and its main loop with short timers
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
sed '/^exec 7>/,$d' "$BOT" > "$T/functions.sh"
sed -n '/^exec 7>/,$p' "$BOT" | sed 's/-ge 60 \]/-ge 0 ]/; s/_last_enforcement)) -ge 300 \]/_last_enforcement)) -ge 0 ]/; s/^trap .*//' > "$T/loop.sh"

# ── Stubs ────────────────────────────────────────────────────
printf '%s\n' '#!/bin/bash' 'printf "%s\n" "$*" >> "$MTPX_CALLS"' \
    'case "$1 $2" in' \
    '"fleet nodes") echo "node-a|203.0.113.9|42|1073741824|0.41|5" ;;' \
    '"telegram commands") echo "mp_x|Do it" ;;' \
    '"template save"*) case "$*" in *garbage*) echo "bad date"; exit 1 ;; esac ;;' \
    '"voucher "*) echo "MTP-AAAA" ;;' \
    '"sweep ") [ ! -f "$T/zero" ] || { cp "$T/zero" "$INSTALL_DIR/relay_stats/user_traffic"; echo flush > "$INSTALL_DIR/relay_stats/.traffic_reset_pending"; } ;;' \
    '"update "*) echo "Update found: v9" ;;' \
    '"secret disable") sed -i "s/^\($3|[^|]*|[^|]*|\)true/\1false/" "$INSTALL_DIR/secrets.conf" ;;' \
    'esac; exit 0' > "$INSTALL_DIR/mtproxymax"
chmod +x "$INSTALL_DIR/mtproxymax"
export MTPX_CALLS="$T/cli" T
docker() { [ "$STATE" = running ] && echo running; }
sleep() { echo "$1" >> "$T/sleeps"; }

# Telegram refuses text with an open *, _, ` or [. It has no escapes inside of them.
md_ok() {
    printf '%s' "$1" | LC_ALL=C awk '
        { s = s $0 "\n" }
        END { n = length(s); i = 1
            while (i <= n) { c = substr(s, i, 1)
                if (c == "\\" && index("_*`[", substr(s, i + 1, 1))) { i += 2; continue }
                if (!index("_*`[", c)) { i++; continue }
                e = (c == "[") ? "]" : c
                if (substr(s, i, 3) == "```") { e = "```"; i += 2 }
                p = index(substr(s, i + 1), e); if (!p) exit 1
                if (c != "[" && index(substr(s, i + 1, p - 1), "\\")) exit 1
                i += p + length(e)
            } }'
}

# Every request is one file: line 1 "<method> <chat>", then the text
export N="$T/n"; echo 0 > "$N"
curl() {
    local a prev="" url="" text="" chat="" md="" n mode; mode=$(cat "$T/mode" 2>/dev/null)
    for a in "$@"; do
        case "$prev" in -K) url=$(sed -n 's/^url = "\(.*\)"$/\1/p' "$a") ;; -d) text="$a" ;; esac
        case "$a" in http*) url="$a" ;; text=*) text="${a#text=}" ;; chat_id=*) chat="${a#chat_id=}" ;; parse_mode=*) md=1 ;; esac
        prev="$a"
    done
    n=$(cat "$N"); echo $((n + 1)) > "$N"
    case "$url" in
        *hook.example*) printf 'webhook %s\n%s' "$url" "$text" > "$T/q.$n"; return 0 ;;
        *api.telegram.org*) url="${url##*/}"; url="${url%%\?*}" ;;
        *) printf 'lookup %s\n' "$url" > "$T/q.$n"
           case "$mode:$url" in noip:*|ip2:*ipify*) return 1 ;; *) echo 203.0.113.7; return 0 ;; esac ;;
    esac
    printf '%s %s\n%s' "$url" "$chat" "$text" > "$T/q.$n"
    case "$url:$mode" in
        getMe:*) echo '{"ok":true,"result":{"id":1,"username":"my_test_bot"}}'; return ;;
        getChatAdministrators:*) cat "$T/admins"; return ;;
        getUpdates:*) cat "$T/updates" 2>/dev/null; rm -f "$T/updates"; return ;;
        *:fail) echo '{"ok":false,"error_code":500,"description":"x"}'; return ;;
        *:once) rm -f "$T/mode"; echo '{"ok":false,"error_code":429,"parameters":{"retry_after":7}}'; return ;;
        *:same) echo '{"ok":false,"error_code":400,"description":"Bad Request: message is not modified: x"}'; return ;;
    esac
    # Characters, in every locale: all bytes but the continuation bytes of UTF-8
    if [ "$(printf '%s' "$text" | LC_ALL=C tr -d '\200-\277' | wc -c)" -gt 4096 ] || { [ -n "$md" ] && ! md_ok "$text"; }; then
        printf '%s\n' "$text" >> "$T/refused"
        echo '{"ok":false,"error_code":400,"description":"Bad Request: cannot parse entities"}'
    else
        echo '{"ok":true,"result":{"message_id":7}}'
    fi
}
fresh() { rm -f "$T"/q.* "$T/sleeps"; : > "$T/cli"; }
sent() { local f; for f in "$T"/q.*; do [ -f "$f" ] && grep -c "^${1:-sendMessage} ${2:-}" "$f" >/dev/null && { cat "$f"; echo; }; done; }
count() { awk 'FNR == 1' "$T"/q.* 2>/dev/null | grep -c "^$1"; }

source "$T/functions.sh"

A=111 S=222 R=333 X=444 G=-100777
printf '%s\n' "$S|superadmin|Ops" "$R|reseller|Shop" > "$INSTALL_DIR/admins.conf"
KEY=0123456789abcdef0123456789abcdef
users() { printf 'my_user|%s|1700000000|true|0|0|0|0||\nbob|%s|1700000000|true|0|0|1000|0||\n' "$KEY" "$KEY" > "$SECRETS_FILE"; }
users
echo 'https://hook.example.org/x' > "$INSTALL_DIR/webhooks.conf"
conf() {
    printf "%s='%s'\n" TELEGRAM_ENABLED true TELEGRAM_BOT_TOKEN 1:x TELEGRAM_CHAT_ID "$A" TELEGRAM_ALERTS_ENABLED true \
        TELEGRAM_SERVER_LABEL my_srv PROXY_PORT 443 PROXY_DOMAIN 'cloudflare.com, www.wikipedia.org' MASKING_ENABLED true \
        TELEGRAM_HISTORY_ENABLED false TELEGRAM_INTERVAL 6 > "$SETTINGS_FILE"
    [ $# -eq 0 ] || printf "%s='%s'\n" "$@" >> "$SETTINGS_FILE"
    load_tg_settings
}
conf
echo '{"ok":true,"result":[{"status":"creator","user":{"id":111,"is_bot":false}}]}' > "$T/admins"
STATE=running
update_traffic() { :; }
UID_N=100
# say <chat> <from> <text as JSON> [extra message fields]
say() {
    fresh; UID_N=$((UID_N + 1))
    _consume_updates "{\"ok\":true,\"result\":[{\"update_id\":$UID_N,\"message\":{\"message_id\":5,\"from\":{\"id\":$2},$4\"chat\":{\"id\":$1},\"text\":\"$3\"}}]}" >/dev/null 2>&1
    wait
}
tap() {
    fresh; UID_N=$((UID_N + 1))
    _consume_updates "{\"ok\":true,\"result\":[{\"update_id\":$UID_N,\"callback_query\":{\"id\":\"q\",\"from\":{\"id\":$2},\"message\":{\"message_id\":5,\"chat\":{\"id\":$1}},\"data\":\"$3\"}}]}" >/dev/null 2>&1
    wait
}

echo "Telegram bot"

# ── Settings that stopped the daemon ─────────────────────────
conf TELEGRAM_INTERVAL 09 TELEGRAM_HISTORY_INTERVAL_MIN 08 QOS_LIMIT_MBPS x
check "leading zeros and text in numbers are cleaned" "9 8 0" "$TELEGRAM_INTERVAL $TELEGRAM_HISTORY_INTERVAL_MIN $QOS_LIMIT_MBPS"
conf TELEGRAM_INTERVAL 0
check "an interval of 0 becomes the default" 6 "$TELEGRAM_INTERVAL"
conf

# ── Webhooks ─────────────────────────────────────────────────
say $A $A "/mp_link"
has "links go to the admin" "$KEY" "$(sent)"
check "no reply goes to a webhook" 0 "$(count webhook)"
fresh; tg_send "🔴 *Alert*: Proxy is down"; wait
check "an alert goes to the webhook once" 1 "$(count webhook)"
fresh; tg_send "🔴 Secret *my_user* and a\\\\_b"; wait
has "a label keeps its underscore there" "Secret my_user and a_b" "$(sent webhook)"
fresh; tg_send "new key $KEY"; tg_send "https://t.me/proxy?server=1"; wait
check "a key or link never goes to a webhook" 0 "$(count webhook)"
echo fail > "$T/mode"; fresh
tg_send "🔴 again" event; check "a failed alert is reported" 1 "$?"
tg_send "🔴 again" event; wait
check "the webhook gets an alert that is tried again once" 1 "$(count webhook)"
rm -f "$T/mode"

# ── Answers go to who asked ──────────────────────────────────
for c in /mp_status /mp_secrets /mp_link "/mp_add zed" /mp_limits /mp_traffic /mp_health /mp_digest /mp_fleet /mp_lockdown /mp_update /mp_restart; do
    say $S $S "$c"
    check "$c answers the second administrator" "yes 0" "$([ "$(count "sendMessage $S")" -gt 0 ] && echo yes) $(count "sendMessage $A")"
done

# ── Groups ───────────────────────────────────────────────────
conf TELEGRAM_CHAT_ID "$G"
say $G $A "/mp_status"; has "a group administrator is obeyed" "Status" "$(sent)"
say $G $X "/mp_disable bob"; check "a member is refused" "" "$(cat "$T/cli")"
has "and told why" "Only the administrators of this group" "$(sent)"
tap $G $X m; check "a member cannot change the card of an administrator" 0 "$(count editMessageText)"
tap $G $X "c:remove:bob"; check "a member's button is refused" "" "$(cat "$T/cli")"
say $G $R "/mp_disable bob"; check "a reseller keeps the reseller role in the group" "" "$(cat "$T/cli")"
say $G $S "/mp_status"; has "an administrator from admins.conf is obeyed" "Status" "$(sent)"
say $G 1087968824 "/mp_status" "\"sender_chat\":{\"id\":$G},"; has "an anonymous administrator is obeyed" "Status" "$(sent)"
say $G 136817688 "/mp_disable bob" '"sender_chat":{"id":-100999},'; check "a channel in the group is refused" "" "$(cat "$T/cli")"
hasnt "the shared channel account is never suggested" 136817688 "$(sent)"
tap $G $A "g:a"; say $G $X "mallory"; check "a member cannot answer the prompt of an administrator" "" "$(cat "$T/cli")"
say $G $A "newuser"; has "the administrator can" "secret add newuser" "$(cat "$T/cli")"
say $G $A "/mp_status@other_bot"; check "a command for another bot is left alone" 0 "$(count sendMessage)"
say $G $A "/mp_status@My_Test_Bot"; has "the own name works" "Status" "$(sent)"
conf

# ── A command without arguments gets an answer ───────────────
for c in /mp_add /mp_rotate /mp_enable /mp_disable /mp_remove /mp_setlimit /mp_broadcast /mp_voucher /reply /my_status /redeem /voucher /support; do
    say $A $A "$c"; check "$c alone gets an answer" yes "$([ "$(count sendMessage)" -gt 0 ] && echo yes)"
done
say $X $X "/start abc"; has "/start from a link works" "Welcome" "$(sent)"

# ── Text ─────────────────────────────────────────────────────
rm -f "$T/refused"
for c in /start /help /mp_help /mp_status /mp_secrets /mp_link /mp_health /mp_traffic /mp_limits /mp_digest /mp_fleet /mp_upstreams /mp_lockdown "/mp_rotate my_user" "/mp_disable my_user" "/mp_setlimit my_user 5" "/my_status my_user" "/mp_voucher list" /mp_update "/mp_add new_user" "/redeem no_pe"; do
    say $A $A "$c"
done
for c in m m:h u:l:0 u:s:my_user:0 u:m:my_user:0 e:x:my_user:0 e:z:my_user:q a:remove:my_user k s g y y:d y:f y:v y:u; do tap $A $A "$c"; done
for STATE in stopped; do for c in /mp_status /mp_health; do say $A $A "$c"; done; tap $A $A m; done
has "the menu shows a stopped proxy" "Stopped" "$(sent editMessageText)"
STATE=running
say $X $X '/support hi [there *x _y\n`z'
has "a ticket with special characters arrives, with all lines" "z" "$(sent sendMessage $A)"
has "and is confirmed" "Ticket Received" "$(sent sendMessage $X)"
check "every reply was text that Telegram accepts" "" "$(cat "$T/refused" 2>/dev/null)"
echo fail > "$T/mode"; say $X $X '/support hello'; rm -f "$T/mode"
hasnt "a ticket that did not arrive is not confirmed" "Received" "$(sent sendMessage $X)"

say $A $A '/mp_broadcast line1\nline2'
has "a broadcast keeps its lines" $'line1\nline2' "$(cat "$T/cli")"
has "a broadcast reports its result" "Broadcast started" "$(sent)"

for i in $(seq 1 150); do echo "customer_$i|$KEY|1700000000|true|0|0|0|0||"; done >> "$SECRETS_FILE"
rm -f "$T/refused"
say $A $A /mp_limits
check "a long reply is sent in parts" "yes " "$([ "$(count sendMessage)" -gt 1 ] && echo yes) $(cat "$T/refused" 2>/dev/null)"
check "no user is missing" 150 "$(sent | sed 's/\\//g' | grep -o 'customer_[0-9]*' | sort -u | wc -l | tr -d ' ')"
tap $A $A k:s:T23456789_123456789_123456789_12:0
printf 'L23456789_123456789_123456789_12|%s|1|true|0|0|0|0||\n' "$KEY" > "$SECRETS_FILE"
printf 'T23456789_123456789_123456789_12|0|0|0|0|\n' > "$INSTALL_DIR/templates.conf"
tap $A $A k:s:T23456789_123456789_123456789_12:0
has "a user that fits on no button is named" "L23456789" "$(sent editMessageText | sed 's/\\//g')"
users

# ── Server address and link ──────────────────────────────────
C="$INSTALL_DIR/relay_stats/.public_ip"
rm -f "$C"; echo ip2 > "$T/mode"; fresh
check "a second site is asked for the address" 203.0.113.7 "$(get_cached_ip)"
fresh; x=$(get_cached_ip; get_cached_ip); check "the address is looked up once" 0 "$(count lookup)"
rm -f "$C"; echo noip > "$T/mode"; fresh; x=$(get_cached_ip); x=$(get_cached_ip)
check "a failed lookup is not repeated for each message" yes "$([ "$(count lookup)" -le 3 ] && echo yes)"
rm -f "$C" "$T/mode"
say $A $A "/mp_link"
has "links use the first domain of the pool" "ee${KEY}636c6f7564666c6172652e636f6d" "$(sent)"
hasnt "and not the whole list" "636f6d2c" "$(sent)"

# ── Temporary errors ─────────────────────────────────────────
echo once > "$T/mode"; say $A $A /mp_status
check "a reply is sent again after the wait Telegram asks for" "2 7" "$(count sendMessage) $(cat "$T/sleeps")"
echo same > "$T/mode"; fresh; tg_edit $A 5 "*x*"
check "an unchanged card is left as it is" 1 "$(count editMessageText)"
rm -f "$T/mode"

# ── What strangers see ───────────────────────────────────────
tap $X $X m; hasnt "a stranger does not see server figures" "live" "$(sent editMessageText)"
hasnt "nor buttons that do nothing" "Users" "$(sent editMessageText)"

# ── Values ───────────────────────────────────────────────────
conf CLOUD_BACKUP_ENABLED true QOS_LIMIT_MBPS 50
say $A $A /mp_digest; has "the digest shows the QoS limit" "50" "$(sent)"
conf
tap $A $A "k:p:T23456789_123456789_123456789_12:x"; say $A $A garbage
hasnt "a rejected template value is not reported as saved" "✅" "$(sent)"
tap $A $A "e:x:my_user:0"; hasnt "the expiry card tells how presets count" "from today" "$(sent editMessageText)"
tap $A $A m:h; hasnt "the help card shows no table format" "|" "$(sent editMessageText)"

# ── While the setup wizard reads the messages ────────────────
echo '{"ok":true,"result":[{"update_id":1,"message":{"message_id":5,"chat":{"id":444},"from":{"id":444},"text":"/start"}}]}' > "$T/updates"
date +%s > "$INSTALL_DIR/relay_stats/.tg_setup"; fresh; process_commands
check "the bot leaves the messages to the wizard" 0 "$(count getUpdates)"
echo 1000000000 > "$INSTALL_DIR/relay_stats/.tg_setup"; process_commands
check "an old mark is ignored" 1 "$(count getUpdates)"
rm -f "$INSTALL_DIR/relay_stats/.tg_setup" "$T/updates"

# ── Main loop ────────────────────────────────────────────────
ROUNDS=1
loop() { fresh; ( process_commands() { ROUNDS=$((ROUNDS - 1)); [ "$ROUNDS" -gt 0 ] || exit 0; }; flock() { return 0; }; _tg_periodic_report() { :; }; source "$T/loop.sh" ) >/dev/null 2>&1; }
day() { date -u -d "@$(( $(date +%s) + $1 ))" +%Y-%m-%dT%H:%M:%SZ; }
EXPIRED="$INSTALL_DIR/relay_stats/.expiry_alerts_sent"
{ echo "wk_1|$KEY|1|true|0|0|0|$(day 500000)||"; echo "d3|$KEY|1|true|0|0|0|$(day 200000)||"; echo "h5|$KEY|1|true|0|0|0|$(day 18000)||"
  echo "gone|$KEY|1|true|0|0|0|$(day -3600)||"; echo "old|$KEY|1|true|0|0|0|$(day -9000000)||"; echo "far|$KEY|1|true|0|0|0|$(day 800000)||"; } > "$SECRETS_FILE"
echo fail > "$T/mode"; loop; rm -f "$T/mode"
check "a failed expiry alert is not marked as sent" 0 "$(grep -c '^[wdhg]' "$EXPIRED")"
rm -f "$T/refused"; loop; s=$(sent)
has "7 days before: an alert" "*wk_1* expires in *6 day(s)*" "$s"
has "3 days before: an alert" "*d3* expires in *3 day(s)*" "$s"
has "24 hours before: an alert" "*h5* expires in *less than 24 hours*" "$s"
has "after the end: expired" "*gone* expired on" "$s"
check "4 alerts in all" "4 " "$(count sendMessage) $(cat "$T/refused" 2>/dev/null)"
ROUNDS=2; loop; check "each alert is sent once" 0 "$(count sendMessage)"

users
printf 'my_user|700|900\nbob|600|600\n' > "$INSTALL_DIR/relay_stats/user_traffic"
rm -f "$INSTALL_DIR/connection.log"
sed -i 's/true|0|0|1000/true|0|0|0/' "$SECRETS_FILE"
ROUNDS=1; loop; check "a restart does not log old traffic again" "" "$(cat "$INSTALL_DIR/connection.log" 2>/dev/null)"

# The sweep resets the counter of a user who is over the limit
users
printf 'bob|0|0\nmy_user|0|0\n' > "$T/zero"
loop
check "a quota reset does not disable the user again" 0 "$(grep -c 'secret disable' "$T/cli")"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
