#!/bin/bash
# The update step must be finished however often it is interrupted, and data that older
# versions stored wrongly must be repaired only when it is clear what was meant.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
DAEMON=""
trap '[ -z "$DAEMON" ] || kill "$DAEMON" 2>/dev/null; rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy" BIN_FILE="$TEST_ROOT/bin/mtproxymax"
SYSTEMD_DIR="$TEST_ROOT/systemd" INITD_DIR="$TEST_ROOT/init.d" RUNLEVELS_DIR="$TEST_ROOT/runlevels"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$SYSTEMD_DIR" "$INITD_DIR" "$RUNLEVELS_DIR/default" "$TEST_ROOT/bin"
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

LOG="$TEST_ROOT/commands.log" LOCK="$INSTALL_DIR/.migrate.lock" BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
UNIT="$SYSTEMD_DIR/mtproxymax-telegram.service" ENABLED="$TEST_ROOT/enabled"
INIT=systemd STARTS=yes
detect_init_system() { echo "$INIT"; }
# A restarted daemon has the present bot script open and writes its PID, like the real one
start_daemon() {
    [ -z "$DAEMON" ] || kill "$DAEMON" 2>/dev/null
    sleep 300 < "$BOT" >/dev/null 2>&1 &
    DAEMON=$!
    echo "$DAEMON" > "$INSTALL_DIR/mtproxymax-telegram.pid"
}
systemctl() {
    echo "systemctl $*" >> "$LOG"
    case "$1 $*" in
        is-enabled*telegram*) [ -e "$ENABLED" ] ;;
        enable*telegram*) : > "$ENABLED" ;;
        restart*telegram*) [ "$STARTS" = yes ] ;;
    esac
}
id() { echo 0; }
check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
logged() { cat "$LOG" 2>/dev/null | grep -c -- "$1"; }
state() {
    local s; s=$(cat "$LOCK" 2>/dev/null)
    if [ "$s" = "$VERSION $(cksum < "$INSTALL_DIR/mtproxymax")" ]; then echo done
    elif [[ "$s" == "restart "* ]]; then echo waiting; else echo open; fi
}
settings() { sed -n "s/^$1='\(.*\)'/\1/p" "$SETTINGS_FILE"; }

echo "Update step and old data"
quiet save_settings; quiet load_settings

# ── Interrupted updates ──────────────────────────────────────
: > "$LOG"
quiet _post_update_migrate status
check "a restart that was only asked for is not done yet" waiting "$(state)"
quiet _post_update_migrate status
check "and it is not repeated at once" 1 "$(logged 'restart --no-block mtproxymax-telegram')"
start_daemon
quiet _post_update_migrate status
check "it is done when the daemon runs the new script" done "$(state)"
: > "$LOG"; quiet _post_update_migrate status
check "then nothing is checked any more" 0 "$(logged .)"

echo "# v2" >> "$INSTALL_DIR/mtproxymax"
# Killed after the bot script was written, before the restart
parent() { awk '{print $4}' "/proc/$1/stat"; }
( ensure_background_service() { local me=$BASHPID; kill -9 "$(parent "$me")" "$me"; sleep 5; }; quiet _post_update_migrate status ) 2>/dev/null
check "killed before the restart: not done" waiting "$(state)"
: > "$LOG"; quiet _post_update_migrate status
check "the next command restarts the old daemon" 1 "$(logged 'restart --no-block mtproxymax-telegram')"
start_daemon; quiet _post_update_migrate status
check "and then it is done" done "$(state)"

echo "# v3" >> "$INSTALL_DIR/mtproxymax"
# Killed in the middle of the first steps
( telegram_generate_service_script() { kill -9 "$BASHPID"; sleep 5; }; quiet _post_update_migrate status ) 2>/dev/null
check "killed in an early step: everything is open" open "$(state)"
printf 'restart 17' > "$LOCK"
: > "$LOG"; quiet _post_update_migrate status
check "a cut-off note starts all over" 1 "$(logged 'restart --no-block mtproxymax-telegram')"

printf 'restart 1 %s %s\n' "$VERSION" "$(cksum < "$INSTALL_DIR/mtproxymax")" > "$LOCK"
: > "$LOG"; quiet _post_update_migrate status
check "a daemon that never came up is tried again" 1 "$(logged 'restart --no-block mtproxymax-telegram')"

