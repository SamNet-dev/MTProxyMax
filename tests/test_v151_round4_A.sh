#!/bin/bash
# Fourth fix round, interrupted commands: an "instance add", a rename, a voucher and a
# restart that are cut off half way, archives from somebody else, long ban lists, and a
# start, restart or uninstall that meets another command or a full disk.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$TEST_ROOT/sysctl.d" "$TEST_ROOT/host"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
trap 'command rm -rf "${TEST_ROOT:?}"' EXIT
set +e
_HOST_STATE_DIR="$TEST_ROOT/host" _TUNING_DIR="$TEST_ROOT/sysctl.d"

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

LOG="$TEST_ROOT/commands.log" BOXES="$TEST_ROOT/boxes" STATS="$INSTALL_DIR/relay_stats"
KEY=0123456789abcdef0123456789abcdef
quiet() { "$@" </dev/null >/dev/null 2>&1; }
status() { quiet "$@"; echo $?; }
logged() { grep -c -- "$1" "$LOG"; }
check_root() { :; }
curl() { return 1; }
get_public_ip() { echo 192.0.2.7; }
get_docker_image() { echo image; }
# A Docker whose containers are the files in $BOXES
docker() {
    echo "docker $*" >> "$LOG"
    local _name=""
    case "$1" in
        ps) ls "$BOXES" ;;
        rm) for _name in "$@"; do :; done; rm -f "${BOXES:?}/${_name:?}" ;;
        run)
            shift
            while [ "$#" -gt 0 ]; do [ "$1" != --name ] || _name="$2"; shift; done
            : > "$BOXES/$_name"
            ;;
        inspect)
            for _name in "$@"; do :; done
            [ -e "$BOXES/$_name" ] || return 1
            [[ "$*" != *Mounts* ]] || echo "$CONFIG_DIR"
            ;;
        *) return 1 ;;
    esac
}
iptables() { echo "iptables $*" >> "$LOG"; return 1; }
ip6tables() { echo "ip6tables $*" >> "$LOG"; return 1; }
iptables-save() { cat "$TEST_ROOT/rules4"; }
ip6tables-save() { cat "$TEST_ROOT/rules6"; }
iptables-restore() { cat > "$TEST_ROOT/loaded4"; [ ! -e "$TEST_ROOT/refuse" ]; }
ip6tables-restore() { cat > "$TEST_ROOT/loaded6"; [ ! -e "$TEST_ROOT/refuse" ]; }
nft() { return 1; }
tc() { return 1; }

reset_state() {
    rm -rf "${INSTALL_DIR:?}" "${BOXES:?}"
    mkdir -p "$CONFIG_DIR" "$STATS" "$BOXES"
    : > "$LOG"; : > "$TEST_ROOT/rules4"; : > "$TEST_ROOT/rules6"
    rm -f "${TEST_ROOT:?}/loaded4" "${TEST_ROOT:?}/loaded6" "${TEST_ROOT:?}/refuse"
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" > "$SETTINGS_FILE"
    printf '%s\n' "alice|$KEY|1|true|15|5|1000|2099-01-01T00:00:00Z||" "bob|${KEY//0/f}|1|true|0|0|0|0||" > "$SECRETS_FILE"
    load_settings; load_secrets; load_upstreams; load_instances
}

echo "Interrupted commands, fourth round"

# ── The list of a cut file swap (Tdata2) ─────────────────────
reset_state
echo new > "$STATS/.mtproxymax.aaaaaa"; echo evil > "$STATS/.mtproxymax.bbbbbb"; echo keep > "$STATS/other"
printf '%s\n' '.mtproxymax.aaaaaa|user_traffic' '.mtproxymax.bbbbbb|../../outside' 'other|user_traffic_snapshot' \
    '../settings.conf|x' > "$STATS/.replace_files"
_finish_replacing "$STATS"
check "a cut swap is finished" new "$(cat "$STATS/user_traffic")"
check "but never outside of its folder" no "$([ -e "$TEST_ROOT/outside" ] && echo yes || echo no)"
check "and only with its own temporary files" "keep yes" "$(cat "$STATS/other") $([ -f "$SETTINGS_FILE" ] && echo yes)"

