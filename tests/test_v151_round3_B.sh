#!/bin/bash
# Bans, speed limits, extra instances, kernel tuning, heal, the SSH shield, and what a WEB
# restore leaves in the firewall. Small models in files replace the kernel tools.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$TEST_ROOT/mtp" CONFIG_DIR="$TEST_ROOT/mtp/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$TEST_ROOT/sysctl.d" "$TEST_ROOT/listen" "$TEST_ROOT/box"

SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
trap 'command rm -rf "${TEST_ROOT:?}"' EXIT # the script has set one of its own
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

# ── Models ───────────────────────────────────────────────────
RULES="$TEST_ROOT/rules" RULES6="$TEST_ROOT/rules6"   # "INPUT -s 1.2.3.4/32 ..." as iptables-save prints them
: > "$RULES"; : > "$RULES6"
_model() {
    local _f="$1" _op="" _a _text; shift
    [ "$1" != -t ] || shift 2
    _op="$1"; shift
    [ "$_op" != -I ] || [[ ! "$2" =~ ^[0-9]+$ ]] || { _a="$1"; shift 2; set -- "$_a" "$@"; }
    if [ "$2" = -s ]; then
        _a="$3"
        if [[ "$_a" != */* ]]; then if [[ "$_a" == *:* ]]; then _a+=/128; else _a+=/32; fi; fi
        _text="$1 -s $_a -m comment --comment mtproxymax-ban -j DROP"
    else
        _text="$*"
    fi
    case "$_op" in
        -A | -I) echo "$_text" >> "$_f" ;;
        -C) grep -cxF -- "$_text" "$_f" >/dev/null ;;
        -D) grep -cxF -- "$_text" "$_f" >/dev/null || return 1
            awk -v t="$_text" '$0 == t && !n++ { next } { print }' "$_f" > "$_f.new"; cat "$_f.new" > "$_f" ;;
        *) return 1 ;;
    esac
}
iptables() { _model "$RULES" "$@"; }
ip6tables() { _model "$RULES6" "$@"; }
_save() { echo "*filter"; sed 's/^/-A /' "$1"; echo COMMIT; }
iptables-save() { _save "$RULES"; }
ip6tables-save() { _save "$RULES6"; }
_restore() { local _l; while IFS= read -r _l; do [[ "$_l" != "-I "* ]] || _model "$1" ${_l}; [[ "$_l" != "-D "* ]] || { grep -vxF -- "${_l#-D }" "$1" > "$1.new"; cat "$1.new" > "$1"; }; done; }
iptables-restore() { _restore "$RULES"; }
ip6tables-restore() { _restore "$RULES6"; }
nft() { return 1; }
tc() { :; }
ip() { echo "default via 192.0.2.1 dev eth0"; }
sshd() { echo "port 22"; }
docker() { case "$1" in run) shift; echo "$*" >> "$TEST_ROOT/box/runs" ;; *) return 1 ;; esac; }
curl() { return 1; }
check_root() { :; }
id() { echo 0; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
_ssh_connection() { :; }
_port_listening() { [ -e "$TEST_ROOT/listen/$1" ]; }
get_docker_image() { echo image; }
get_public_ip() { echo 203.0.113.1; }
geoblock_reapply_all() { echo "geo $BLOCKLIST_COUNTRIES $(ls "$GEOBLOCK_CACHE_DIR" 2>/dev/null)" >> "$TEST_ROOT/geo"; }
uname() { echo "${KVER:-6.8.0-1-generic}"; }

KERNEL="$TEST_ROOT/kernel"
kernel() { cat > "$KERNEL" <<K
net.ipv4.tcp_tw_reuse=$1
net.ipv4.tcp_fin_timeout=$2
net.netfilter.nf_conntrack_max=$3
net.netfilter.nf_conntrack_count=${4:-100}
net.ipv4.tcp_keepalive_time=7200
net.ipv4.tcp_keepalive_intvl=75
net.ipv4.tcp_keepalive_probes=9
net.core.somaxconn=4096
net.core.netdev_max_backlog=1000
net.ipv4.tcp_max_syn_backlog=1024
net.ipv4.tcp_notsent_lowat=4294967295
K
}
kernel 2 60 65536
sysctl() {
    local _new="$KERNEL.new.$BASHPID"
    case "$1" in
        -n) grep "^$2=" "$KERNEL" | cut -d= -f2- | grep . ;;
        -w) sed "s|^${2%%=*}=.*|$2|" "$KERNEL" > "$_new"; mv "$_new" "$KERNEL" ;;
    esac
}
now() { sed -n '1,3s/.*=//p' "$KERNEL" | tr '\n' ' '; }

quiet() { "$@" </dev/null >/dev/null 2>&1; }
status() { quiet "$@"; echo "$?"; }
setting() { sed -n "s/^$1='\(.*\)'/\1/p" "$INSTALL_DIR/settings.conf"; }
together() {
    local _c
    for _c in "$@"; do ( quiet load_settings; quiet load_instances; quiet eval "$_c" ) & done
    wait
}

echo "Firewall, instances and tuning, round 3"
PROXY_PORT=443 PROXY_DOMAIN=example.com
quiet save_settings

# ── Bans (Snet2, Snet8, Sdata5) ──────────────────────────────
quiet ban_ip 198.51.100.77
# What a power cut left in the list of an older version
printf '\0\0\0\0' >> "$BANLIST_FILE"
quiet ban_ip 198.51.100.78
check "a ban after a damaged end of the list is a line of its own" "198.51.100.77 198.51.100.78 " "$(tr '\n\000' ' x' < "$BANLIST_FILE")"
printf '198.51.100.79' >> "$BANLIST_FILE"; quiet ban_ip 198.51.100.80
check "also after a last line without an end" 4 "$(grep -c '^198[0-9.]*$' "$BANLIST_FILE")"
( _replace_file_checked() { return 1; }; status ban_ip 198.51.100.81 > "$TEST_ROOT/rc" )
check "a ban that cannot be written is not reported as done" 1 "$(cat "$TEST_ROOT/rc")"
( dd() { [[ "$*" != *fsync* ]] || ! grep -c 198.51.100.82 "$BANLIST_FILE" >/dev/null || touch "$TEST_ROOT/synced"; command dd "$@"; }; quiet ban_ip 198.51.100.82 )
check "the list is flushed to the disk again when it has its name" yes "$([ -e "$TEST_ROOT/synced" ] && echo yes)"

printf '%s\n' 198.51.100.77 2001:db8::1/64 > "$BANLIST_FILE"
cat > "$RULES" <<'R'
INPUT -s 198.51.100.7/32 -m comment --comment mtproxymax-ban -j DROP
INPUT -s 198.51.100.77/32 -m comment --comment mtproxymax-ban -j DROP
INPUT -s 203.0.113.0/24 -m comment --comment mtproxymax-ban -j DROP
INPUT -s 203.0.113.9/32 -m comment --comment admin -j DROP
R
printf '%s\n' 'INPUT -s 2001:db8::/64 -m comment --comment mtproxymax-ban -j DROP' 'INPUT -s 2001:db8:1::7/128 -m comment --comment mtproxymax-ban -j DROP' > "$RULES6"
quiet bans_reapply
check "a saved rule of an address that is not banned goes away" "198.51.100.77/32 203.0.113.9/32 " "$(awk '{ print $3 }' "$RULES" | tr '\n' ' ')"
check "for IPv6 as well" "0 1" "$(grep -c '2001:db8:1::7' "$RULES6") $(grep -c '2001:db8::/64' "$RULES6")"
rm -f "$BANLIST_FILE"; quiet bans_reapply
check "without a list nothing is banned" "203.0.113.9/32" "$(awk '{ print $3 }' "$RULES")"
: > "$RULES"; : > "$RULES6"

# ── Extra instances and the speed limit (Snet1, Snet4) ───────
_wait_proxy_healthy() { return 0; }
limited() { grep mtproxymax_speed "$RULES" | grep -oE '(sport|dport) [0-9]+' | sort | tr '\n' ' '; }
quiet speed_limit_set global 8000 4000
quiet instance_add 7443
check "the global speed limit covers a new port at once" "dport 443 dport 7443 sport 443 sport 7443 " "$(limited)"
quiet instance_remove 7443
check "and lets go of a removed one" "dport 443 sport 443 " "$(limited)"
quiet speed_limit_remove global

# The engine takes its metrics port only when it is up
eval "_real_$(declare -f _launch_instance_container)"
_launch_instance_container() { sleep 0.5; _real__launch_instance_container "$@"; }
together "instance_add 5001" "instance_add 5002" "instance_add 5003"
check "three ports added together are all there" "5001 5002 5003 " "$(grep -v '^#' "$INSTANCES_FILE" | cut -d'|' -f1 | sort | tr '\n' ' ')"
check "each with a metrics port of its own" 3 "$(grep -v '^#' "$INSTANCES_FILE" | cut -d'|' -f2 | sort -u | grep -c .)"
together "instance_remove 5001" "instance_remove 5002" "instance_remove 5003"
check "three ports removed together are all gone" 0 "$(grep -vc '^#' "$INSTANCES_FILE")"

# ── Ports that lead to the proxy (Snet3) ─────────────────────
load_settings; PORT_POOL_PORTS=8443 PORT_HOP_RANGES=8000:8100; quiet save_settings
check "an instance on a port of the pool is refused" 1 "$(status instance_add 8443)"
check "an instance in a port-hop range is refused" 1 "$(status instance_add 8001)"
check "a port next to the range is fine" 0 "$(status instance_add 8101)"
portal_generate() { :; }; webui_ensure_token() { :; }
_web_service_start() { :; }; _web_server_wait() { return 0; }; _web_server_kill() { :; }; _server_address() { echo 203.0.113.1; }
_web_bind_check() { return 0; }; portal_is_running() { return 1; }; webui_is_running() { return 1; }
if command -v python3 >/dev/null 2>&1; then
    check "the portal does not start inside the range" 1 "$(status portal_serve 8080)"
    check "and the range is named" 1 "$(portal_serve 8080 2>&1 | grep -c '8000:8100: ')"
    check "and nothing is saved" false "$(setting PORTAL_ENABLED)"
    check "only for this server it does" 0 "$(status portal_serve 8080 --bind 127.0.0.1)"
    check "a public Web UI does not start inside the range" 1 "$(status webui_start --port 8050 --bind 0.0.0.0)"
    check "one for this server does" 0 "$(status webui_start --port 8050)"
fi
check "the speed limit still knows such a port" redirect "$(_speed_port_kind 8050)"

# ── Boosters at the same time (Snet5) ────────────────────────
eval "_real_$(declare -f save_settings)"
save_settings() { sleep 0.1; _real_save_settings "$@"; }
eval "_real$(declare -f _replace_file_checked)"
_replace_file_checked() { sleep 0.05; _real_replace_file_checked "$@"; }
cp "$KERNEL" "$KERNEL.before"
together "run_tcp_clean on" "run_socket_boost on" "run_tcp_fastpath on"
check "boosters switched on together all have their file" 3 "$(ls "$_TUNING_DIR" | grep -c mtproxymax)"
together "run_tcp_clean off" "run_socket_boost off" "run_tcp_fastpath off"
check "switched off together they leave no file" "" "$(ls "$_TUNING_DIR")"
check "and the kernel as it was" "" "$(diff "$KERNEL.before" "$KERNEL")"
unset -f save_settings _replace_file_checked
eval "$(declare -f _real_save_settings | sed '1s/_real_//')"
eval "$(declare -f _real_replace_file_checked | sed '1s/_real//')"

# ── Heal (Snet6) ─────────────────────────────────────────────
telegram_service_running() { return 0; }; start_proxy_container() { :; }; sync() { :; }; free() { echo "Mem: 1 1 500"; }
load_settings
quiet run_auto_heal on; quiet run_heal auto; quiet run_heal auto
check "heal changes the kernel values" "1 15 262144 " "$(now)"
quiet run_auto_heal off
check "auto-heal off puts them back" "2 60 65536 " "$(now)"
quiet run_heal auto
check "a sweep that started before auto-heal off changes nothing" "2 60 65536 " "$(now)"
kernel 1 15 262144
check "auto-heal off tells about values that an older version did not note" 1 "$(run_auto_heal off 2>&1 | grep -c 'until a reboot: net.ipv4.tcp_tw_reuse=1 net.ipv4.tcp_fin_timeout=15 net.netfilter.nf_conntrack_max=262144')"
kernel 0 10 400000; quiet run_heal
check "stricter values of the admin stay" "0 10 400000 " "$(now)"
KVER=3.10.0-1160.el7; quiet run_heal; KVER=""
check "on an old kernel, 0 is only the default" "1 10 400000 " "$(now)"
quiet run_auto_heal off; kernel 2 42 65536
check "heal says how to get the old values back" 1 "$(run_heal 2>&1 | grep -c 'auto-heal off')"
quiet run_tcp_clean on; quiet run_auto_heal off
check "a value that a booster uses stays" "2 15 65536 " "$(now)"
quiet run_tcp_clean off
check "and the booster puts back the one of the admin" "2 42 65536 " "$(now)"
quiet run_heal; quiet sysctl -w net.ipv4.tcp_fin_timeout=30; quiet run_auto_heal off
check "a value that the admin changed after heal stays" "2 30 65536 " "$(now)"
kernel 2 60 65536; quiet run_heal; quiet sysctl -w net.netfilter.nf_conntrack_count=100000; quiet run_auto_heal off
check "the conntrack limit never goes below what is in use" "2 60 262144 " "$(now)"
kernel 2 60 65536; quiet run_heal; sed -i 's/^boot=.*/boot=another/' "$_HOST_STATE_DIR/sysctl-heal.conf"; kernel 2 15 65536; quiet run_auto_heal off
check "notes from before a reboot are not used" "2 15 65536 " "$(now)"

# ── What a WEB restore leaves (Scli5) ────────────────────────
web_archive() { # makes $TEST_ROOT/web.tgz with settings of a server that blocks aa
    local d="$TEST_ROOT/arch"; mkdir -p "$d/web_state"; : > "$d/web_state/config.toml"
    sed "s/^BLOCKLIST_COUNTRIES=.*/BLOCKLIST_COUNTRIES='aa'/" "$SETTINGS_FILE" > "$d/settings.conf"
    tar -czf "$TEST_ROOT/web.tgz" -C "$d" .
}
web_archive
_extract_verified_web_archive() { tar -xzf "$1" -C "$2"; }
_telemt_web_config() { :; }
_apply_web_archive() { echo "lists: $(ls "$GEOBLOCK_CACHE_DIR" 2>/dev/null)" > "$TEST_ROOT/at_start"; cp "$1/settings.conf" "$SETTINGS_FILE"; echo 198.51.100.66 > "$BANLIST_FILE"; }
_ensure_ipset() { :; }
_download_country_cidrs() { mkdir -p "$GEOBLOCK_CACHE_DIR"; echo 192.0.2.0/24 > "$GEOBLOCK_CACHE_DIR/$1.zone"; }
_host_tuning() { echo "$1" > "$TEST_ROOT/tuning"; }
if command -v flock >/dev/null 2>&1; then
    for mode in migrate restore; do
        rm -rf "$GEOBLOCK_CACHE_DIR"; rm -f "$TEST_ROOT/geo"; : > "$RULES"; echo 203.0.113.55 > "$BANLIST_FILE"; quiet bans_reapply
        if [ "$mode" = migrate ]; then quiet migrate_import "$TEST_ROOT/web.tgz"
        else restore_backup "$TEST_ROOT/web.tgz" <<< y >/dev/null 2>&1; fi
        check "$mode: the country list is there before the engine starts" "lists: aa.zone" "$(cat "$TEST_ROOT/at_start")"
        check "$mode: only the bans of the archive are left" "198.51.100.66/32" "$(awk '/-ban/ { print $3 }' "$RULES")"
        [ "$mode" != migrate ] || check "migrate: the country rules are loaded" "geo aa aa.zone" "$(tail -n 1 "$TEST_ROOT/geo" 2>/dev/null)"
    done
fi

# ── SSH shield (Snet7) ───────────────────────────────────────
F2B="$TEST_ROOT/fail2ban"; mkdir -p "$F2B/jail.d" "$_HOST_STATE_DIR"
_SSH_JAIL_FILE="$F2B/jail.d/mtproxymax-ssh.conf" _FAIL2BAN_MARK="$TEST_ROOT/host/fail2ban-installed"
echo "[sshd]" > "$F2B/jail.conf"
F2B_UP="$TEST_ROOT/f2b_up"
systemctl() { case "$1" in disable) command rm -f "$F2B_UP" ;; restart) : > "$F2B_UP" ;; esac; }
fail2ban-client() { [ -e "$F2B_UP" ]; }
# The function names our files by their full path, and nothing of this host may be touched
rm() { local _a; for _a in "$@"; do case "$_a" in
    /etc/fail2ban/jail.d/mtproxymax-ssh.conf) command rm -f "$_SSH_JAIL_FILE" ;;
    /etc/mtproxymax/fail2ban-installed) command rm -f "$_FAIL2BAN_MARK" ;;
    "$TEST_ROOT"/*) command rm -rf "$_a" ;; esac; done; }
_fail2ban_config_sum > "$_FAIL2BAN_MARK" # fail2ban came with the first "on"
mkdir() { local _a; for _a in "$@"; do case "$_a" in "$TEST_ROOT"/*) command mkdir -p "$_a" ;; esac; done; }
up() { [ -e "$F2B_UP" ] && echo running || echo stopped; }
quiet run_ssh_shield on;  check "the shield is on" running "$(up)"
quiet run_ssh_shield off; check "off stops a fail2ban that is ours" stopped "$(up)"
quiet run_ssh_shield on; quiet run_ssh_shield off
check "also the second time" stopped "$(up)"
: > "$F2B_UP" # the admin starts it for himself
quiet run_ssh_shield on; quiet run_ssh_shield off
check "one that the admin uses keeps running" running "$(up)"

echo ""
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