start_daemon; rm -f "$ENABLED"
printf 'restart 1 %s %s\n' "$VERSION" "$(cksum < "$INSTALL_DIR/mtproxymax")" > "$LOCK"
: > "$LOG"; quiet _post_update_migrate status; quiet _post_update_migrate status
check "a service that is not enabled is enabled without a restart" "1 0 done" "$(logged 'enable mtproxymax-telegram') $(logged 'restart') $(state)"

printf 'restart 1 %s %s\n' "$VERSION" "$(cksum < "$INSTALL_DIR/mtproxymax")" > "$LOCK"
quiet telegram_generate_service_script
_started_by_background_service() { return 0; }
( quiet _post_update_migrate sweep; echo "went on" >> "$LOG" )
check "the sweep ends when the service restarts" 0 "$(logged 'went on')"
STARTS=no
printf 'restart 1 %s %s\n' "$VERSION" "$(cksum < "$INSTALL_DIR/mtproxymax")" > "$LOCK"
( quiet _post_update_migrate sweep; echo "went on" >> "$LOG" )
check "the sweep does its work when the restart was refused" 1 "$(logged 'went on')"
STARTS=yes
_started_by_background_service() { return 1; }

INIT=none
rm -f "$LOCK"; : > "$LOG"; quiet _post_update_migrate status
one=$(ls -i "$BOT")
quiet _post_update_migrate status; quiet _post_update_migrate status
check "without an init system the steps run once" "$one" "$(ls -i "$BOT")"
check "and no service is tried" 0 "$(logged 'restart')"
INIT=systemd

# ── The old engine configuration ─────────────────────────────
echo 'port = 443' > "$CONFIG_DIR/config.toml"
rm -f "$STATS_DIR/.engine_config_state"
quiet _migrate_old_data
docker() { echo "2020-01-01T00:00:00.5Z"; }
check "an engine started before the update waits for a restart" yes "$(_engine_restart_pending && echo yes)"
docker() { echo "2090-01-01T00:00:00.5Z"; }
check "a restarted one does not" "" "$(_engine_restart_pending && echo yes)"
docker() { return 1; }

# ── Numbers with a leading zero ──────────────────────────────
sed -i.bak "s/^QOS_LIMIT_MBPS=.*/QOS_LIMIT_MBPS='08'/; /^QOS_UNIT=/d; s/^REPLICATION_SYNC_INTERVAL=.*/REPLICATION_SYNC_INTERVAL='060'/" "$SETTINGS_FILE"
( quiet load_settings; quiet save_settings )
check "a QoS limit of 08 becomes a number" "64 mbit-x8 60" "$(settings QOS_LIMIT_MBPS) $(settings QOS_UNIT) $(settings REPLICATION_SYNC_INTERVAL)"
steps=$(
    _ipt_delete_by_comment() { :; }; iptables() { return 1; }; nft() { :; }; _firewall_ports() { echo 443; }
    # shellcheck disable=SC2034
    apply_qos_rules() { local x=08; x=$((x * 2)); }
    for f in apply_port_pool_rules apply_port_hop_rules apply_anti_dpi_rules apply_scanner_shield_rules; do eval "$f() { echo $f; }"; done
    quietly=$(_apply_firewall_rules_locked 2>/dev/null); echo "$quietly" | grep -c apply_
)
check "an error in the QoS step does not skip the other rules" 4 "$steps"

# ── Expiry dates of old imports ──────────────────────────────
expiry() { if _clear_old_expiry "$1"; then echo "$_VALID_VALUE"; else echo unclear; fi; }
check "2027/05/01" 2027-05-01T23:59:59Z "$(expiry 2027/05/01)"
check "2027.5.1" 2027-05-01T23:59:59Z "$(expiry 2027.5.1)"
check "2027-05-01 10:00" 2027-05-01T10:00:00Z "$(expiry '2027-05-01 10:00')"
check "13.05.2027" 2027-05-13T23:59:59Z "$(expiry 13.05.2027)"
check "05/13/2027" 2027-05-13T23:59:59Z "$(expiry 05/13/2027)"
check "08.08.2027" 2027-08-08T23:59:59Z "$(expiry 08.08.2027)"
for d in 01.05.2027 01/05/27 2027/05-01 2027/02/30 31.02.2027 30d 1798761600 '2027-05-01 25:00'; do
    check "${d} is not guessed" unclear "$(expiry "$d")"