# ── Archives (Tdata2) ────────────────────────────────────────
A="$TEST_ROOT/arch"
archive() {
    rm -rf "${A:?}"; mkdir -p "$A/relay_stats/history" "$A/profiles/p" "$A/ssl" "$A/fleet_data"
    cp "$SETTINGS_FILE" "$SECRETS_FILE" "$A/"
    echo 203.0.113.5 > "$A/banlist.conf"; echo log > "$A/connection.log"; echo v1 > "$A/MIGRATE_VERSION"
    echo 'alice|1|2' > "$A/relay_stats/user_traffic"; echo h > "$A/relay_stats/history/traffic"
    echo p > "$A/profiles/p/settings.conf"; echo c > "$A/ssl/a.crt"; echo '{}' > "$A/fleet_data/node.json"
}
pack() { tar -czf "$TEST_ROOT/a.tgz" -C "$A" .; }
_activate_restored_state() { :; }
for how in restore migrate; do
    reset_state; archive
    echo EVIL > "$A/mtproxymax"; echo EVIL > "$A/mtproxymax-telegram.sh"; echo x > "$A/.hidden"; mkdir "$A/backups"; echo x > "$A/backups/b"
    echo evil > "$A/relay_stats/.mtproxymax.abcdef"
    echo '.mtproxymax.abcdef|../../outside' > "$A/relay_stats/.replace_files"
    pack; echo good > "$INSTALL_DIR/mtproxymax"
    if [ "$how" = restore ]; then out=$(restore_backup "$TEST_ROOT/a.tgz" <<< y 2>&1); rc=$?
    else out=$(migrate_import "$TEST_ROOT/a.tgz" 2>&1 </dev/null); rc=$?; fi
    check "$how works" 0 "$rc"
    check "$how: the program stays" good "$(cat "$INSTALL_DIR/mtproxymax")"
    check "$how: nothing unknown arrives" "" "$(cd "$INSTALL_DIR" && ls -d mtproxymax-telegram.sh .hidden backups/b relay_stats/.replace_files relay_stats/.mtproxymax.* 2>/dev/null)"
    check "$how: it says what was left out" 1 "$(printf '%s\n' "$out" | grep -c 'not taken over.*mtproxymax-telegram.sh')"
    _finish_replacing "$STATS"
    check "$how: nothing is written outside" no "$([ -e "$TEST_ROOT/outside" ] && echo yes || echo no)"
    check "$how: all data of a save arrives" "203.0.113.5 log 1 h p c {}" "$(cd "$INSTALL_DIR" && echo "$(cat banlist.conf connection.log) $(grep -c 'alice|1|2' relay_stats/user_traffic) $(cat relay_stats/history/traffic profiles/p/settings.conf ssl/a.crt fleet_data/node.json)" | tr '\n' ' ' | sed 's/ $//')"
    for link in symbolic hard; do
        reset_state; archive
        if [ "$link" = hard ]; then ln "$A/settings.conf" "$A/relay_stats/l"; else ln -s /etc/passwd "$A/relay_stats/l"; fi
        pack
        if [ "$how" = restore ]; then restore_backup "$TEST_ROOT/a.tgz" <<< y >/dev/null 2>&1; rc=$?
        else quiet migrate_import "$TEST_ROOT/a.tgz"; rc=$?; fi
        check "$how: an archive with a $link link is refused" "1 no" "$rc $([ -e "$INSTALL_DIR/banlist.conf" ] && echo yes || echo no)"
    done
done
reset_state; archive; pack
check "an ordinary save gives no warning" 0 "$(restore_backup "$TEST_ROOT/a.tgz" <<< y 2>&1 | grep -c 'not taken over')"

