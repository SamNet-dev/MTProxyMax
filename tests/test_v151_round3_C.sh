#!/bin/bash
# Third round of fixes: alerts and messages of the bot while Telegram or the disk fails,
# answers to vouchers, a slave that is down, port conflicts of the portal, the Web UI and
# extra instances, the chat for off-site backups, and the calendar file.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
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
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }

check_root() { :; }
docker() { echo "$*" >> "$T/docker"; case "$1" in inspect) [ -f "$T/container" ] ;; *) return 1 ;; esac; }
curl() { return 1; }
is_proxy_running() { return 1; }
flush_traffic_to_disk() { :; }
quiet save_settings
quiet telegram_generate_service_script
quiet replication_generate_sync_script
# Runs a part in the environment of the bot daemon, without its main loop
sed '/^exec 7>/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh" > "$T/bot.sh"

echo "Vouchers"
reason() { voucher_redeem "$1" tg_1 2>&1 </dev/null | plain; }
CODE=MTP-11111111-22222222
printf '%s|1073741824|3|15|5|standard|ACTIVE|2026-01-01 00:00:00 UTC|-|-\n' "$CODE" > "$VOUCHERS_FILE"
secret_add() { return 1; }
FAILED=$(reason "$CODE")
has "a failure of the server says that the voucher stays valid" "stays valid" "$FAILED"
check "and it does" 1 "$(grep -c '|ACTIVE|' "$VOUCHERS_FILE")"
UNKNOWN=$(reason MTP-00000000-00000000)
SLAVE=$(REPLICATION_ROLE=slave; quiet save_settings; _refuse_on_slave 2>&1 | plain)
quiet save_settings

echo "Bot"
printf '%s\n' '#!/bin/bash' 'cat "$T/says" >&2; exit 1' > "$INSTALL_DIR/mtproxymax"
chmod +x "$INSTALL_DIR/mtproxymax"
bot() (
    source "$T/bot.sh"
    TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=111 PROXY_METRICS_PORT=9090
    load_tg_settings() { :; }
    sleep() { :; }
    "$@"
)
hooks() {
    webhook_send() { echo "$1" >> "$T/hooks"; }
    _tg_send_pieces() { [ ! -f "$T/down" ]; }
    : > "$T/hooks"; : > "$T/down"
    tg_send "Proxy is down"; tg_send "Proxy is down"
    grep -c . "$T/hooks"
    : > "$T/hooks"
    tg_send "a ends in 3 days" a:3d; tg_send "a ends in 2 days" a:3d
    rm -f "$T/down"; tg_send "a ends in 2 days" a:3d; tg_send "a ends again" a:3d
    grep -c . "$T/hooks"
}
check "each incident reaches the webhooks while Telegram is down; one that is tried again only once" "2 2" "$(echo $(bot hooks))"

offsets() {
    curl() {
        local a prev=""
        for a in "$@"; do [ "$prev" != -K ] || sed -n 's/.*offset=\([0-9]*\).*/\1/p' "$a" >> "$T/offsets"; prev="$a"; done
        echo '{"ok":true,"result":[{"update_id":41,"message":{"message_id":5,"from":{"id":9},"chat":{"id":9},"text":"hi"}}]}'
    }
    _process_cmd() { :; }
    : > "$T/offsets"
    OFFSET_FILE="$1"
    process_commands; process_commands
    [ -z "${2:-}" ] || TELEGRAM_BOT_TOKEN="$2"
    process_commands
    echo $(cat "$T/offsets")
}
check "a message is not asked for again when its number cannot be saved" "0 42 42" "$(bot offsets "$T/missing/tg_offset" 2>/dev/null)"
check "another bot starts from its own number" "0 42 0" "$(bot offsets "$T/missing/tg_offset" 2:y 2>/dev/null)"
if [ -e /dev/full ]; then
    echo 40 > "$T/tg_offset"; ln -s /dev/full "$T/tg_offset.tmp"
    bot offsets "$T/tg_offset" >/dev/null 2>&1
    check "a full disk does not empty the file" 40 "$(cat "$T/tg_offset")"
    rm -f "$T/tg_offset" "$T/tg_offset.tmp"
