#!/bin/bash
# Countries, port lists, bans and speed limits: two commands at the same time, a country list
# that cannot be downloaded, a port change, and what stays with the admin of the server.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/mtp" CONFIG_DIR="$TEST_ROOT/mtp/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/geoblock"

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

# ── Models: the firewall accepts everything, QDISC holds "interface|qdisc" ──
QDISC="$TEST_ROOT/qdisc"
: > "$QDISC"
OLD_CHAIN=1
iptables() { case "$*" in *"-C "*) return 1 ;; *"-D "*) return 1 ;; *"-S MTPROXYMAX_QOS"*) return "$OLD_CHAIN" ;; esac; }
ip6tables() { iptables "$@"; }
iptables-save() { :; }
ip6tables-save() { :; }
iptables-restore() { cat >/dev/null; }
ip6tables-restore() { cat >/dev/null; }
nft() { return 1; }
ipset() { [ "$1" != restore ] || cat >/dev/null; }
tc() {
    case "$*" in
        "qdisc show dev "*) awk -F'|' -v d="$4" '$1 == d { print $2 }' "$QDISC" ;;
        "qdisc show"*) awk -F'|' '{ sub(/ root/, " dev " $1 " root", $2); print $2 }' "$QDISC" ;;
        "qdisc del dev "*) grep -v "^$4|" "$QDISC" > "$QDISC.new"; cat "$QDISC.new" > "$QDISC" ;;
    esac
}
ip() { echo "default via 192.0.2.1 dev eth0"; }
ss() { :; }
sshd() { echo "port 22"; }
docker() { return 1; }
curl() { return 1; }
check_root() { :; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
confirm_settings_restart() { return 0; }
get_public_ip() { echo 203.0.113.1; }
_ssh_connection() { :; }
_listening_ports_between() { :; }
audit_log() { :; }

quiet() { "$@" </dev/null >/dev/null 2>&1; }
status() { quiet "$@"; echo "$?"; }
setting() { sed -n "s/^$1='\(.*\)'/\1/p" "$INSTALL_DIR/settings.conf"; }
sorted() { tr ',' '\n' | sort | tr '\n' ' '; }
# Every argument is a command; all of them run at the same time, each as its own process
together() {
    local _c
    for _c in "$@"; do ( quiet load_settings; quiet eval "$_c" ) & done
    wait
}

echo "Firewall lists, round 2"
PROXY_PORT=443 PROXY_DOMAIN=example.com
quiet save_settings

# ── Commands at the same time ────────────────────────────────
echo 192.0.2.0/25 > "$INSTALL_DIR/geoblock/aa.zone"
echo 192.0.2.128/25 > "$INSTALL_DIR/geoblock/bb.zone"
# A slow disk, so that the commands really overlap
eval "_real$(declare -f _replace_file_checked)"
_replace_file_checked() { sleep 0.2; _real_replace_file_checked "$@"; }
eval "_real_$(declare -f save_settings)"
save_settings() { sleep 0.2; _real_save_settings "$@"; }

together "geoblock_add aa" "geoblock_add bb"
check "two countries added together are both saved" "aa bb " "$(setting BLOCKLIST_COUNTRIES | sorted)"
together "run_port_pool add 8101" "run_port_pool add 8102" "run_port_hop add 7101:7110" "run_port_hop add 7201:7210"
check "ports added to the pool together are all saved" "8101 8102 " "$(setting PORT_POOL_PORTS | sorted)"
check "ranges added together are all saved" "7101:7110 7201:7210 " "$(setting PORT_HOP_RANGES | sorted)"
together "run_port_pool remove 8101" "run_port_pool remove 8102" "run_port_hop remove 7101:7110" "run_port_hop rm 7201:7210"
check "and removed together they are all gone" "|" "$(setting PORT_POOL_PORTS)|$(setting PORT_HOP_RANGES)"
together "ban_ip 198.51.100.1" "ban_ip 198.51.100.2" "ban_ip 198.51.100.3"
check "three bans together are saved" 3 "$(grep -c . "$BANLIST_FILE")"
together "unban_ip 198.51.100.1" "unban_ip 198.51.100.2" "unban_ip 198.51.100.3"
check "three unbans together leave nothing behind" 0 "$(grep -c . "$BANLIST_FILE")"
together "speed_limit_set 443 8000" "speed_limit_set global 90000" "speed_limit_set 9999 5000"
check "three speed limits together are saved" "443 9999 global " "$(cut -d'|' -f1 "$SPEED_LIMITS_FILE" | sorted)"
apply_engine_settings() { :; }
together "tune_set client_ack 60" "tune_set client_handshake 20"
check "two tune values together are saved" "client_ack|60 client_handshake|20 " "$(sorted < "$_TUNE_FILE")"
quiet tune_clear client_ack
check "tune clear removes one value" "client_handshake|20" "$(cat "$_TUNE_FILE")"
quiet tune_clear all
check "tune clear all removes every value" "" "$(cat "$_TUNE_FILE" 2>/dev/null)"
sleep() { :; }
load_settings

exec 6>>"$INSTALL_DIR/.firewall.lock"; flock 6
_lock_fd() { return 1; }
check "a busy firewall makes the command fail" 1 "$(status ban_ip 198.51.100.7)"
check "and nothing is saved" 0 "$(grep -c . "$BANLIST_FILE")"
exec 6>&-
_lock_fd() { :; }

quiet ban_ip 1.2.3.4
check "a second ban names the address" 1 "$(ban_ip 1.2.3.4 2>&1 | grep -cF "'1.2.3.4' is already banned")"

# ── Country lists ────────────────────────────────────────────
BLOCKLIST_COUNTRIES=aa; quiet save_settings; echo 192.0.2.0/25 > "$INSTALL_DIR/geoblock/aa.zone"
touch -t 202001010000 "$INSTALL_DIR/geoblock/aa.zone"
check "a new country without its list is refused" 1 "$(status geoblock_add cc)"
check "the list of a blocked country survives that" 192.0.2.0/25 "$(cat "$INSTALL_DIR/geoblock/aa.zone")"
echo 203.0.113.0/24 > "$INSTALL_DIR/geoblock/cc.zone"
check "an old list does not stop another country" 0 "$(status geoblock_add cc)"
curl() { local _o; while [ $# -gt 0 ]; do [ "$1" != -o ] || _o="$2"; shift; done; printf '%s\n' "$ANSWER" > "$_o"; }
ANSWER="<html>10.0.0.0/8 is blocked</html>"
check "a web page is no country list" 1 "$(status geoblock_add dd)"
quiet _download_country_cidrs aa
check "and does not replace a good one" 192.0.2.0/25 "$(cat "$INSTALL_DIR/geoblock/aa.zone")"
ANSWER="192.0.2.0/26"
quiet _download_country_cidrs aa
check "a new list replaces the old one" 192.0.2.0/26 "$(cat "$INSTALL_DIR/geoblock/aa.zone")"
check "no temporary file stays behind" "" "$(find "$INSTALL_DIR/geoblock" -name '.*' -type f)"

quiet run_geo_fence allow AA,aa,,bb; load_settings
check "geofence allow saves every country once" "whitelist aa,bb" "$(setting GEOBLOCK_MODE) $(setting BLOCKLIST_COUNTRIES)"
quiet run_geo_fence off; load_settings
check "geofence off ends the whitelist" "blacklist " "$(setting GEOBLOCK_MODE) $(setting BLOCKLIST_COUNTRIES)"
quiet run_geo_fence allow bb; load_settings; quiet geoblock_remove bb; load_settings
check "so does removing the last country" "blacklist " "$(setting GEOBLOCK_MODE) $(setting BLOCKLIST_COUNTRIES)"
GEOBLOCK_MODE=whitelist
check "a whitelist without countries is shown" 1 "$(geoblock_show | grep -c 'Mode: whitelist')"
GEOBLOCK_MODE=blacklist

# ── Speed limits and ports ───────────────────────────────────
printf '%s\n' '443|port|8000|4000|true' '8443|port|9000|9000|true' '9999|port|5000|5000|true' > "$SPEED_LIMITS_FILE"
PORT_POOL_PORTS=8443 PORT_HOP_RANGES=7101:7110; quiet save_settings; load_settings
_own_root_qdisc_real=$(declare -f _own_root_qdisc)
_own_root_qdisc() { return 0; }
_list=$(speed_limit_list)
check "the list says which limits work" "Active No Not" \
    "$(printf '%s\n' "$_list" | awk '$1 == 443 || $1 == 8443 || $1 == 9999 { printf "%s%s", (n++ ? " " : ""), $6 }')"
eval "$_own_root_qdisc_real"
check "a limit for a pool port is refused" 1 "$(status speed_limit_set 8443 1000)"
check "and for a port of a hop range" 1 "$(status speed_limit_set 7105 1000)"
check "a port of another program gets a warning" 1 "$(speed_limit_set 9999 5000 2>&1 | grep -c 'does not use port 9999')"
PROXY_PORT=9443; quiet save_settings
quiet speed_limit_follow_port 443
check "the limit follows the port of the proxy" "9443|port|8000|4000|true" "$(head -1 "$SPEED_LIMITS_FILE")"
PROXY_PORT=9999; quiet save_settings
quiet speed_limit_follow_port 9443
check "a limit that the new port has already is kept" "9999|port|5000|5000|true" "$(grep '^9999' "$SPEED_LIMITS_FILE")"

OLD_CHAIN=0
printf '%s\n' 'eth0|qdisc htb 1: root refcnt 2 r2q 10 default 0x10 x' 'eth1|qdisc htb 1: root refcnt 2 r2q 10 default 0x10 x' > "$QDISC"
( iptables() { case "$*" in *"-S MTPROXYMAX_QOS"*) return 0 ;; *) return 1 ;; esac; }; quiet speed_limit_clear )
check "only the shaping on the internet interface is ours after an update" eth1 "$(cut -d'|' -f1 "$QDISC")"

# ── SSH shield ───────────────────────────────────────────────
F2B="$TEST_ROOT/fail2ban"; mkdir -p "$F2B/jail.d"
_SSH_JAIL_FILE="$F2B/jail.d/mtproxymax-ssh.conf" _FAIL2BAN_MARK="$TEST_ROOT/mark"
echo "[sshd]" > "$F2B/jail.conf"
systemctl() { echo "$*" >> "$TEST_ROOT/systemctl"; }
service() { systemctl "$@"; }
rc-update() { :; }
fail2ban-client() { [ "$1" != reload ] || echo reload >> "$TEST_ROOT/systemctl"; }
# The function names our files by their full path
rm() { local _a; for _a in "$@"; do case "$_a" in
    /etc/fail2ban/jail.d/mtproxymax-ssh.conf) command rm -f "$_SSH_JAIL_FILE" ;;
    /etc/mtproxymax/fail2ban-installed) command rm -f "$_FAIL2BAN_MARK" ;;
    "$TEST_ROOT"/*) command rm -rf "$_a" ;; esac; done; }
if declare -F _fail2ban_config_sum >/dev/null; then _sum=$(_fail2ban_config_sum); else _sum=""; fi
shield_off() { : > "$TEST_ROOT/systemctl"; echo "$_sum" > "$_FAIL2BAN_MARK"; echo x > "$_SSH_JAIL_FILE"; quiet _ssh_shield_remove; cat "$TEST_ROOT/systemctl"; }
check "a fail2ban that only we used is stopped" "disable --now fail2ban" "$(shield_off)"
echo "[nginx]" > "$F2B/jail.d/admin.conf"
check "with a jail of the admin it keeps running" reload "$(shield_off)"

echo ""
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
