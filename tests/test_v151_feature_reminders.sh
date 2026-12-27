#!/bin/bash
# Reminders for customers: who gets one, when, once, in which language, and that a
# problem with Telegram or the disk neither repeats nor loses them silently.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy"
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }

# ── A server with its own clock and engine, and Telegram ─────
export SKEW=0
date() { # "now" is the real time and SKEW
    case "$*" in
    "+%s") echo $(($(command date +%s) + SKEW)) ;;
    "-u +%Y-%m-%dT%H:%M:%SZ") command date -u -d "@$(($(command date +%s) + SKEW))" +%Y-%m-%dT%H:%M:%SZ ;;
    *) command date "$@" ;;
    esac
}
check_root() { :; }
docker() { case "$*" in *StartedAt*) echo t1 ;; *) return 1 ;; esac; }
is_proxy_running() { return 0; }
restart_proxy_container() { return 0; }
reload_proxy_config() { return 0; }
get_public_ip() { echo 203.0.113.1; }
_fetch_metrics() { [ ! -f "$T/down" ] || return 1; echo "telemt_uptime_seconds 5"; }
sleep() { echo "$1" >> "$T/sleeps"; }
mode() { if [ -n "$1" ]; then echo "$1" > "$T/mode"; else rm -f "$T/mode"; fi; }
curl() {
    local a prev="" url="" text="" chat="" m; m=$(cat "$T/mode" 2>/dev/null)
    for a in "$@"; do
        case "$prev" in -K) url=$(sed -n 's/^url = "\(.*\)"$/\1/p' "$a") ;; esac
        case "$a" in text=*) text="${a#text=}" ;; chat_id=*) chat="${a#chat_id=}" ;; esac
        prev="$a"
    done
    case "$url" in *api.telegram.org*) ;; *) return 1 ;; esac
    case "$url" in *getMe) [ "$m" != offline ] || return 7; echo '{"ok":true,"result":{"id":1}}'; return 0 ;; esac
    echo "$chat" >> "$T/tried"
    case "$m" in
    connect) return 7 ;;
    timeout) return 28 ;;
    blocked) echo '{"ok":false,"error_code":403,"description":"Forbidden: bot was blocked by the user"}' ;;
    busy) echo '{"ok":false,"error_code":500,"description":"x"}' ;;
    *) echo "$chat $text" >> "$T/sent"; echo '{"ok":true,"result":{"message_id":7}}' ;;
    esac
}
KEY=0123456789abcdef0123456789abcdef
STATE="$INSTALL_DIR/relay_stats/.reminders"
day() { command date -u -d "@$(($(command date +%s) + SKEW + $1))" +%Y-%m-%dT%H:%M:%SZ; }
# users "<label> <on> <quota> <expiry> [used]" ...
users() {
    local u l on q x n
    : > "$SECRETS_FILE"; : > "$INSTALL_DIR/relay_stats/user_traffic"
    for u; do
        read -r l on q x n <<< "$u"
        echo "$l|$KEY|1700000000|$on|0|0|$q|$x||" >> "$SECRETS_FILE"
        echo "$l|${n:-0}|0" >> "$INSTALL_DIR/relay_stats/user_traffic"
    done
}
# One check: who got which message, as "<chat>:<first words>"
pass() { : > "$T/sent"; : > "$T/tried"; : > "$T/sleeps"; ( run_reminders ) >/dev/null 2>&1; got; }
got() {
    sed -n 's/^\([0-9]*\) .*\*You have used \([0-9]*%\).*/\1:\2/p; s/^\([0-9]*\) .*ends soon.*/\1:3d/p
        s/^\([0-9]*\) .*less than 24 hours.*/\1:1d/p; s/^\([0-9]*\) .*has expired.*/\1:expired/p
        s/^\([0-9]*\) .*is used up.*/\1:empty/p' "$T/sent" | tr '\n' ' ' | sed 's/ $//'
}
row() { sed -n "s/^$1|//p" "$STATE" | cut -d'|' -f1-4; }
G=1000000000
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=111
quiet save_settings