fi
check "with space the number is saved" "0 42 42 42" "$(bot offsets "$T/tg_offset") $(cat "$T/tg_offset")"

redeem() { tg_send_to() { echo "$2"; }; printf '%s\n' "$1" > "$T/says"; _process_cmd 1 777 "/redeem $CODE"; }
has "the customer keeps a good code" "stays valid" "$(bot redeem "$FAILED")"
has "a wrong code is called invalid" "invalid, expired" "$(bot redeem "$UNKNOWN")"
has "so is a used one" "invalid, expired" "$(bot redeem "  [✗] Voucher '$CODE' is already REDEEMED.")"
has "an account without its voucher marked is explained" "Your account" "$(bot redeem "  [✗] Account was updated, but voucher status could not be saved")"
has "other trouble is not blamed on the code" "Keep your voucher" "$(bot redeem "  [✗] something else")"
has "a refused change on a slave gives the reason" "this server is a replication slave" "$(bot _tg_reason "$SLAVE")"
printf '%s\n' "$SLAVE" > "$T/says"
answer() { tg_send_to() { echo "$2"; }; _tg_header() { :; }; _check_tg_role() { echo superadmin; }; _process_cmd 1 111 "$1"; }
has "also for vouchers" "this server is a replication slave" "$(bot answer "/mp_voucher create 1 1G 3")"
check "a message without a mark is still shown" "last line" "$(bot _tg_reason $'first line\nlast line')"