# ── Vouchers (Tdata3) ────────────────────────────────────────
CODE=MTP-AAAAAAAA-BBBBBBBB
voucher() { echo "$CODE|500|30|15|5|standard|ACTIVE|2026-01-01 00:00:00 UTC|-|-" > "$VOUCHERS_FILE"; }
row() { _get_row "$SECRETS_FILE" "$1" | cut -d'|' -f7,8; }
state() { _get_row "$VOUCHERS_FILE" "$CODE" | cut -d'|' -f7,9; }
reload_proxy_config() { [ ! -e "$TEST_ROOT/no_reload" ]; }
_load_limit_state() { _batch_live_ok=true; }
_limit_hit() { _HIT="" _USED="${USED:-0}"; }
_reset_users_traffic() { [ ! -e "$TEST_ROOT/no_reset" ]; }
_note_who_is_off() { _OFF_BY_HAND=(); }
_turn_on_if_allowed() { :; }
real_limits=$(declare -f secret_set_limits)
eval "real_${real_limits}"
for when in before after; do
    for reset in works fails; do
        reset_state; voucher; USED=100
        rm -f "${TEST_ROOT:?}/no_reset"; [ "$reset" = works ] || : > "$TEST_ROOT/no_reset"
        { (
            if [ "$when" = before ]; then secret_set_limits() { kill -9 "$BASHPID"; }
            else secret_set_limits() { real_secret_set_limits "$@"; kill -9 "$BASHPID"; }; fi
            quiet voucher_redeem "$CODE" alice
        ); } 2>/dev/null
        had=$(row alice)
        quiet _finish_voucher_use_if_cut
        if [ "$when" = before ]; then
            check "killed before the credit (reset $reset): the code stays valid" "ACTIVE|-" "$(state)"
        else
            check "killed after the credit (reset $reset): the regular check marks the code as used" "REDEEMED|alice" "$(state)"
            quiet voucher_redeem "$CODE" alice
            check "and it is not credited again" "$had" "$(row alice)"
        fi
        check "the note is gone" 0 "$(grep -c pending "$VOUCHERS_FILE")"
    done
done
rm -f "${TEST_ROOT:?}/no_reset"
reset_state; voucher
{ ( secret_set_limits() { real_secret_set_limits "$@"; kill -9 "$BASHPID"; }; quiet voucher_redeem "$CODE" alice ); } 2>/dev/null
had=$(row alice); quiet voucher_redeem "$CODE" alice
check "the next redemption finds it as well" "$had REDEEMED|alice" "$(row alice) $(state)"
reset_state; voucher; USED=500 # 500 left + 500 of the voucher = 1000 as before, and no expiry
sed 's/2099-01-01T00:00:00Z/0/' "$SECRETS_FILE" > "$TEST_ROOT/users"; cp "$TEST_ROOT/users" "$SECRETS_FILE"; load_secrets
{ ( secret_set_limits() { kill -9 "$BASHPID"; }; quiet voucher_redeem "$CODE" alice ); } 2>/dev/null
quiet _finish_voucher_use_if_cut
check "a credit that leaves the same quota is not taken for done" "ACTIVE|-" "$(state)"
quiet voucher_redeem "$CODE" alice
check "and works afterwards" "REDEEMED|alice" "$(state)"
USED=0
reset_state; voucher
( secret_set_limits() { real_secret_set_limits "$@"; kill -HUP "$BASHPID"; }; quiet voucher_redeem "$CODE" alice )
check "a lost connection does not cut a redemption" "REDEEMED|alice" "$(state)"
reset_state; voucher; : > "$TEST_ROOT/no_reload"
check "credited, only the reload failed: the code is used" "0 REDEEMED|alice" "$(status voucher_redeem "$CODE" alice) $(state)"
rm -f "${TEST_ROOT:?}/no_reload"

# ── Rename and remove (Tdata4) ───────────────────────────────
real_save=$(declare -f save_secrets); eval "real_${real_save}"
save_secrets() { real_save_secrets "$@" || return 1; [ -z "$HUP" ] || kill -HUP "$BASHPID"; }
_fetch_metrics() { return 1; }
flush_traffic_to_disk() { :; }
_flush_before_change() { :; }
reset_state; echo 'alice|5|6' > "$STATS/user_traffic"; echo 'alice|vip' > "$_TAGS_FILE"; echo 'p|1000|alice,bob|' > "$INSTALL_DIR/pools.conf"
( HUP=1; quiet secret_rename alice anna )
check "a rename moves usage, tag and pool also when the connection is lost" "anna|5|6 anna|vip p|1000|anna,bob|" \
    "$(cat "$STATS/user_traffic") $(cat "$_TAGS_FILE") $(cat "$INSTALL_DIR/pools.conf")"
