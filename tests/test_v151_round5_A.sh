#!/bin/bash
# Fifth fix round: a clock that is set while the service runs, saves that are cut off by a
# lost connection, commands that start and stop the proxy at the same time, and values from
# an archive that somebody else made.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export TEST_ROOT INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$TEST_ROOT/tmp"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
trap 'command rm -rf "${TEST_ROOT:?}"' EXIT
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

LOG="$TEST_ROOT/commands.log" STATS="$INSTALL_DIR/relay_stats" PWN="$TEST_ROOT/pwned"
KEY=0123456789abcdef0123456789abcdef
quiet() { "$@" </dev/null >/dev/null 2>&1; }
logged() { grep -c -- "$1" "$LOG"; }
pwned() { if [ -e "$PWN" ]; then echo yes; rm -f "${PWN:?}"; else echo no; fi; }
check_root() { :; }
curl() { return 1; }
docker() { return 1; }
openssl() { return 1; }
get_public_ip() { echo 192.0.2.7; }
flush_traffic_to_disk() { :; }
_save_basics() {
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" > "$SETTINGS_FILE"
    printf '%s\n' "alice|$KEY|1|true|15|5|1000|2099-01-01T00:00:00Z||" > "$SECRETS_FILE"
}
_save_basics
: > "$LOG"

echo "Clock, cut-off saves, parallel restarts and foreign values, fifth round"

# ── Values from an archive (Vstate1) ─────────────────────────
CODE="x[\$(touch\${IFS}$PWN)]"
printf '%s\n' "PROXY_DOMAIN='a.com;touch\${IFS}$PWN,\$(touch\${IFS}$PWN)'" "REPLICATION_SSH_KEY_PATH='/k -o ProxyCommand=id'" > "$SETTINGS_FILE"
load_settings; load_secrets
check "a domain with shell code is not loaded" cloudflare.com "$PROXY_DOMAIN"
check "a key path with more ssh options is not loaded" "$INSTALL_DIR/.ssh/id_ed25519" "$REPLICATION_SSH_KEY_PATH"
for d in a.com "a.com, b-c.example.org" A.COM,b.com,; do
    printf '%s\n' "PROXY_DOMAIN='$d'" > "$SETTINGS_FILE"; load_settings
    check "the domain '$d' stays" "$d" "$PROXY_DOMAIN"
done
state_real=$(declare -f proxy_state)
proxy_state() { echo running; }
_port_listening() { return 0; }
PROXY_DOMAIN="a.com;touch\${IFS}$PWN,\$(touch\${IFS}$PWN)"
out=$(run_verify 2>&1 </dev/null)
check "verify runs nothing that is in a value" no "$(pwned)"
check "verify still counts" "1 1 1" "$(printf '%s\n' "$out" | sed 's/\x1b\[[0-9;]*m//g' | awk '/✓ Engine container running/ { a++ } /✓ At least one active secret/ { b++ } /✗ Docker running/ { c++ } END { print a+0, b+0, c+0 }')"
unset -f _port_listening
echo "9443|$CODE|true|x" > "$INSTANCES_FILE"
load_instances; quiet _next_free_metrics_port 9555
check "nor the metrics port of an extra instance" "no 9091" "$(pwned) ${INSTANCE_METRICS_PORTS[0]}"
rm -f "$INSTANCES_FILE"
_save_basics; load_settings; load_secrets
reload_real=$(declare -f reload_proxy_config)
reload_proxy_config() { :; }
for f in "$CODE|30|15|5" "500|$CODE|15|5" "500|30|$CODE|5" "500|30|15|$CODE"; do
    echo "MTP-A|$f|standard|ACTIVE|2026-01-01 00:00:00 UTC|-|-" > "$VOUCHERS_FILE"
    quiet voucher_redeem MTP-A alice; quiet voucher_redeem MTP-A new
    check "nor the limits of a voucher (${f%%|*})" "no ACTIVE" "$(pwned) $(cut -d'|' -f7- "$VOUCHERS_FILE" | grep -o ACTIVE)"
done
echo "MTP-A|500|30|15|5|standard|ACTIVE|2026-01-01 00:00:00 UTC|-|-" > "$VOUCHERS_FILE"
quiet voucher_redeem MTP-A new
check "an ordinary voucher works" new "$(cut -d'|' -f1 "$SECRETS_FILE" | grep -x new)"
eval "$reload_real"