echo "Reminders for customers"

# ── Off by default, on without old news ──────────────────────
users "tg_1 true $G 0 990000000" "tg_2 false $G $(day -3600)" "bob true $G 0 850000000"
check "off by default" "false " "$REMIND_ENABLED $(pass)"
check "and nothing is written" no "$([ -e "$STATE" ] && echo yes || echo no)"
quiet cli_main remind on; check "on" "0 REMIND_ENABLED='true'" "$? $(grep ^REMIND_ENABLED "$SETTINGS_FILE")"
load_settings
check "the present state is noted, only for accounts of the bot" "2|0|0|0 0|2|1|0 " "$(row tg_1) $(row tg_2) $(row bob)"
check "and nobody gets old news" "" "$(pass)"

# ── The five messages, each once ─────────────────────────────
users "tg_1 true $G 0 100"; rm -f "$STATE"; pass >/dev/null
at() { users "tg_1 true $G 0 $1"; pass; }
check "79%: nothing" "" "$(at 799999999)"
check "80%: a message" "1:80%" "$(at 800000000)"
check "81%: no second one" "" "$(at 810000000)"
check "95%: a message" "1:95%" "$(at 951000000)"
check "99%: no second one" "" "$(at 990000000)"
check "all used: the end" "1:empty" "$(at "$G")"
check "without an end date there is no line about it" 0 "$(grep -c "Valid until\|Never\|Days left" "$T/sent")"
users "tg_1 false $G 0 $G"; echo "tg_1|quota" > "$INSTALL_DIR/secrets_disabled.conf"
check "also once" "" "$(pass)"
check "jumping over a step sends one message" "1:97%" "$(rm -f "$STATE" "$INSTALL_DIR/secrets_disabled.conf"; at 1 >/dev/null; at 970000000)"

E=$(day 400000)
users "tg_1 true 0 $E"; rm -f "$STATE"; pass >/dev/null
SKEW=$((400000 - 259100)); check "3 days before the end" "1:3d" "$(pass)"
has "with the days that are left" "Days left: 3" "$(cat "$T/sent")"
check "once" "" "$(pass)"
SKEW=$((400000 - 170000)); pass >/dev/null    # Longer than two days without a check is a pause
SKEW=$((400000 - 80000)); check "1 day before" "1:1d" "$(pass)"
has "with the date" "Valid until: ${E:0:10} ${E:11:5} UTC" "$(cat "$T/sent")"
has "and how to renew" "/redeem <code>" "$(cat "$T/sent")"
SKEW=$((400000 + 60)); check "the end" "1:expired" "$(pass)"
users "tg_1 false 0 $E"; echo "tg_1|expiry" > "$INSTALL_DIR/secrets_disabled.conf"
check "once, also after it was turned off" "" "$(pass)"

# ── Renewal ──────────────────────────────────────────────────
rm -f "$INSTALL_DIR/secrets_disabled.conf"
E=$(day 400000); users "tg_1 true 0 $E"
check "a renewal is only noted" " 0|0|0|0" "$(pass) $(row tg_1)"
SKEW=$((SKEW + 160000)); check "and counts again" "1:3d" "$(pass)"
SKEW=0
users "tg_1 true $G 0 990000000"; rm -f "$STATE"; pass >/dev/null
users "tg_1 true $((G * 2)) 0 990000000"; check "a larger quota resets the steps" " 0|0|0|0" "$(pass) $(row tg_1)"
users "tg_1 true $((G * 2)) 0 1700000000"; check "and counts again" "1:85%" "$(pass)"
users "tg_1 true $((G * 2)) 0 0"; pass >/dev/null
users "tg_1 true $((G * 2)) 0 1700000000"; check "a reset of the usage too" "1:85%" "$(pass)"
users "tg_1 true $((G * 2)) 0 1590000000"; pass >/dev/null
users "tg_1 true $((G * 2)) 0 1700000000"; check "a small step back is no reset" "" "$(pass)"
: > "$T/down"; users "tg_1 true $((G * 2)) 0 0"; pass >/dev/null; rm -f "$T/down"
users "tg_1 true $((G * 2)) 0 1700000000"; check "nor is an engine that is down" "" "$(pass)"