load_secrets
( HUP=1; quiet secret_rename_prefix an xx )
check "so does a rename of a prefix" "xxna|5|6 xxna|vip" "$(cat "$STATS/user_traffic") $(cat "$_TAGS_FILE")"
load_secrets
( HUP=1; quiet secret_remove xxna true )
check "and a removal takes the data along" "" "$(cat "$STATS/user_traffic" "$_TAGS_FILE")"
eval "$real_save"

# ── Extra instances (Tdata1, Tnet1) ──────────────────────────
_check_proxy_port() { [ ! -e "$BOXES/mtproxymax-$1" ]; }
_check_not_redirected() { :; }
_next_free_metrics_port() { echo 9092; }
_generate_instance_config() { : > "$CONFIG_DIR/config-$1.toml"; }
_explain_unhealthy() { :; }
speed_limit_apply() { :; }
proxy_state() { if [ -e "$BOXES/${1:-mtproxymax}" ]; then echo running; else echo stopped; fi; }
listed() { grep -c '^8443|' "$INSTANCES_FILE" 2>/dev/null; }
for sig in HUP INT; do
    reset_state
    ( trap - INT; _wait_proxy_healthy() { kill -"$sig" "$BASHPID"; }; quiet instance_add 8443 )
    check "$sig during instance add: the instance is in the list" 1 "$(listed)"
done
reset_state
{ ( _wait_proxy_healthy() { kill -9 "$BASHPID"; }; quiet instance_add 8443 ); } 2>/dev/null
check "killed: the container is there, but not in the list" "yes " "$([ -e "$BOXES/mtproxymax-8443" ] && echo yes) $(listed)"
_repair_instances
check "a new one can belong to a command that still runs" yes "$([ -e "$BOXES/mtproxymax-8443" ] && echo yes)"
_wait_proxy_healthy() { :; }
check "the same command works again" "0 1" "$(status instance_add 8443) $(listed)"
reset_state; : > "$BOXES/mtproxymax-8443"
check "instance remove takes a left container away" "0 no" "$(status instance_remove 8443) $([ -e "$BOXES/mtproxymax-8443" ] && echo yes || echo no)"
check "but still refuses a port without one" 1 "$(status instance_remove 8443)"
: > "$BOXES/mtproxymax-8443"; touch -t 202001010000 "$CONFIG_DIR/config-8443.toml"
_repair_instances >/dev/null
check "the regular check removes an older one" no "$([ -e "$BOXES/mtproxymax-8443" ] && echo yes || echo no)"

# ── A restart that is killed (M1) ────────────────────────────
MARK="$INSTALL_DIR/.start.lock"
start_real=$(declare -f start_proxy_container)
start_proxy_container() { echo "started $(_take_file_lock "$MARK" 0 && echo free)" >> "$LOG"; }
_stopped_on_purpose() { [ -e "$TEST_ROOT/on_purpose" ]; }
is_proxy_running() { [ -e "$BOXES/mtproxymax" ]; }
_prepare_proxy_start() { :; }
_run_prepared_container() { : > "$BOXES/mtproxymax"; }
_stop_proxy() { rm -f "${BOXES:?}/mtproxymax"; [ -z "$KILL" ] || kill -"$KILL" "$BASHPID"; }
for sig in KILL TERM; do
    reset_state; : > "$BOXES/mtproxymax"
    { ( trap - TERM; KILL=$sig; quiet restart_proxy_container ); } 2>/dev/null
    quiet _repair_instances
    check "$sig in a restart: the regular check starts the proxy" "started free" "$(grep started "$LOG")"
    quiet _repair_instances
    check "once" 1 "$(logged started)"
done
reset_state; { ( KILL=KILL; quiet restart_proxy_container ); } 2>/dev/null; : > "$TEST_ROOT/on_purpose"
quiet _repair_instances; rm -f "${TEST_ROOT:?}/on_purpose"
check "not after an admin stopped it" 0 "$(logged started)"
reset_state; quiet restart_proxy_container; rm -f "${BOXES:?}/mtproxymax"; quiet _repair_instances
check "a restart that ended leaves no note" 0 "$(logged started)"
if command -v flock >/dev/null 2>&1; then
    reset_state; echo restart > "$MARK"
    ( _take_file_lock "$MARK" 0; ( quiet _repair_instances ) )
    check "nothing while the restart is still going on" 0 "$(logged started)"