# ── Bans (Vstate5, Vstate6) ──────────────────────────────────
iptables() { echo "iptables $*" >> "$LOG"; return 1; }
ip6tables() { echo "ip6tables $*" >> "$LOG"; return 1; }
iptables-save() { cat "$TEST_ROOT/rules"; }
ip6tables-save() { cat "$TEST_ROOT/rules"; }
iptables-restore() { cat >> "$LOG"; }
ip6tables-restore() { cat >> "$LOG"; }
: > "$TEST_ROOT/rules"
printf '%s\n' 11.1.1.1 0.0.0.0/0 9.9.9.9/0 0::/0 2001:db8::1 > "$BANLIST_FILE"
out=$(bans_reapply 2>/dev/null)
check "a ban of every address is not loaded" 0 "$(logged '/0')"
check "the others are" "1 1" "$(logged '-I INPUT -s 11.1.1.1 ') $(logged '-I INPUT -s 2001:db8:0:0:0:0:0:1 ')"
check "and it is named" 1 "$(printf '%s\n' "$out" | grep -c 'every address.* 0.0.0.0/0 9.9.9.9/0 0::/0')"
: > "$LOG"; echo '-A INPUT -m comment --comment mtproxymax-ban -j DROP' > "$TEST_ROOT/rules"
quiet bans_reapply
check "such a rule from before is removed" "1 1" "$(logged '-D INPUT -s 0.0.0.0/0 ') $(logged '-D INPUT -s 0::/0 ')"
: > "$TEST_ROOT/rules"
iptables() { return 1; }
{ echo "# mine"; for i in $(seq 1 3000); do echo "10.$((i / 250)).$((i % 250)).7"; done; echo 11.1.1.1; echo " 11.1.1.1/32 "; echo 12.0.0.0/8; } > "$BANLIST_FILE"
grep() { echo x >> "$TEST_ROOT/greps"; command grep "$@"; }
: > "$TEST_ROOT/greps"; quiet unban_ip 11.1.1.1; rc=$?
unset -f grep
check "unban takes the address off a long list, in every way it is written" "0 3002 0" "$rc $(wc -l < "$BANLIST_FILE" | tr -d ' ') $(grep -c '11\.1\.1\.1' "$BANLIST_FILE")"
check "without a process for each line" yes "$([ "$(wc -l < "$TEST_ROOT/greps")" -lt 20 ] && echo yes)"
echo 11.1.1.1 > "$BANLIST_FILE"; quiet unban_ip 11.1.1.1; rc=$?
check "also when it was the only one" "0 0" "$rc $(wc -c < "$BANLIST_FILE" | tr -d ' ')"
rm -f "$BANLIST_FILE"