# ── Who gets none ────────────────────────────────────────────
fresh() { rm -f "$STATE"; users "tg_1 true $G 0 1" "tg_2 true $G 0 1" "tg_3 true $G 0 1"; pass >/dev/null; }
fresh; users "tg_1 false $G 0 850000000" "tg_-100 true $G 0 850000000" "tg_x true $G 0 850000000" "tg_4 true $G 0 850000000"
echo "tg_1|admin" > "$INSTALL_DIR/secrets_disabled.conf"
check "somebody whom an admin turned off, other labels, a new account" "" "$(pass)"
rm -f "$INSTALL_DIR/secrets_disabled.conf"
fresh; users "tg_1 true $G 0 850000000"
REPLICATION_ROLE=slave; quiet save_settings
check "a slave sends nothing" "" "$(pass)"
check "and cannot be turned on" 1 "$(quiet run_remind on; echo $?)"
REPLICATION_ROLE=standalone; quiet save_settings
SKEW=$((3 * 86400)); check "after a long pause nothing old is sent" "" "$(pass)"
SKEW=0; check "nor when the clock was wrong" "" "$(pass)"
check "the check goes on after that" "1:96%" "$(users "tg_1 true $G 0 960000000"; pass)"
# The clock is behind, for example after a boot, and is corrected later
fresh; users "tg_1 true $G 0 850000000" "tg_2 true $G $(day 80000) 1"; cp "$STATE" "$T/before"
SKEW=-400; check "a clock that was set back sends nothing" "" "$(pass)"
check "and notes nothing" same "$(cmp -s "$STATE" "$T/before" && echo same)"
has "the status says so" "The clock of this server is behind the last check" "$(run_remind status 2>&1)"
SKEW=0; check "with the right clock the reminders are still due" "1:85%" "$(pass)"
check "and the status is quiet" 0 "$(run_remind status 2>&1 | grep -c "clock")"
E=$(day 400000); rm -f "$STATE"; users "tg_1 true 0 $E"; pass >/dev/null
SKEW=$((30 * 86400)); check "a clock that is a month ahead sends nothing" " 0|2|1|0" "$(pass) $(row tg_1)"
SKEW=0; check "and is forgotten when it is right again" " 0|0|0|0" "$(pass) $(row tg_1)"
SKEW=150000; check "so the reminder comes in time" "1:3d" "$(pass)"
SKEW=0
# All data used long before the end date: the message does not speak of 30 days left
for l in en fa ru; do
    rm -f "$STATE"; users "tg_1 true $G $(day 2592000) 1"; pass >/dev/null
    echo "1|$l|" > "$INSTALL_DIR/bot_languages.conf"; users "tg_1 true $G $(day 2592000) 1200000000"; pass >/dev/null
    check "$l: data used up, and no date or days left" "1 0" "$(grep -c '^1 🔴' "$T/sent") $(grep -c '📅\|🗓' "$T/sent")"
done
rm -f "$INSTALL_DIR/bot_languages.conf"

# ── Language and names ───────────────────────────────────────
printf '1|ru|fa\n2||fa\n' > "$INSTALL_DIR/bot_languages.conf"
fresh; users "tg_1 true $G 0 850000000" "tg_2 true $G 0 850000000" "tg_3 true $G 0 850000000"; pass >/dev/null
has "in the chosen language" "израсходовали 85%" "$(cat "$T/sent")"
has "in the language of the app" "85% از حجم" "$(cat "$T/sent")"
check "in the default language" "3:85%" "$(got)"
check "one message per second" "1 1" "$(tr '\n' ' ' < "$T/sleeps" | sed 's/ $//')"
rm -f "$INSTALL_DIR/bot_languages.conf"