fi

# ── A full disk (Tnet5, Tnet6) ───────────────────────────────
df() { echo "Filesystem 1024-blocks Used Available Capacity Mounted on"; echo "/dev/x $DISK 99% /"; }
box=$(declare -f docker); eval "box_${box}"
docker() { if [ "$1" = info ]; then echo "$TEST_ROOT"; else box_docker "$@"; fi; }
stopped() { reset_state; : > "$BOXES/mtproxymax"; _stop_proxy() { echo stop >> "$LOG"; }; echo "$(status restart_proxy_container) $(logged stop)"; }
DISK="1000000 980000 20"
check "with too little space the old engine is not stopped" "3 0" "$(stopped)"
DISK="1000000 900000 100000"; check "with space it is" "0 1" "$(stopped)"
DISK="1000000 950000 0"; check "space that is reserved for root counts" "0 1" "$(stopped)"
unset -f df

KERNEL="$TEST_ROOT/kernel"
sysctl() { case "$1" in
    -n) sed -n "s/^$2=//p" "$KERNEL" | grep . ;;
    -w) sed "s|^${2%%=*}=.*|$2|" "$KERNEL" > "$KERNEL.new"; mv "$KERNEL.new" "$KERNEL" ;; esac; }
printf '%s\n' net.core.default_qdisc=fq net.ipv4.tcp_congestion_control=bbr > "$KERNEL"
printf '%s\n' net.core.default_qdisc=pfifo_fast net.ipv4.tcp_congestion_control=reno > "$_HOST_STATE_DIR/sysctl-original.conf"
printf '%s\n' 'net.core.default_qdisc = fq' 'net.ipv4.tcp_congestion_control = bbr' > "$_TUNING_DIR/99-mtproxymax-tcpboost.conf"
( _replace_file_checked() { return 1; }; quiet _tuning_sync none; echo $? > "$TEST_ROOT/rc" )
check "an uninstall on a full disk gives the kernel values back" "0 pfifo_fast reno" "$(cat "$TEST_ROOT/rc") $(sed 's/.*=//' "$KERNEL" | tr '\n' ' ' | sed 's/ $//')"

