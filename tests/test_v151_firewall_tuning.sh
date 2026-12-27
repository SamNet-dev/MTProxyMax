#!/bin/bash
# Firewall, rate limits, kernel tuning, geo-blocking, cover site and failover. The kernel
# tools are replaced by small models that remember the rules in files.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/mtp" CONFIG_DIR="$TEST_ROOT/mtp/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/geoblock" "$TEST_ROOT/sysctl.d"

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

_cover_site_problem() { return 1; } # asks the site itself

# ── Models of the kernel tools ───────────────────────────────
RULES="$TEST_ROOT/rules" # lines such as: filter -A INPUT -p tcp ...
KERNEL="$TEST_ROOT/kernel" # lines such as: net.core.somaxconn=4096
SETS="$TEST_ROOT/sets"
QDISC="$TEST_ROOT/qdisc"
: > "$RULES"; : > "$SETS"; : > "$QDISC"
iptables() {
    local _t=filter _op="" _spec _i
    while [ $# -gt 0 ]; do
        case "$1" in
            -t) _t="$2"; shift 2 ;;
            -w) shift ;;
            -S) [ -z "${2:-}" ] || grep "^${_t} -[AN] $2\\b" "$RULES" >/dev/null || return 1; grep "^${_t} " "$RULES" | cut -d' ' -f2-; return 0 ;;
            -[ACDINFX]) _op="$1"; shift; break ;;
            *) return 2 ;;
        esac
    done
    _spec="$*"
    case "$_op" in
        -A | -I) printf '%s\n' "${_t} -A ${_spec}" >> "$RULES" ;;
        -C) grep -Fx -- "${_t} -A ${_spec}" "$RULES" >/dev/null ;;
        -D)
            _i=$(grep -nFx -- "${_t} -A ${_spec}" "$RULES" | head -1 | cut -d: -f1)
            [ -n "$_i" ] || return 1
            sed "${_i}d" "$RULES" > "$RULES.new"; cat "$RULES.new" > "$RULES" ;;
        *) return 1 ;;
    esac
}
iptables-save() {
    local _t
    for _t in filter nat mangle; do
        echo "*${_t}"
        grep "^${_t} -A" "$RULES" | cut -d' ' -f2-
        echo COMMIT
    done
}
iptables-restore() {
    local _l _t=""
    while IFS= read -r _l; do
        case "$_l" in
            \**) _t="${_l#\*}" ;;
            -D*) set -f; eval "iptables -t $_t ${_l//!/\\!}"; set +f ;;
        esac
    done
}
ip6tables() { return 1; }
ip6tables-save() { :; }
ip6tables-restore() { cat >/dev/null; }
nft() { return 1; }
ipset() {
    case "$1" in
        create) shift; [ "$1" != -exist ] || shift; printf '%s\n' "$1" >> "$SETS" ;;
        destroy) grep -vFx -- "$2" "$SETS" > "$SETS.new"; cat "$SETS.new" > "$SETS" ;;
        list) if [ "$2" = -n ] && [ -n "${3:-}" ]; then grep -Fx -- "$3" "$SETS"; else cat "$SETS"; fi ;;
        restore) cat >/dev/null ;;
    esac
}
tc() {
    case "$*" in
        "qdisc show dev"*) sed 's/ dev eth0//' "$QDISC" ;;
        "qdisc show"*) cat "$QDISC" ;;
        "qdisc del"*) : > "$QDISC" ;;
        "qdisc add"*) echo "qdisc htb 4d54: dev eth0 root refcnt 2 r2q 10 default 0" > "$QDISC" ;;
    esac
}
ip() { echo "default via 192.0.2.1 dev eth0"; }
sysctl() {
    case "$1" in
        -n) grep "^$2=" "$KERNEL" | cut -d= -f2- | grep . ;;
        -w) sed "s|^${2%%=*}=.*|$2|" "$KERNEL" > "$KERNEL.new"; cat "$KERNEL.new" > "$KERNEL" ;;
        *) local _f; for _f in "$TEST_ROOT"/sysctl.d/*.conf; do sed -n 's/^\([a-z][^ =]*\) *= */\1=/p' "$_f" 2>/dev/null; done |
            while IFS= read -r _f; do sysctl -w "$_f"; done ;;
    esac
}
sshd() { echo "port 2222"; }
ss() { :; }
systemctl() { return 1; }
nproc() { echo 2; }
docker() { return 1; }
curl() { return 1; }
sleep() { :; }
check_root() { :; }
command_exists() { return 0; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
confirm_settings_restart() { return 0; }
restart_proxy_container() { return 0; }
reload_proxy_config() { return 0; }
flush_traffic_to_disk() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
audit_log() { :; }
telegram_send_message() { :; }
_TUNING_DIR="$TEST_ROOT/sysctl.d"
_HOST_STATE_DIR="$TEST_ROOT/state"

quiet() { "$@" </dev/null >/dev/null 2>&1; }
status() { quiet "$@"; echo "$?"; }
setting() { sed -n "s/^$1='\(.*\)'/\1/p" "$INSTALL_DIR/settings.conf"; }
count() { grep -c -- "$1" "$RULES"; }

echo "Firewall, limits and tuning"
PROXY_PORT=443 PROXY_DOMAIN=example.com
quiet save_settings

# ── Rate limit unit ──────────────────────────────────────────
quiet run_qos set 8
check "8 Mbit/s is 1000 kilobytes per second" 2 "$(count 'hashlimit-above 1000kb/s')"
quiet run_qos set 16
check "a new limit replaces the rules of the old one" 2 "$(count mtproxy_qos_)"
quiet run_qos off
check "qos off leaves no rule" 0 "$(count mtproxy_qos_)"
quiet run_qos set 8
sed "/^QOS_UNIT=/d" "$INSTALL_DIR/settings.conf" > "$TEST_ROOT/old.conf"
cat "$TEST_ROOT/old.conf" > "$INSTALL_DIR/settings.conf"
load_settings
check "an update keeps the speed that 'qos set 8' gave before" 64 "$QOS_LIMIT_MBPS"
quiet save_settings; load_settings
check "the number is converted only once" 64 "$QOS_LIMIT_MBPS"
quiet run_qos set 8; load_settings
check "a new number means real Mbit/s" 8 "$QOS_LIMIT_MBPS"
quiet run_qos off

# ── Redirects never take SSH ─────────────────────────────────
check "port-pool refuses the SSH port" 1 "$(status run_port_pool add 2222)"
check "port-hop refuses a range with the SSH port" 1 "$(status run_port_hop add 2000:3000)"
check "nothing is redirected after a refusal" 0 "$(count 'j REDIRECT')"
quiet run_port_pool add 9443
check "a free port is redirected" 1 "$(count 'dport 9443 .*to-ports 443')"
check "only traffic to this server is redirected" 1 "$(count 'dport 9443 .*--dst-type LOCAL')"
load_settings; PORT_POOL_PORTS="2222,9443"; quiet save_settings
quiet apply_firewall_rules
check "a saved SSH port from an older version is not redirected" 0 "$(count 'dport 2222 .*REDIRECT')"
load_settings; PORT_POOL_PORTS=""; quiet save_settings; quiet apply_firewall_rules

# ── Geo-blocking ─────────────────────────────────────────────
echo "192.0.2.0/24" > "$INSTALL_DIR/geoblock/aa.zone"
load_settings; GEOBLOCK_MODE=whitelist; BLOCKLIST_COUNTRIES=aa; quiet save_settings
quiet geoblock_reapply_all
check "a whitelist accepts nothing by itself, so bans still count" 0 "$(count 'j ACCEPT')"
check "a whitelist drops everybody outside the list" 1 "$(count '! --match-set mtpmax_aa src .*-j DROP')"
quiet geoblock_reapply_all
check "loading it again does not add rules" 1 "$(count mtproxymax-geoblock)"
GEOBLOCK_MODE=blacklist; quiet save_settings
quiet geoblock_remove_all; quiet _remove_default_drop
BLOCKLIST_COUNTRIES=""; quiet save_settings

# ── Bans ─────────────────────────────────────────────────────
quiet ban_ip 198.51.100.77/24
check "a ban is saved as the network that is blocked" 198.51.100.0/24 "$(cat "$BANLIST_FILE")"
check "the same network in another spelling can be unbanned" 0 "$(status unban_ip 198.51.100.5/24)"
check "unban removes the rule" 0 "$(count mtproxymax-ban)"
check "unban of an unknown address is an error" 1 "$(status unban_ip 198.51.100.9)"
check "banning every address is refused" 1 "$(status ban_ip 0.0.0.0/0)"
echo "2001:DB8::1" > "$BANLIST_FILE"
check "an IPv6 address in another spelling can be unbanned" 0 "$(status unban_ip 2001:db8:0:0::1)"

# ── Speed limits ─────────────────────────────────────────────
check "a speed that is no number is refused" 1 "$(status speed_limit_set 443 abc)"
check "and not saved" 0 "$({ cat "$SPEED_LIMITS_FILE" 2>/dev/null || true; } | grep -c abc)"
echo "qdisc tbf 1: dev eth0 root refcnt 2 rate 900Mbit" > "$QDISC"
check "a speed limit fails next to the shaping of somebody else" 1 "$(status speed_limit_set 443 5000)"
check "the shaping of somebody else survives" 1 "$(grep -c tbf "$QDISC")"
quiet speed_limit_clear
check "clear does not delete it either" 1 "$(grep -c tbf "$QDISC")"
echo "qdisc fq_codel 0: dev eth0 root refcnt 2" > "$QDISC"
check "a speed limit is set" 0 "$(status speed_limit_set 443 5000)"
check "it is saved with its values" 1 "$(grep -c '^443|port|5000|5000|true' "$SPEED_LIMITS_FILE")"
check "downloads of the proxy go to its class" 1 "$(count 'sport 443 .*j CLASSIFY')"
quiet speed_limit_set global 20000 8000; quiet speed_limit_set 443 6000 3000
check "a second limit is saved and the first one can be changed" "443 6000 3000,global 20000 8000," \
    "$(grep -v '^#' "$SPEED_LIMITS_FILE" | sort | awk -F'|' '{ printf "%s %s %s,", $1, $3, $4 }')"
check "uploads are limited as well" 1 "$(count 'dport 443 .*hashlimit-above 375000b/s')"
quiet speed_limit_remove global
check "a limit can be removed" "443 " "$(grep -v '^#' "$SPEED_LIMITS_FILE" | cut -d'|' -f1 | tr '\n' ' ')"
rm -f "${SPEED_LIMITS_FILE:?}"; quiet load_speed_limits
check "no file means no limits, also in an open menu" 0 "${#SPEED_LIMIT_TARGETS[@]}"
quiet speed_limit_clear

# ── Kernel settings ──────────────────────────────────────────
cat > "$KERNEL" <<'K'
net.core.somaxconn=8192
net.core.netdev_max_backlog=1000
net.ipv4.tcp_max_syn_backlog=1024
net.ipv4.tcp_notsent_lowat=4294967295
net.core.busy_read=0
net.core.busy_poll=0
net.core.default_qdisc=fq_codel
net.ipv4.tcp_congestion_control=cubic
net.ipv4.tcp_fastopen=1
net.ipv4.tcp_slow_start_after_idle=1
net.ipv4.tcp_ecn=2
net.ipv4.tcp_rmem=4096 131072 6291456
net.ipv4.tcp_wmem=4096 16384 4194304
K
cp "$KERNEL" "$TEST_ROOT/kernel.before"
quiet run_socket_boost on; quiet run_socket_boost on
check "socket-boost changes the kernel" 65535 "$(sysctl -n net.core.somaxconn)"
quiet run_socket_boost off
check "socket-boost off brings the old values back" "" "$(diff "$TEST_ROOT/kernel.before" "$KERNEL")"
quiet run_tcp_boost on; quiet run_bbr on; quiet run_tcp_boost off
check "one booster off keeps what another one needs" bbr "$(sysctl -n net.ipv4.tcp_congestion_control)"
quiet run_bbr off
check "the last one off restores the kernel" "" "$(diff "$TEST_ROOT/kernel.before" "$KERNEL")"

# ── Removing everything ──────────────────────────────────────
: > "$RULES"; : > "$SETS"
cat > "$RULES" <<'R'
filter -A INPUT -p tcp -m tcp --dport 22 -j ACCEPT
filter -A INPUT -p tcp -m tcp --dport 80 -m comment --comment my-mtproxymax_qos -j ACCEPT
filter -A INPUT -p tcp -m tcp --dport 1443 -m comment --comment mtproxymax_shield -j DROP
filter -A INPUT -p tcp -m tcp --dport 443 -m set --match-set mtp_scanners src -j DROP
filter -A INPUT -p tcp -m tcp --dport 443 -m hashlimit --hashlimit-above 8000kb/s --hashlimit-mode srcip --hashlimit-name mtproxy_qos_in -j DROP
filter -A INPUT -p tcp -m tcp --dport 443 -m hashlimit --hashlimit-above 5kb/s --hashlimit-mode srcip --hashlimit-name other -j DROP
nat -A PREROUTING -p tcp -m tcp --dport 9443 -m comment --comment mtproxymax_portpool -j REDIRECT --to-ports 443
R
printf '%s\n' mtp_scanners mtpmax_aa my_set > "$SETS"
echo "net.core.somaxconn = 65535" > "$TEST_ROOT/sysctl.d/99-mtproxymax-sockboost.conf"
echo "x = 1" > "$TEST_ROOT/sysctl.d/50-mine.conf"
(
    # The real paths of the host stay out of this test
    rm() { local _a; for _a in "$@"; do case "$_a" in -*|"$TEST_ROOT"/*) ;; *) return 0 ;; esac; done; command rm "$@"; }
    rmdir() { :; }
    _ssh_shield_remove() { :; }
    traffic_tracking_teardown() { :; }
    quiet _firewall_remove_all
    echo "$?" > "$TEST_ROOT/rc"
)
check "remove everything succeeds" 0 "$(cat "$TEST_ROOT/rc")"
check "every rule of ours is gone, on any port and of any version" 0 "$(grep -cE 'mtproxymax_(shield|portpool)|mtp_scanners|mtproxy_qos' <(grep -v 'my-mtproxymax' "$RULES"))"
check "rules of others stay" 3 "$(grep -c . "$RULES")"
check "ipsets of others stay" my_set "$(cat "$SETS")"
check "our sysctl files are gone, others stay" 50-mine.conf "$(ls "$TEST_ROOT/sysctl.d")"

# ── Lockdown ─────────────────────────────────────────────────
: > "$RULES"
load_settings; STEALTH_SHIELD=true STEALTH_PRESET=normal STEALTH_MSS_CLAMP=true UNKNOWN_SNI_ACTION=drop; quiet save_settings
quiet run_lockdown on; quiet run_lockdown on
check "lockdown turns everything on" "true ultra" "$(setting LOCKDOWN_MODE) $(setting STEALTH_PRESET)"
quiet run_lockdown off
check "lockdown off brings the earlier settings back" "true normal true drop" \
    "$(setting STEALTH_SHIELD) $(setting STEALTH_PRESET) $(setting STEALTH_MSS_CLAMP) $(setting UNKNOWN_SNI_ACTION)"

# ── Cover site ───────────────────────────────────────────────
load_settings; MASKING_HOST=site.example MASKING_PORT=8443; quiet save_settings
check "a cover site with a wrong port is refused" 1 "$(status run_cover_shield on https://example.net:abc)"
check "and changes nothing" site.example "$(setting MASKING_HOST)"
quiet run_cover_shield target 'https://[2001:db8::1]:444'
check "an IPv6 cover site is split into address and port" "2001:db8::1 444" "$(setting MASKING_HOST) $(setting MASKING_PORT)"
quiet run_cover_shield on https://example.net/path; quiet run_cover_shield off
check "cover-shield off brings the earlier mask site back" "site.example 8443" "$(setting MASKING_HOST) $(setting MASKING_PORT)"

# ── Automatic cover domain ───────────────────────────────────
load_settings; PROXY_DOMAIN="old.example,second.example"; quiet save_settings
check "auto-sni fails when no site answers" 1 "$(status run_auto_sni apply)"
check "and keeps the domain" "old.example,second.example" "$(setting PROXY_DOMAIN)"
curl() { case "$*" in *www.apple.com*) echo 0.050 ;; *) echo 0.200 ;; esac; }
quiet run_auto_sni apply
check "auto-sni keeps the old domains, so links keep working" "www.apple.com,old.example,second.example" "$(setting PROXY_DOMAIN)"
curl() { return 1; }

# ── Resources ────────────────────────────────────────────────
check "more CPUs than the server has are refused" 1 "$(status run_resources set 64 512m)"
check "less memory than Docker accepts is refused" 1 "$(status run_resources set 1 3m)"
check "nothing was saved" "|" "$(setting PROXY_CPUS)|$(setting PROXY_MEMORY)"

# ── Shared accounts ──────────────────────────────────────────
_fetch_metrics() {
    echo 'telemt_user_unique_ips_current{user="shared"} 7'
    echo 'telemt_user_unique_ips_current{user="normal"} 2'
}
check "leak-scan names the user with many addresses only" "shared:1 normal:0" \
    "shared:$(run_leak_scan 3 2>&1 | grep -c shared) normal:$(run_leak_scan 3 2>&1 | grep -c normal)"

# ── Failover ─────────────────────────────────────────────────
load_upstreams
UPSTREAM_NAMES=(bad good) UPSTREAM_TYPES=(socks5 socks5) UPSTREAM_ADDRS=(192.0.2.1:1 192.0.2.2:1) UPSTREAM_USERS=("" "")
UPSTREAM_PASSES=("" "") UPSTREAM_WEIGHTS=(10 10) UPSTREAM_IFACES=("" "") UPSTREAM_ENABLED=(true false)
quiet save_upstreams
upstream_test() { [ "$1" = good ]; }
quiet run_auto_failover on
sweep_once() { if declare -F failover_check >/dev/null; then ( quiet failover_check ); fi; }
sweep_once; sweep_once
check "two failed checks change nothing" true "$(grep '^bad|' "$UPSTREAMS_FILE" | awk -F'|' '{print $NF}')"
sweep_once
check "the third one switches to the working upstream" "false true" \
    "$(grep '^bad|' "$UPSTREAMS_FILE" | awk -F'|' '{print $NF}') $(grep '^good|' "$UPSTREAMS_FILE" | awk -F'|' '{print $NF}')"

echo ""
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