# ── Telegram has problems ────────────────────────────────────
three() { fresh; users "tg_1 true $G 0 850000000" "tg_2 true $G 0 850000000" "tg_3 true $G 0 850000000"; }
for m in offline connect busy; do
    three; mode $m; pass >/dev/null; n=$(wc -l < "$T/tried" | tr -d ' ')
    mode ""; check "$m: sent later" "yes 1:85% 2:85% 3:85%" "$([ "$n" -le 4 ] && echo yes) $(pass)"
done
three; mode timeout; pass >/dev/null; mode ""
check "no answer: perhaps it arrived, so it is not repeated" "2:85% 3:85%" "$(pass)"
three; printf '1\n2\n3\n' > "$INSTALL_DIR/bot_users.txt"; mode blocked; pass >/dev/null; mode ""
check "who blocked the bot is noted and off the list" "1|0|0|1 0" "$(row tg_1) $(wc -l < "$INSTALL_DIR/bot_users.txt" | tr -d ' ')"
users "tg_1 true $G 0 960000000" "tg_2 true $G 0 960000000"
check "and gets nothing more" "" "$(pass)"
three >/dev/null; mode blocked; pass >/dev/null; mode ""; echo 1 > "$INSTALL_DIR/bot_users.txt"
users "tg_1 true $G 0 960000000" "tg_2 true $G 0 960000000"
check "until that chat writes again" "1:96%" "$(pass)"
has "the status counts them" "Blocked the bot (no reminders until they write to it again): 1" "$(cli_main remind status 2>&1 | sed 's/\x1b\[[0-9;]*m//g')"

# ── Turned off, renewed or removed while the others get theirs
three
during() { # <what happens after the first message>
    : > "$T/sent"; ( sleep() { eval "$1"; }; eval "sleep() { $1; }"; run_reminders ) >/dev/null 2>&1; got
}
check "off stops the rest" "1:85%" "$(during "sed -i \"s/^REMIND_ENABLED=.*/REMIND_ENABLED='false'/\" \"\$SETTINGS_FILE\"")"
sed -i "s/^REMIND_ENABLED=.*/REMIND_ENABLED='true'/" "$SETTINGS_FILE"
three; check "a removed or renewed user is skipped" "1:85%" "$(during 'sed -i "/^tg_2/d; /^tg_3/s/|1000000000|/|9000000000|/" "$SECRETS_FILE"')"

# ── Disk, damage, many users ─────────────────────────────────
three; cp "$STATE" "$T/before"
check "a full disk sends nothing" "" "$(: > "$T/sent"; ( _replace_file_checked() { return 1; }; run_reminders ) >/dev/null 2>&1; got)"
check "and keeps the old state" same "$(cmp -s "$STATE" "$T/before" && echo same)"
check "with space again it goes on" "1:85% 2:85% 3:85%" "$(pass)"
printf '\0\0\ntg_1|x\n' > "$STATE"; check "a damaged file is noted anew, without messages" " 1|0|0|0" "$(pass) $(row tg_1)"
list=(); for i in $(seq 1 130); do list+=("tg_$i true $G 0 1"); done
rm -f "$STATE"; users "${list[@]}"; pass >/dev/null
sed -i 's/|1|0$/|850000000|0/' "$INSTALL_DIR/relay_stats/user_traffic"; pass >/dev/null
check "at most 100 messages in one check" 100 "$(wc -l < "$T/tried" | tr -d ' ')"
pass >/dev/null; check "the others get theirs in the next one" 30 "$(wc -l < "$T/tried" | tr -d ' ')"

# ── The command ──────────────────────────────────────────────
quiet cli_main remind sometimes; check "an unknown word is refused" 1 "$?"
quiet cli_main remind on now; check "and a second word" 1 "$?"
quiet cli_main remind off; check "off forgets everything" "0 REMIND_ENABLED='false' no" "$? $(grep ^REMIND_ENABLED "$SETTINGS_FILE") $([ -e "$STATE" ] && echo yes || echo no)"
load_settings
sed -i "s/^REMIND_ENABLED=.*/REMIND_ENABLED='maybe'/" "$SETTINGS_FILE"; load_settings
check "another value in the file means off" false "$REMIND_ENABLED"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