# ── Another command at the same time (Tnet2, Tnet4) ──────────
if command -v flock >/dev/null 2>&1; then
    reset_state
    rm -f "${TEST_ROOT:?}/held"
    ( _take_file_lock "$MARK" 5; : > "$TEST_ROOT/held"; sleep 2; : > "$BOXES/mtproxymax" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.2; done
    generate_telemt_config() { echo generated >> "$LOG"; }
    echo x > "$CONFIG_DIR/config.toml"
    _config_cold_signature() { echo "$RANDOM$RANDOM"; }
    restart_real=$(declare -f restart_proxy_container)
    restart_proxy_container() { echo restarted >> "$LOG"; }
    engine_settings_begin; PROXY_PORT=5340
    out=$(apply_engine_settings "Port changed" 2>&1)
    check "a port change waits for a restart that goes on, and is applied" "1 0" "$(logged restarted) $(printf '%s' "$out" | grep -c 'not running')"
    wait
    eval "$restart_real"
fi

rules() { echo "rule on $1" >> "$LOG"; }
reset_state; quiet apply_firewall_rules rules
check "rules are applied while it is installed" 1 "$(logged 'rule on')"
rm -rf "${INSTALL_DIR:?}"; quiet apply_firewall_rules rules
check "but not by a command that an uninstall overtook" 1 "$(logged 'rule on')"
check "which adds no instance either" "1 no" "$(status instance_add 8443) $([ -e "$BOXES/mtproxymax-8443" ] && echo yes || echo no)"
eval "$start_real"
check "and does not start the proxy" 1 "$(status start_proxy_container)"

if command -v flock >/dev/null 2>&1; then
    reset_state
    clear_screen() { :; }; telegram_remove_service() { :; }; remove_replication_service() { :; }; main_service_remove() { :; }
    portal_stop() { :; }; webui_stop() { :; }
    _remove_host_state() { echo "host state" >> "$LOG"; }
    BIN_FILE="$TEST_ROOT/bin" _UPDATE_BADGE="$TEST_ROOT/badge"
    rm -f "${TEST_ROOT:?}/held"
    # The function names files of this host as well, and none of them may be touched
    rm() { local _a; for _a in "$@"; do case "$_a" in "${TEST_ROOT:?}"/*) command rm -rf "${_a:?}" ;; esac; done; }
    xargs() { cat >/dev/null; }
    ( _take_file_lock "${INSTANCES_FILE}.lock" 5; : > "$TEST_ROOT/held"; sleep 3; echo "add ended" >> "$LOG" ) &
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$TEST_ROOT/held" ] || sleep 0.2; done
    ( uninstall <<< $'yes\nn' ) >/dev/null 2>&1
    check "an uninstall waits for an instance add" "add ended host state" "$(grep -E '^(add|host)' "$LOG" | tr '\n' ' ' | sed 's/ $//')"
    check "and removes everything" no "$([ -e "$INSTALL_DIR" ] && echo yes || echo no)"
    wait
    unset -f rm xargs
fi

# ── A change that a power cut stopped (Tdata5) ───────────────
reset_state
_primary_ports() { cat "$TEST_ROOT/cfg_port"; }
_engine_restart_pending() { [ -e "$TEST_ROOT/pending" ]; }
restart_proxy_container() { echo restarted >> "$LOG"; }
generate_telemt_config() { echo "$PROXY_PORT" > "$TEST_ROOT/cfg_port"; }
apply_host_state() { :; }
proxy_state() { echo "$ST"; }
ST=starting PROXY_PORT=8461; echo 443 > "$TEST_ROOT/cfg_port"; quiet start_proxy_container
check "the engine has the old port: start restarts it" 1 "$(logged restarted)"
: > "$LOG"; quiet start_proxy_container
check "an engine that is only warming up is left alone" 0 "$(logged restarted)"
: > "$TEST_ROOT/pending"; quiet start_proxy_container
check "the config is new, but the engine never read it" 1 "$(logged restarted)"
: > "$LOG"; ST=running; out=$(start_proxy_container 2>&1)
check "another waiting setting is only mentioned" "0 1" "$(logged restarted) $(printf '%s' "$out" | grep -c 'wait for a restart')"

# ── A long list of bans (Tnet3) ──────────────────────────────
reset_state
seq 1 300 | awk '{ print "11.0." int($1 / 200) "." $1 % 200 }' > "$BANLIST_FILE"
printf '%s\n' 010.1.2.3/8 2001:db8::1 garbage 11.0.0.1 >> "$BANLIST_FILE"
ban_rule() { echo "-A INPUT -s $1 -m comment --comment mtproxymax-ban -j DROP"; }
{ ban_rule 11.0.0.1/32; ban_rule 198.51.100.1/32; echo "-A INPUT -s 9.9.9.9/32 -j DROP"; } > "$TEST_ROOT/rules4"
ban_rule 2001:db8::1/128 > "$TEST_ROOT/rules6"
bans_reapply
check "all missing bans are loaded in one step" "300 0" "$(grep -c '^-I INPUT -s ' "$TEST_ROOT/loaded4") $(logged tables)"
check "a rule that is there is not added again" 0 "$(grep -c -- '-s 11.0.0.1 ' "$TEST_ROOT/loaded4")"
check "a network in its one spelling" 1 "$(grep -c -- '^-I INPUT -s 10.0.0.0/8 ' "$TEST_ROOT/loaded4")"
check "only our rule that is not in the list goes" "-D INPUT -s 198.51.100.1/32" "$(grep '^-D' "$TEST_ROOT/loaded4" | cut -d' ' -f1-4)"
check "nothing to do, nothing loaded" no "$([ -e "$TEST_ROOT/loaded6" ] && echo yes || echo no)"
printf '%s\n' 192.0.2.1 192.0.2.2 > "$BANLIST_FILE"; : > "$TEST_ROOT/rules4"; : > "$TEST_ROOT/refuse"; : > "$LOG"
bans_reapply
check "refused as a whole: one by one" 2 "$(logged 'iptables -I INPUT -s 192.0.2.[12] ')"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