done
K=0123456789abcdef0123456789abcde
cat > "$SECRETS_FILE" <<DB
a|${K}1|1700000000|true|0|0|0|2027/05/01||
b|${K}2|1700000000|true|0|0|0|01.05.2027||
c|${K}3|1700000000|false|0|0|0|30d||
DB
rm -f "$INSTALL_DIR/secrets_disabled.conf"
( quiet _migrate_old_data )
check "a clear date is converted and the user stays on" "true|2027-05-01T23:59:59Z" "$(awk -F'|' '$1=="a"{print $4 "|" $8}' "$SECRETS_FILE")"
check "an unclear one stays visible and the user is off" "false|01.05.2027" "$(awk -F'|' '$1=="b"{print $4 "|" $8}' "$SECRETS_FILE")"
check "who was off before stays off for good" "b|expiry c|admin" "$(sort "$INSTALL_DIR/secrets_disabled.conf" | tr '\n' ' ' | sed 's/ $//')"
load_secrets
out=$(secret_list 2>/dev/null)
check "the list shows the reason" 1 "$(echo "$out" | grep -c "bad date.*'01.05.2027' cannot be read")"
proxy_state() { echo stopped; }
out=$(show_status 2>/dev/null)
check "the status shows who is off, without the admin's users" "1 0" "$(echo "$out" | grep -c 'cannot be read:.*b (01.05.2027)') $(echo "$out" | grep -c '30d')"
check "date(1) does not guess a date" 0 "$(_iso_to_epoch 01/05/2027)"

# ── Vouchers used on an old version ──────────────────────────
code() { echo "MTP-0000000$1-AAAAAAAA"; }
: > "$VOUCHERS_FILE"
for i in 1 2 3 4 5 6 7; do echo "$(code $i)|1073741824|30|15|5|standard|ACTIVE|2023-11-14 22:13:20 UTC|-|-" >> "$VOUCHERS_FILE"; done
sed -i.bak "s/^$(code 7)\(.*\)ACTIVE/$(code 7)\1REVOKED/" "$VOUCHERS_FILE"
cat > "$SECRETS_FILE" <<DB
bob|${K}1|1700000001|true|15|5|1073741824|0|Voucher $(code 1)|
v_00000002-AAAAAAAA|${K}2|1700000001|true|15|5|1073741824|0|my friend|
eve|${K}3|1600000000|true|0|0|0|0|Voucher $(code 3)|
ann|${K}4|1700000001|true|0|0|0|0|asked for Voucher $(code 4)|
cus|${K}5|1700000001|true|0|0|0|0|Voucher $(code 5)|
cu2|${K}6|1700000009|true|0|0|0|0|Voucher $(code 5)|
rev|${K}7|1700000009|true|0|0|0|0|Voucher $(code 7)|
DB
echo "old|${K}8|1700000001|true|0|0|0|0|Voucher $(code 6)|" > "$INSTALL_DIR/secrets_archive.conf"
( quiet _migrate_old_data )
row() { awk -F'|' -v c="$(code "$1")" '$1==c {print $7 "|" $9}' "$VOUCHERS_FILE"; }
check "the note of the account proves the use" "REDEEMED|bob" "$(row 1)"
check "so does its name" "REDEEMED|v_00000002-AAAAAAAA" "$(row 2)"
check "an account older than the code proves nothing" "ACTIVE|-" "$(row 3)"
check "nor does another note" "ACTIVE|-" "$(row 4)"
check "a cloned account leaves the owner open" "REDEEMED|-" "$(row 5)"
check "an archived account counts" "REDEEMED|old" "$(row 6)"
check "a revoked code stays revoked" "REVOKED|-" "$(row 7)"
check "no row is lost" 7 "$(grep -c . "$VOUCHERS_FILE")"
sed -i.bak "s/^$(code 1)\(.*\)REDEEMED\(.*\)|bob|.*/$(code 1)\1ACTIVE\2|-|-/" "$VOUCHERS_FILE"
( voucher_redeem "$(code 1)" thief ) >/dev/null 2>&1
check "redeem refuses such a code, too" "1 REDEEMED|bob 0" "$? $(row 1) $(grep -c '^thief|' "$SECRETS_FILE")"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failures"
[ "$TESTS_FAILED" -eq 0 ]