metrics() {
    curl() {
        case "$*" in
            *:9090/*) printf 'telemt_uptime_seconds 500\ntelemt_connections_total 10\ntelemt_user_connections_current{user="a"} 1\ntelemt_user_unique_ips_current{user="a"} 1\n' ;;
            *:9092/*) printf 'telemt_uptime_seconds 5\ntelemt_connections_total 30\ntelemt_user_connections_current{user="b"} 4\ntelemt_user_unique_ips_current{user="b"} 2\n' ;;
        esac
    }
    _cb_edit() { echo "$1"; }
    echo $(_cb_user_metrics | sort)
    _cb_render_engine
}
echo '9443|9092|true|second' > "$INSTANCES_FILE"
OUT=$(bot metrics)
has "the user cards count connections on an extra port" "a|1|1 b|4|2" "$OUT"
has "so does the engine card" "live 5" "$OUT"
has "which adds up the totals" "total 40" "$OUT"

echo "Extra instance on the main port"
printf '8444|9093|true|second\n9555|9095|true|third\n' > "$INSTANCES_FILE"
_port_blocked() { return 1; }
_engine_listeners() { :; }
_generate_instance_config() { :; }
_launch_instance_container() { echo "$1" >> "$T/launched"; }
_remove_unlisted_instances() { :; }
PROXY_PORT=8444
quiet _check_proxy_port 8444
check "it does not keep the main proxy from a restart" 0 "$?"
: > "$T/launched"; : > "$T/docker"; : > "$T/container"
OUT=$(_start_all_instances 2>&1)
check "only the other instance is started" 9555 "$(cat "$T/launched")"
check "a container of it is removed" 1 "$(grep -c '^rm -f mtproxymax-8444' "$T/docker")"
has "the message names the way out" "mtproxymax port" "$OUT"
rm -f "$T/container"
PROXY_PORT=443
quiet _check_proxy_port 8444
check "a move to the port of an instance is still refused" 1 "$?"
rm -f "$INSTANCES_FILE"

echo "Portal and Web UI"
if [ -r /proc/net/tcp ]; then
    sleep 60 </dev/null >/dev/null 2>&1 3>&- 4>&- 5>&- 6>&- 7>&- 8>&- 9>&- & # no sockets of its own
    IDLE=$!
    ( _listening_sockets() { echo 1; }; _pid_listens_on "$IDLE" 80 )
    check "a process without sockets listens on nothing" 1 "$?"
    ( _listening_sockets() { echo 1; }; _pid_listens_on 0 80 )
    check "one that cannot be read gets the benefit of the doubt" 0 "$?"
    kill "$IDLE"
fi
if command -v python3 >/dev/null 2>&1 && [ -r /proc/net/tcp ]; then
    python3 -I -c '
import socket, sys, time
s = socket.socket(); s.bind(("127.0.0.1", 0)); s.listen(1)
open(sys.argv[1], "w").write(str(s.getsockname()[1])); time.sleep(60)' "$T/busy" >/dev/null 2>&1 &
    HOLDER=$!
    for _ in $(seq 50); do [ ! -s "$T/busy" ] || break; sleep 0.1 2>/dev/null || sleep 1; done
    BUSY=$(cat "$T/busy")
    _web_server_kill() { echo kill >> "$T/killed"; }
    _web_service_start() { return 0; }
    _web_service_remove() { :; }
    : > "$T/killed"
    OUT=$(portal_serve "$BUSY" --bind 127.0.0.1 2>&1)
    has "the portal refuses a busy port with --bind" "already in use" "$OUT"
    OUT=$(webui_start --port "$BUSY" --bind localhost 2>&1)
    has "so does the Web UI on another address" "already in use" "$OUT"
    OUT=$(portal_serve "$BUSY" --bind 192.0.2.1 2>&1)
    has "an address of another server is refused" "not an address of this server" "$OUT"
    check "the running servers are left alone" "" "$(cat "$T/killed")"
    # The server that is replaced may hold the port
    mkdir -p "$PORTAL_DIR"; echo "$HOLDER" > "$PORTAL_PID_FILE"
    check "our own server is no obstacle" 0 "$(_web_bind_check "$PORTAL_PID_FILE" python3 "$BUSY" 127.0.0.1 >/dev/null 2>&1; echo $?)"
    kill "$HOLDER"
fi

get_public_ip() { echo 203.0.113.9; }
address() {
    echo 198.51.100.5 > "$INSTALL_DIR/.public_ip"; touch -t 202601010000 "$INSTALL_DIR/.public_ip"
    sed -i "s/^WEBUI_ENABLED=.*/WEBUI_ENABLED='$1'/" "$SETTINGS_FILE"
    ( set -eo pipefail; cli_main sweep ) </dev/null >/dev/null 2>&1
    cat "$INSTALL_DIR/.public_ip"
}
check "the regular check keeps the address for the Web UI fresh" 203.0.113.9 "$(address true)"
check "it looks up nothing when the Web UI is off" 198.51.100.5 "$(address false)"

echo "Off-site backup"
for chat in @mychannel 12345 -1001234567890; do
    check "chat ${chat} is accepted" 0 "$(quiet backup_cloud_toggle telegram "$chat"; echo $?)"
done
quiet backup_cloud_toggle telegram @mychannel
for chat in https://t.me/x 'a;b' @ab name; do
    check "'${chat}' is refused" "1 @mychannel" "$(quiet backup_cloud_toggle telegram "$chat"; echo $?) $(sed -n 's/^target=//p' "$CLOUD_BACKUP_FILE")"
done
check "a path for rclone is no chat" 0 "$(quiet backup_cloud_toggle rclone remote:dir; echo $?)"
quiet backup_cloud_toggle telegram @mychannel
curl() { printf '%s\n' "$@" > "$T/args"; echo '{"ok":true}'; }
load_tg_settings() { TELEGRAM_BOT_TOKEN=1:x; }
echo x > "$T/b.tar.gz"
quiet backup_cloud_push "$T/b.tar.gz"
check "curl gets the name of a channel as text" --form-string "$(grep -B1 '^chat_id=@mychannel$' "$T/args" | head -1)"
curl() { return 1; }

echo "Calendar"
printf 'wp="true"\ntouch "%s/ran"; hb="true"\nhb=true\r\n' "$T" > "$INSTALL_DIR/calendar.conf"
OUT=$(run_calendar status 2>&1 | plain)
check "the file is not run as a program" no "$([ -e "$T/ran" ] && echo yes || echo no)"
check "its two settings are shown" 2 "$(grep -c ENABLED <<< "$OUT")"
printf 'wp="false"\nhb="true"' > "$INSTALL_DIR/calendar.conf"
check "also without a last line end" 1 "$(run_calendar status 2>&1 | grep -c ENABLED)"

echo "Replication"
REPLICATION_ROLE=master REPLICATION_ENABLED=true REPLICATION_LOG="$T/sync.log"
quiet save_settings
mkdir -p "$T/bin"; echo 'a|0123456789abcdef0123456789abcdef|1|true|0|0|0|0||' > "$SECRETS_FILE"
# The slave: runs the apply command for real, and loses the connection after one line
cat > "$T/bin/ssh" <<'FAKE'
#!/bin/bash
for last; do :; done
case "$last" in
    *"replication apply"*) echo apply >> "$T/applied"
        if [ -f "$T/cut" ]; then sh -c "$last" 2>&1 | head -n 1; exit 255; fi
        sh -c "$last" ;;
    *) printf 'mtproxymax-role=slave\nmtproxymax-had=secrets.conf\nmtproxymax-up=%s\n' "$(cat "$T/up")" ;;