# ── A user change while somebody stops the proxy (Vstate4) ───
RUNNING="$TEST_ROOT/running" INST="$TEST_ROOT/instance" SEEN="$TEST_ROOT/seen"
is_proxy_running() { [ -e "$RUNNING" ]; }
_instance_container_running() { [ -e "$INST" ]; }
generate_telemt_config() { :; }
speed_limit_apply() { :; }
_engine_restart_pending() { return 1; }
_launch_instance_container() { echo "launched $1" >> "$LOG"; }
restart_real=$(declare -f restart_proxy_container)
restart_proxy_container() { echo restarted >> "$LOG"; }
docker() { [ "$1" = kill ]; }
_engine_config_in_sync() { [ -e "$SEEN" ]; }
START="$INSTALL_DIR/.start.lock"
echo "8443|9091|true|x" > "$INSTANCES_FILE"
if command -v flock >/dev/null 2>&1; then
    # The engine is gone from inside already, but Docker lists it until the stop is over
    : > "$RUNNING"; : > "$INST"; : > "$LOG"
    ( _take_file_lock "$START" 5; : > "$TEST_ROOT/held"; sleep 1.5; rm -f "${RUNNING:?}" "${INST:?}" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.1; done
    out=$(reload_proxy_config 2>&1)
    check "a stop at the same moment stays a stop" "0 0" "$(logged restarted) $(logged launched)"
    check "and the message says so" "1 0" "$(printf '%s\n' "$out" | grep -c 'stopped meanwhile') $(printf '%s\n' "$out" | grep -c 'Config reloaded')"
    wait
fi
: > "$RUNNING"; : > "$INST"; : > "$LOG"; quiet reload_proxy_config
check "an engine that really lost its config is restarted" "1 1" "$(logged restarted) $(logged launched)"
: > "$SEEN"; : > "$LOG"; out=$(reload_proxy_config 2>&1)
check "an ordinary change restarts nothing" "0 0 1" "$(logged restarted) $(logged launched) $(printf '%s\n' "$out" | grep -c 'Config reloaded')"
eval "$restart_real"
rm -f "$INSTANCES_FILE"

# ── Several restarts at once (Vstate3) ───────────────────────
if command -v flock >/dev/null 2>&1; then
    rm -f "${TEST_ROOT:?}/held"; : > "$LOG"
    ( _take_file_lock "$START" 5; : > "$TEST_ROOT/held"; sleep 5; echo "first ends" >> "$LOG" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.1; done
    second() { echo "second starts" >> "$LOG"; }
    out=$(_uninterrupted second)
    check "a restart waits until the one before is over" "first ends second starts" "$(echo $(cat "$LOG"))"
    check "and says what it waits for" 1 "$(printf '%s\n' "$out" | grep -c 'Waiting for it')"
    wait
    # The init system runs "stop" for somebody who has the lock: that one must not wait
    rm -f "${TEST_ROOT:?}/held"; : > "$LOG"
    ( _take_file_lock "$START" 5; : > "$TEST_ROOT/held"; sleep 6; echo "first ends" >> "$LOG" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.1; done
    RC_SVCNAME=mtproxymax _uninterrupted second >/dev/null
    check "the stop of the init system goes on after 3 seconds" "second starts" "$(cat "$LOG")"
    wait
fi
# The first one stops the engine at this moment, and the second looks at the port
rm -f "${TEST_ROOT:?}/held"; : > "$LOG"
_port_blocked() { [ -e "$TEST_ROOT/held" ]; }
if command -v flock >/dev/null 2>&1; then
    ( _take_file_lock "$START" 5; : > "$TEST_ROOT/held"; sleep 1; rm -f "${TEST_ROOT:?}/held" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.1; done
    check "the port of an engine that stops for a restart is not taken" "0 " "$(out=$(_check_proxy_port 443 2>&1); echo "$? $out")"
    wait
fi
: > "$TEST_ROOT/held"
check "a port of another program is" 1 "$(_check_proxy_port 443 2>&1 | grep -c 'in use by another process')"
rm -f "${TEST_ROOT:?}/held"
# Another command saves port 8449 while an engine starts. It has read the config before or after
printf '%s\n' '[server]' 'port = 8449' '[[server.listeners]]' 'ip = "0.0.0.0"' > "$CONFIG_DIR/config.toml"
healthy_with() { # $1: the port that the engine has open
    eval "$state_real"
    docker() { echo "running 0 $$"; }; OPEN=$1; _pid_listens_on() { [ "$2" = "$OPEN" ]; }
    PROXY_PORT=443 _wait_proxy_healthy mtproxymax "" 0 443; echo $?
}
check "a new port in the config is not a failure of the engine that starts" "0 0 2" "$(healthy_with 443) $(healthy_with 8449) $(healthy_with 8450)"
check "nothing to wait for, no message" "" "$(_uninterrupted true)"

# ── A connection that drops during an import (Vstate2) ───────
_safety_backup() { :; }
_fetch_missing_geo_lists() { echo "lists for $PROXY_PORT" >> "$LOG"; }
_ensure_engine_image() { :; }
_drop_missing_bind_addresses() { :; }
_ipt_delete_by_comment() { :; }
apply_firewall_rules() { :; }
_host_tuning() { :; }
SELF=""
# The files are in place now, the engine still has the old ones: the worst moment
load_instances_real=$(declare -f load_instances)
load_instances() { [ -z "$SELF" ] || kill -"$SELF" "$BASHPID"; }
restart_proxy_container() { echo "restarted with $PROXY_PORT" >> "$LOG"; }
A="$TEST_ROOT/arch"; mkdir -p "$A" "$INSTALL_DIR/profiles/p" "$INSTALL_DIR/snapshots"
printf '%s\n' "PROXY_PORT='8444'" "PROXY_DOMAIN='cloudflare.com'" > "$A/settings.conf"
cp "$SECRETS_FILE" "$A/"; cp "$A"/* "$INSTALL_DIR/profiles/p/"
tar -czf "$TEST_ROOT/a.tgz" -C "$A" .; cp "$TEST_ROOT/a.tgz" "$INSTALL_DIR/snapshots/s.tar.gz"
: > "$RUNNING"
for how in "migrate_import $TEST_ROOT/a.tgz" "run_snapshot restore s" "profile_load p"; do
    for sig in HUP INT; do
        _save_basics; : > "$LOG"
        # shellcheck disable=SC2086
        { ( SELF=$sig; quiet $how ); } 2>/dev/null
        check "$sig in ${how%% *}: the engine gets the new settings" "lists for 8444 restarted with 8444" "$(echo $(cat "$LOG"))"
    done
done
eval "$load_instances_real"

# ── Portal and Web UI after a move (Vjourney2) ───────────────
printf '%s\n' "PORTAL_ENABLED='true'" "WEBUI_ENABLED='true'" >> "$A/settings.conf"
tar -czf "$TEST_ROOT/a.tgz" -C "$A" .
UP=false
portal_is_running() { [ "$UP" = true ]; }
webui_is_running() { [ "$UP" = true ]; }
_save_basics; out=$(migrate_import "$TEST_ROOT/a.tgz" 2>&1 </dev/null)
check "the import says how to start the portal and the Web UI" "1 1" "$(printf '%s\n' "$out" | grep -c 'mtproxymax portal serve$') $(printf '%s\n' "$out" | grep -c 'mtproxymax webui start$')"
UP=true; _save_basics; out=$(migrate_import "$TEST_ROOT/a.tgz" 2>&1 </dev/null)
check "not when they run" 0 "$(printf '%s\n' "$out" | grep -c 'is not running')"
_save_basics; load_settings

# ── Times from a clock that was ahead (Vjourney1) ────────────
now=$(date +%s)
check "recent, too old, in the future" "0 1 1" "$(_is_recent $((now - 5)) 60; echo $?) $(_is_recent $((now - 99)) 60; echo $?) $(_is_recent $((now + 9999)) 60; echo $?)"
: > "$TEST_ROOT/f"; new=$(_file_is_recent "$TEST_ROOT/f" 60; echo $?)
touch -t 209901010000 "$TEST_ROOT/f"
check "a file from the future is not fresh" "0 1" "$new $(_file_is_recent "$TEST_ROOT/f" 60; echo $?)"
backup_cloud_push() { echo pushed >> "$LOG"; }
: > "$LOG"; echo $((now + 12600)) > "$INSTALL_DIR/.last_cloud_backup_epoch"; _backup_cloud_daily
echo $((now - 100)) > "$INSTALL_DIR/.last_cloud_backup_epoch"; _backup_cloud_daily
check "a daily copy from the future does not stop the next one" 1 "$(logged pushed)"
secret_rotate() { echo "rotated $1" >> "$LOG"; }
SECRET_AUTO_ROTATE_DAYS=5; : > "$LOG"; rm -f "$_AUTO_ROTATE_LOG"
printf '%s\n' "ahead|$KEY|$((now + 90000000))|true|0|0|0|0||" "old|$KEY|$((now - 900000))|true|0|0|0|0||" > "$SECRETS_FILE"
load_secrets; quiet secret_check_auto_rotate
check "a key from the future is not rotated at once" "0 1" "$(logged 'rotated ahead') $(logged 'rotated old')"
_change_file "$_AUTO_ROTATE_LOG" _put_row ahead "ahead|$((now - 500000))"; quiet secret_check_auto_rotate
check "but after the usual time" 1 "$(logged 'rotated ahead')"
_note_who_is_off() { :; }; _turn_on_if_allowed() { :; }
_reset_users_traffic() { echo "reset $*" >> "$LOG"; }
month=$(date +%Y-%m); : > "$LOG"
printf '%s\n' "ahead|1" "old|1" > "$_QUOTA_RESET_FILE"; printf '%s\n' "ahead|2099-01" "old|2020-01" > "$_QUOTA_RESET_LOG"
quiet secret_check_quota_resets
check "a monthly reset from the future counts for this month" "reset old|$month $month" "$(cat "$LOG")|$(echo $(sort "$_QUOTA_RESET_LOG" | cut -d'|' -f2))"
_ES="$STATS/.engine_config_state"
echo "1 2 $((now + 12600))" > "$_ES"; _forget_future_change; a=$(cat "$_ES")
echo "1 2 $((now - 60))" > "$_ES"; _forget_future_change
check "a new engine needs no restart for a change from the future" "1 2 0|1 2 $((now - 60))" "$a|$(cat "$_ES")"

# The background service: the clock is corrected by 3.5 hours after its first round
quiet telegram_generate_service_script
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
printf '#!/bin/sh\necho "$1" >> "%s/ran"\n' "$TEST_ROOT" > "$INSTALL_DIR/mtproxymax"; chmod +x "$INSTALL_DIR/mtproxymax"
printf '%s\n' "TELEGRAM_ENABLED='true'" "TELEGRAM_ALERTS_ENABLED='true'" "TELEGRAM_BOT_TOKEN='1:x'" "TELEGRAM_CHAT_ID='1'" "TELEGRAM_HISTORY_INTERVAL_MIN='0'" > "$SETTINGS_FILE"
service() { # $1: how far the clock is moved
    : > "$TEST_ROOT/ran"
    {
        sed '/^exec 7>/,$d' "$BOT"
        echo "JUMP=$1; N=0"
        echo 'date() { if [ "$*" = +%s ]; then echo $(( $(command date +%s) + $(cat "$TEST_ROOT/ahead") )); else command date "$@"; fi; }; echo 0 > "$TEST_ROOT/ahead"'
        echo 'update_traffic() { echo traffic >> "$TEST_ROOT/ran"; }; history_sample() { echo sample >> "$TEST_ROOT/ran"; }; tg_send() { :; }'
        echo 'is_running() { [ -e "$TEST_ROOT/looked" ]; }; _tg_periodic_report() { echo report >> "$TEST_ROOT/ran"; }; sleep() { command sleep 0.2; }'
        echo 'process_commands() { N=$((N + 1)); [ "$N" != 2 ] || echo "$JUMP" > "$TEST_ROOT/ahead"; [ "$N" != 2 ] || echo jump >> "$TEST_ROOT/ran"; [ "$N" -lt 28 ] || exit 0; }'
        sed -n '/^exec 7>/,$p' "$BOT" | sed 's/_last_enforcement)) -ge 300 \]/_last_enforcement)) -ge 2 ]/; s/_last_traffic_update)) -ge 60 \]/_last_traffic_update)) -ge 1 ]/; s/_last_health)) -ge 300 \]/_last_health)) -ge 2 ]/'
    } > "$TEST_ROOT/loop.sh"
    : > "$TEST_ROOT/looked"
    INSTALL_DIR="$INSTALL_DIR" timeout 40 bash "$TEST_ROOT/loop.sh" </dev/null >/dev/null 2>&1
    sed '1,/^jump$/d' "$TEST_ROOT/ran" > "$TEST_ROOT/after"
}
after() { local n; n=$(grep -cx "$1" "$TEST_ROOT/after"); [ "$n" -ge "$2" ] && [ "$n" -le "$3" ] && echo ok || echo "$n times"; }
service -12600
check "clock set back: the traffic is counted as before" ok "$(after traffic 3 8)"
check "clock set back: the regular check goes on" ok "$(after sweep 1 4)"
check "clock set back: the history goes on" ok "$(after sample 3 8)"
check "clock set back: no second report" ok "$(after report 0 0)"
service 90000
check "clock set forward: nothing runs more often" "ok ok ok" "$(after traffic 3 8) $(after sweep 1 4) $(after report 0 0)"
sed -i 's/is_running() { \[ -e "$TEST_ROOT\/looked" \]; }/is_running() { return 1; }/' "$TEST_ROOT/loop.sh"; : > "$TEST_ROOT/ran"
sed -i 's/^JUMP=.*/JUMP=-12600; N=0/' "$TEST_ROOT/loop.sh"
timeout 40 bash "$TEST_ROOT/loop.sh" </dev/null >/dev/null 2>&1
sed '1,/^jump$/d' "$TEST_ROOT/ran" > "$TEST_ROOT/after"
check "clock set back: a dead proxy is started" ok "$(after start 1 4)"

# ── The periodic report (Vjourney5) ──────────────────────────
day() { _utc_now_plus "$1" '+%Y-%m-%dT%H:%M:%SZ'; }
{
    echo "gone|$KEY|1|true|0|0|0|$(day -7200)||"; echo "soon|$KEY|1|true|0|0|0|$(day 7200)||"
    echo "three|$KEY|1|true|0|0|0|$(day 280000)||"; echo "later|$KEY|1|true|0|0|0|$(day 900000)||"
    echo "off|$KEY|1|false|0|0|0|$(day 7200)||"
} > "$SECRETS_FILE"
{
    sed '/^exec 7>/,$d' "$BOT"
    echo 'tg_send_kb() { printf "%b\n" "$1"; }; get_uptime() { echo 1; }; get_active_connections() { echo 0; }; _tg_button_bar() { :; }; history_summary() { echo "1|1|0|0|n/a|0|0|1|1"; }'
    echo 'TELEGRAM_REPORT_DETAIL=full; _tg_periodic_report "$(date +%s)"'
} > "$TEST_ROOT/report.sh"
check "the report counts only who still expires" "2 expiring within 3 days" "$(bash "$TEST_ROOT/report.sh" 2>/dev/null | grep -o '[0-9]* expiring.*')"

echo ""
echo "$TESTS_RUN tests, $TESTS_FAILED failures"
[ "$TESTS_FAILED" -eq 0 ]
