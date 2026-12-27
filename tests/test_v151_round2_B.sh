#!/bin/bash
# Users, quotas, pools and traffic: full disks, changes by two commands at the same time,
# extra instances, and names that awk takes for the same number.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/main"
export CONFIG_DIR="$INSTALL_DIR/mtproxy"
mkdir -p "$CONFIG_DIR"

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

STATS="$INSTALL_DIR/relay_stats"
MET="$TEST_ROOT/metrics"      # one file per metrics port
RUN="$TEST_ROOT/containers"   # name -> start time, for the running extra instances
mkdir -p "$MET" "$RUN"
check_root() { :; }
docker() {
    local a n
    case "$*" in
        inspect*'{{.Name}}|'*)
            for a in "$@"; do
                n="${a#mtproxymax-}"
                [ "$n" != "$a" ] && [ -f "$RUN/$n" ] && echo "/$a|true|$(cat "$RUN/$n")"
            done
            [ ! -f "$TEST_ROOT/restart_now" ] || { rm -f "$TEST_ROOT/restart_now"; echo later > "$RUN/8443"; }
            return 0 ;;
        inspect*StartedAt*) echo t0 ;;
        "ps "*) for a in "$RUN"/*; do [ ! -f "$a" ] || echo "mtproxymax-${a##*/}"; done ;;
        "run "*) echo "$*" >> "$TEST_ROOT/runs" ;;
        *) return 1 ;;
    esac
}
curl() {
    local a
    for a in "$@"; do
        [[ "$a" =~ :([0-9]+)/metrics$ ]] || continue
        cat "$MET/${BASH_REMATCH[1]}" 2>/dev/null
        return
    done
    return 1
}
is_proxy_running() { return 0; }
proxy_state() { echo running; }
restart_proxy_container() { return 0; }
reload_proxy_config() { return 0; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
backup_autoclean() { :; }
telegram_send_message() { :; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
# What a full disk does: files can be made, but nothing can be written into them
full_disk() { ( trap '' XFSZ; ulimit -f 0; "$@" ) </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }
field() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f"$2"; }
reason() { sed -n "s/^$1|//p" "$INSTALL_DIR/secrets_disabled.conf" 2>/dev/null; }
used() { awk -F'|' -v u="$1" '($1 "") == (u "") { print $2 + $3 }' "$STATS/user_traffic"; }
# Usage: engine <metrics port> <label> <from client> <to client> ...
engine() {
    local f="$MET/$1"; shift
    echo "telemt_uptime_seconds 5" > "$f"
    while [ "$#" -ge 3 ]; do
        printf 'telemt_user_octets_from_client_total{user="%s"} %s\ntelemt_user_octets_to_client_total{user="%s"} %s\ntelemt_user_connections_current{user="%s"} 1\n' "$1" "$2" "$1" "$3" "$1" >> "$f"
        shift 3
    done
}
OLD=0
# Usage: users <label|enabled|quota> ...  A fresh installation with these users
users() {
    local l e q n=0
    OLD=$((OLD + 1))
    mv "$INSTALL_DIR" "$TEST_ROOT/old$OLD"
    mkdir -p "$STATS" "$CONFIG_DIR" "$BACKUP_DIR"
    rm -f "${RUN:?}"/* "${MET:?}"/*
    printf "PROXY_PORT='443'\nPROXY_DOMAIN='cover.example'\n" > "$SETTINGS_FILE"
    echo "# header" > "$SECRETS_FILE"
    for l in "$@"; do
        IFS='|' read -r l e q <<< "$l"
        n=$((n + 1))
        echo "${l}|$(key $n)|1700000000|${e:-true}|0|0|${q:-0}|0||" >> "$SECRETS_FILE"
    done
    engine 9090
    load_settings
    load_secrets
}
# Another command, with its own copy of everything
outside() { ( load_secrets; "$@" ) </dev/null >/dev/null 2>&1; }

quiet telegram_generate_service_script
DAEMON="$INSTALL_DIR/mtproxymax-telegram.sh"
bash -n "$DAEMON"
check "the generated service is valid bash" 0 "$?"
awk '/^(validate_happy_hours_win|check_in_happy_hours|_in_free_window|_write_file_checked|_replace_files_checked|_instance_metrics|_read_instance_traffic|_instance_snapshot_text) \(\)/,/^}/
    /^(apply_pending_traffic_resets|load_traffic|update_traffic|save_traffic|_save_traffic_locked|_lock_fd|_flock_supports_wait)\(\) \{/,/^}/
    /^_XS_TEXT=/ { print }' "$DAEMON" > "$TEST_ROOT/daemon.sh"
# Run $1 with the functions of the background service
in_daemon() {
    (
        unset -f _in_free_window check_in_happy_hours validate_happy_hours_win _write_file_checked \
            _replace_files_checked _instance_metrics _read_instance_traffic _instance_snapshot_text _lock_fd
        source "$TEST_ROOT/daemon.sh"
        TRAFFIC_FILE="$STATS/cumulative_traffic" USER_TRAFFIC_FILE="$STATS/user_traffic"
        declare -A _prev_user_in=() _prev_user_out=() _cum_user_in=() _cum_user_out=() _bucket_user_in=() _bucket_user_out=() _seen_user_in=() _seen_user_out=()
        declare -A _XS_START=() _XS_IN=() _XS_OUT=() _XD_IN=() _XD_OUT=() _XC=()
        _tg_refresh_web_users() { :; }
        _web_users_cache=""
        load_traffic
        eval "$1"
    ) 2>/dev/null
}

echo "Round 2: users, quotas, pools and traffic"

# ── A full disk keeps the traffic counters ───────────────────
users 'a|true|1000' 'b'
engine 9090 a 600 600 b 10 10
quiet cli_main sweep; set +e
check "a is stopped by its quota" "false quota" "$(field a 4) $(reason a)"
counters() { ( cd "$STATS" && cat user_traffic user_traffic_snapshot cumulative_traffic global_traffic_snapshot ); }
BEFORE=$(counters)
engine 9090 a 600 600 b 20 20
full_disk flush_traffic_to_disk
check "the flush reports the full disk" 1 "$?"
check "and keeps every counter" "$BEFORE" "$(counters)"
full_disk in_daemon update_traffic
check "so does the background service" "$BEFORE" "$(counters)"
quiet cli_main sweep; set +e
check "a is still off when there is space again" "false 1200" "$(field a 4) $(used a)"
check "nothing was lost for b" 40 "$(used b)"
full_disk _reset_users_traffic b
check "a reset that cannot be written fails" "1 40" "$? $(used b)"
full_disk secret_reset_traffic all no_reload
check "a reset of all users as well" "1 40" "$? $(used b)"
full_disk run_traffic_reset_global --force
check "and a global reset" "1 1240" "$? $(awk -F'|' '{ print $1 + $2 }' "$STATS/cumulative_traffic")"
check "no temporary files stay" "" "$(find "$STATS" "$INSTALL_DIR" -maxdepth 1 -name '.mtproxymax.*')"

# Memory of the service: a failed write is made up for later
R=$(in_daemon '_save_ok=$(declare -f _replace_files_checked); _replace_files_checked() { return 1; }
    engine 9090 b 120 20; update_traffic
    engine 9090 b 5 0; eval "$_save_ok"; update_traffic
    echo "${_cum_user_in[b]} ${_cum_user_out[b]}"')
check "the service keeps what it could not write, also over an engine restart" "125 20" "$R"

# ── Rename and archive while somebody else changes the user ──
users 'r1' 'r2' 'r3' 'r4' 'z'
outside secret_rotate r1; K=$(field r1 2)
quiet secret_rename r1 n1
check "a rename keeps the key that was rotated meanwhile" "$K" "$(field n1 2)"
load_secrets
outside secret_remove r2 true
quiet secret_rename r2 n2; RC=$?
check "a rename does not bring back a removed user" "1 0" "$RC $(grep -Ec '^(r2|n2)\|' "$SECRETS_FILE")"
load_secrets
outside secret_toggle r3 disable
quiet secret_rename r3 n3
check "a rename does not turn a disabled user on" "false admin" "$(field n3 4) $(reason n3)"
load_secrets
outside secret_add n4
quiet secret_rename r4 n4; RC=$?
check "a rename to a name that somebody just took changes nothing" "1 1 1" "$RC $(grep -c '^r4|' "$SECRETS_FILE") $(grep -c '^n4|' "$SECRETS_FILE")"
check "the key of the other user stays" 1 "$([ "$(field n4 2)" != "$(key 4)" ] && echo 1)"

users 'x1' 'x2' 'x3' 'xx1' 'z'
outside secret_toggle x1 disable
outside secret_remove x2 true
quiet secret_rename_prefix x y
check "rename-prefix keeps the changes of others" "0|false" "$(grep -Ec '^[xy]2\|' "$SECRETS_FILE")|$(field y1 4)"

users 'a1' 'a2' 'a3' 'z'
ARCH="$INSTALL_DIR/secrets_archive.conf"
outside secret_rotate a1; K=$(field a1 2)
quiet secret_archive a1
check "the archive gets the key from the disk" "a1|$K 1" "$(cut -d'|' -f1,2 "$ARCH") $(grep -c . "$ARCH")"
load_secrets
outside secret_remove a2 true
quiet secret_archive a2
check "a removed user is not archived" "1 0" "$? $(grep -c '^a2|' "$ARCH")"
load_secrets
full_disk secret_archive a3
check "with a full disk the user is not lost" "1 1" "$? $(grep -c '^a3|' "$SECRETS_FILE")"

# ── A name that exists meanwhile keeps its data ──────────────
users 'z'
( load_secrets
  quiet secret_add dup; quiet secret_tag dup vip; quiet run_pool create pp 1G; quiet run_pool add pp dup
  echo 'dup|5|6' > "$STATS/user_traffic" )
quiet secret_add dup
check "adding it again fails and keeps usage, tags and pool" "1 11 vip dup" "$? $(used dup) $(secret_get_tags dup) $(cut -d'|' -f3 "$INSTALL_DIR/pools.conf")"
users 'z'
( load_secrets; quiet secret_add dup; quiet secret_tag dup vip )
echo 'b1|old' >> "$INSTALL_DIR/secrets_tags.conf"
quiet secret_add_batch b1 dup b2
check "add-batch does the same, and clears old data of a new user" "vip||" "$(secret_get_tags dup)|$(secret_get_tags b1)|"

# ── Parallel changes of the small files ──────────────────────
users 'p1' 'p2' 'p3' 'p4' 'p5' 'p6' 'z'
quiet run_pool create pool1 1G
for i in 1 2 3 4 5 6; do
    outside run_pool add pool1 "p$i" &
    outside secret_tag "p$i" "t$i" &
    outside template_save "tt$i" 1 1 1G 30 &
    outside secret_set_quota_reset_day "p$i" "$i" &
    outside voucher_create 1 1G 30 &
done
wait
check "six parallel pool adds are all kept" "p1 p2 p3 p4 p5 p6 " "$(cut -d'|' -f3 "$INSTALL_DIR/pools.conf" | tr ',' '\n' | LC_ALL=C sort | tr '\n' ' ')"
check "so are tags, templates, reset days and vouchers" "6 6 6 6" "$(grep -c . "$INSTALL_DIR/secrets_tags.conf") $(grep -c . "$INSTALL_DIR/templates.conf") $(grep -c . "$INSTALL_DIR/secrets_quota_reset.conf") $(grep -c ACTIVE "$INSTALL_DIR/vouchers.conf")"

# ── A full disk and an awk that does not report it (busybox) ─
quiet voucher_create 20 1G 30
V=$(cat "$VOUCHERS_FILE"); CODE=$(tail -n 1 "$VOUCHERS_FILE" | cut -d'|' -f1); T=$(cat "$INSTALL_DIR/templates.conf")
awk() { command awk "$@"; local rc=$?; [ "$rc" -ne 2 ] || rc=0; return "$rc"; }
full_disk voucher_revoke "$CODE"
check "revoke with a full disk fails and keeps all vouchers" "1 yes" "$? $([ "$V" = "$(cat "$VOUCHERS_FILE")" ] && echo yes)"
full_disk voucher_create 3 1G 30
check "voucher create does not sell codes it could not store" "1 yes" "$? $([ "$V" = "$(cat "$VOUCHERS_FILE")" ] && echo yes)"
full_disk template_delete tt1
check "template delete keeps the others" "1 yes" "$? $([ "$T" = "$(cat "$INSTALL_DIR/templates.conf")" ] && echo yes)"
unset -f awk
quiet voucher_revoke "$CODE"
check "revoke works with space" "0 1 26" "$? $(grep -c REVOKED "$VOUCHERS_FILE") $(grep -c . "$VOUCHERS_FILE")"

# ── Equal as numbers, but not the same name ──────────────────
users '7' '007' 'z'
quiet secret_tag 007 zero; quiet secret_tag 7 seven
quiet secret_set_quota_reset_day 007 3; quiet secret_set_quota_reset_day 7 20
check "tags and reset days of 7 and 007" "seven zero 20 3" "$(secret_get_tags 7) $(secret_get_tags 007) $(secret_get_quota_reset_day 7) $(secret_get_quota_reset_day 007)"
quiet run_pool create 1 1G; quiet run_pool create 01 2G; quiet run_pool add 1 7
check "pools 1 and 01" "1|7 01| " "$(cut -d'|' -f1,3 "$INSTALL_DIR/pools.conf" | tr '\n' ' ')"
quiet template_save 1 1 1 1G 30; quiet template_save 01 2 2 2G 60; quiet template_delete 1
check "templates 1 and 01" "01|2" "$(cut -d'|' -f1,2 "$INSTALL_DIR/templates.conf")"
quiet secret_archive 007; quiet secret_archive 7; quiet secret_unarchive 007
check "archive of 7 and 007" "$(key 2) 7" "$(field 007 2) $(cut -d'|' -f1 "$INSTALL_DIR/secrets_archive.conf")"

# ── A user named --help from an older version ────────────────
users 'a' 'z'
echo "--help|$(key 50)|1700000000|true|0|0|0|0||" >> "$SECRETS_FILE"
quiet cli_main secret remove --help; set +e
check "a user named --help can be removed" 0 "$(grep -c '^--help|' "$SECRETS_FILE")"
( cli_main secret remove --help ) </dev/null >/dev/null 2>&1
check "without such a user it is help" 0 "$?"

# ── Snapshots keep the reason why a user is off ──────────────
users 'adm' 'z'
_activate_restored_state() { load_settings; load_secrets; }
quiet secret_toggle adm disable
quiet run_snapshot create s1
quiet secret_toggle adm enable
load_secrets; quiet secret_set_limits adm "" "" 1000
engine 9090 adm 900 900; quiet cli_main sweep; set +e
check "later the quota stops the user" "false quota" "$(field adm 4) $(reason adm)"
quiet run_snapshot restore s1
quiet cli_main sweep; set +e
check "after the restore the admin's off counts" "false admin" "$(field adm 4) $(reason adm)"

# ── Extra instances ──────────────────────────────────────────
users 'u|true|1000' 'z'
echo 'u|100|100' > "$STATS/user_traffic"; echo '700|800' > "$STATS/cumulative_traffic"
echo 'u|40|40' > "$STATS/user_traffic_snapshot"; echo '40|40' > "$STATS/global_traffic_snapshot"
engine 9090 u 50 40
quiet flush_traffic_to_disk
check "without extra instances only the primary counts" "210" "$(used u)"
echo '8443|9091|true|x' > "$INSTANCES_FILE"
echo s1 > "$RUN/8443"; engine 9091 u 5000 5000
quiet flush_traffic_to_disk
check "traffic from before the update is not billed" "210 710|800" "$(used u) $(cat "$STATS/cumulative_traffic")"
engine 9091 u 5100 5050
in_daemon update_traffic
check "the service adds new traffic" "360 810|850" "$(used u) $(cat "$STATS/cumulative_traffic")"
quiet flush_traffic_to_disk; in_daemon update_traffic; quiet flush_traffic_to_disk
check "nobody adds it twice" "360 810|850" "$(used u) $(cat "$STATS/cumulative_traffic")"
echo s2 > "$RUN/8443"; engine 9091 u 6000 5050
quiet flush_traffic_to_disk
check "a new container starts at 0, also when it counted more than the old one" "11410" "$(used u)"
rm -f "$MET/9091"; quiet flush_traffic_to_disk
engine 9091 u 6001 5050; quiet flush_traffic_to_disk
check "an instance that did not answer once is not counted twice" "11411" "$(used u)"
engine 9091 u 9000 9000; touch "$TEST_ROOT/restart_now"
quiet flush_traffic_to_disk
check "a restart during the reading is not counted now" "11411" "$(used u)"
engine 9091 u 3 3
quiet flush_traffic_to_disk
check "but from 0 at the next time" "11417" "$(used u)"
R=$(in_daemon '_replace_files_checked() { return 1; }; engine 9091 u 13 3; update_traffic; update_traffic; echo "$((_cum_user_in[u] + _cum_user_out[u]))"')
check "a full disk does not make the service count twice" "11427" "$R"
quiet flush_traffic_to_disk
quiet secret_reset_traffic u
quiet flush_traffic_to_disk; in_daemon update_traffic
check "a reset covers the extra port and stays" "0" "$(($(used u) + 0))"
engine 9091 u 613 503
quiet cli_main sweep; set +e
check "the quota counts both ports" "false quota 1100" "$(field u 4) $(reason u) $(used u)"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