esac
FAKE
printf '#!/bin/bash\nexit 0\n' | tee "$T/bin/rsync" > "$T/bin/flock"
printf '#!/bin/bash\nshift\nexec "$@"\n' > "$T/bin/sudo"
cat > "$INSTALL_DIR/mtproxymax" <<'FAKE'
#!/bin/bash
replication_apply() { :; }
echo '  [i] one'; sleep 1; echo '  [i] two'; echo '  [i] three'
cat "$T/says"; echo done > "$T/finished"
exit "$(cat "$T/rc")"
FAKE
chmod +x "$T/bin"/* "$INSTALL_DIR/mtproxymax"
sync_with() { # <container up> <last status>
    echo "$1" > "$T/up"; rm -f "$T/applied" "$T/finished"
    printf '10.9.9.9|22|one|true|0|%s\n' "$2" > "$INSTALL_DIR/replication.conf"
    PATH="$T/bin:$PATH" timeout 60 bash "$INSTALL_DIR/mtproxymax-sync.sh" >/dev/null 2>&1
    load_replication
    echo "$([ -e "$T/applied" ] && echo applied || echo nothing) ${REPL_STATUS[0]}"
}
echo 0 > "$T/rc"; : > "$T/says"
check "a slave that runs and is in sync is left alone" "nothing ok" "$(sync_with true ok)"
check "one that is down is started" "applied ok" "$(sync_with false ok)"
has "and the log says so" "DOWN" "$(cat "$T/sync.log")"
check "without an answer from Docker nothing is guessed" "nothing ok" "$(sync_with "" ok)"
check "one that was stopped by hand stays stopped" "nothing stopped" "$(sync_with false stopped)"
echo 'The proxy on this slave was stopped by hand and stays stopped' > "$T/says"
check "a stop by hand is noticed" "applied stopped" "$(sync_with false ok)"
echo '  [✗] no space' > "$T/says"; echo 3 > "$T/rc"
check "a slave that cannot start is an error" "applied error" "$(sync_with false ok)"
has "with its reason" "no space" "$(tail -n 2 "$T/sync.log")"
echo 0 > "$T/rc"; : > "$T/cut"
sync_with false ok >/dev/null
for _ in 1 2 3 4; do [ ! -e "$T/finished" ] || break; sleep 1; done
check "the slave finishes when the connection breaks" done "$(cat "$T/finished" 2>/dev/null)"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failures"
[ "$TESTS_FAILED" -eq 0 ]
