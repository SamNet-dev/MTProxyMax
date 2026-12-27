#!/bin/bash
# Round 4: overviews and success messages that tell what is really so (cover shield, QoS,
# Docker down, failed saves and exports, batches), and guards that no other test looked at.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${T:?}"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups" "$CONFIG_DIR"
SCRIPT="${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
trap 'rm -rf "${T:?}"' EXIT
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$(tail -c 300 <<< "$3")" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$(tail -c 300 <<< "$3")" ;; *) check "$1" no no ;; esac; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }

DOCKER=up STATE=running SERVICE=0
check_root() { :; }
docker() { echo "$*" >> "$T/docker"; case "$1" in info) [ "$DOCKER" = up ] ;; *) return 1 ;; esac; }
is_proxy_running() { [ "$STATE" = running ]; }
proxy_state() { echo "$STATE"; }
curl() { echo "${*: -1}" >> "$T/curl"; }
openssl() { [ "$1" = s_client ] || { command openssl "$@"; return; }; cat >/dev/null; echo "$*" >> "$T/openssl"; echo CONNECTED; }
timeout() { shift; "$@"; }
get_public_ip() { echo 203.0.113.1; }
detect_init_system() { echo systemd; }
telegram_service_running() { return "$SERVICE"; }
is_port_available() { [ "$STATE" != running ]; }
_port_listening() { [ "$STATE" = running ]; }
_firewall_rule_live() { return 0; }
flush_traffic_to_disk() { :; }
clear_screen() { :; }
press_any_key() { :; }
sleep() { :; }
K=0123456789abcdef0123456789abcdef
users() {
    local l
    : > "$SECRETS_FILE"
    for l in "$@"; do printf '%s|%s|1700000000|%s|0|0|0|0||\n' "${l%:off}" "$K" "$([[ "$l" = *:off ]] && echo false || echo true)" >> "$SECRETS_FILE"; done
    load_secrets
}
names() { cut -d'|' -f1 "$SECRETS_FILE" | grep -v '^#' | tr '\n' ' '; }
# Defaults, then the given lines
settings() {
    printf "%s\n" "PROXY_PORT='443'" "PROXY_DOMAIN='cover.example'" "MASKING_ENABLED='true'" "MASKING_HOST=''" "CUSTOM_IP=''" \
        "UNKNOWN_SNI_ACTION='mask'" "COVER_SHIELD_ENABLED='false'" "COVER_PREV_MASK=''" "QOS_LIMIT_MBPS='0'" "QOS_UNIT='mbit'" \
        "TELEGRAM_ENABLED='false'" "TELEGRAM_BOT_TOKEN=''" "TELEGRAM_CHAT_ID=''" "$@" > "$SETTINGS_FILE"
    load_settings
}
saved() { sed -n "s/^$1='\(.*\)'\$/\1/p" "$SETTINGS_FILE"; }
# A command as the CLI runs it: with errexit and without input. Output in $OUT, status in $RC
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g'; exit "${PIPESTATUS[0]}"); RC=$?; }
engine() { quiet load_settings; quiet _render_telemt_config "$T/engine.toml"; sed -n "s/^$1 = //p" "$T/engine.toml" | tr -d '"'; }
# The real one drops input that is already there
eval "$(declare -f read_choice | sed '/read -rn 256/d')"
menu() { OUT=$(printf "$2" | "$1" 2>&1 | sed 's/\x1b\[[0-9;]*m//g'); load_settings; load_secrets; }

settings; users ann
reload_real=$(declare -f reload_proxy_config)
reload_proxy_config() { echo reload >> "$T/reloads"; }

echo "Cover shield"
STATE=stopped
cli cover-shield on
cli sni-policy drop
check "sni-policy drop works" 0 "$RC"
has "and says that the cover shield still masks" "'drop' applies after: mtproxymax cover-shield off" "$OUT"
check "because the engine does" mask "$(engine unknown_sni_action)"
cli sni-policy; has "sni-policy shows what the engine does" "policy: mask" "$OUT"
cli info; has "info too" "SNI policy:   mask" "$OUT"
menu show_security_menu '0\n'; has "the security menu too" "Unknown SNI Policy: Mask" "$OUT"
cli cover-shield off
check "without the shield the choice applies" drop "$(engine unknown_sni_action)"
cli info; has "info says drop then" "SNI policy:   drop" "$OUT"
quiet run_cover_shield on
cli stealth ultra
hasnt "stealth ultra claims no drop under the shield" "Unknown SNI: drop" "$OUT"
cli stealth normal; cli cover-shield off
check "a later choice of mask counts as well" mask "$(engine unknown_sni_action)"
cli sni-policy drop; quiet run_cover_shield on; cli cover-shield off
check "without a new choice the old one comes back" drop "$(engine unknown_sni_action)"
cli sni-policy drop; hasnt "no note without the shield" "cover" "$OUT"

settings; quiet run_cover_shield on
menu show_settings_menu '5\ny\n'
has "masking cannot be turned off under the shield" "needs traffic masking" "$OUT"
check "so the links stay right" "true ee" "$(saved MASKING_ENABLED) $(build_faketls_secret "$K" | cut -c1-2)"
settings "MASKING_ENABLED='false'"
quiet run_cover_shield on; load_settings
check "the shield turns masking on, so links and engine agree" "ee false" "$(build_faketls_secret "$K" | cut -c1-2) $(engine secure)"
cli cover-shield off; load_settings
check "and puts it back" "dd true" "$(build_faketls_secret "$K" | cut -c1-2) $(engine secure)"
hasnt "without claiming that probes are forwarded" "Probes are forwarded" "$OUT"
settings "MASKING_ENABLED='false'" "COVER_SHIELD_ENABLED='true'"
cli info; has "info shows masking under the shield" "Masking:      true" "$OUT"

echo "Overviews"
STATE=running
: > "$CONFIG_DIR/config.toml"
settings "QOS_LIMIT_MBPS='20'"
cli info; has "info shows the limit per IP" "QoS shaping:  20 Mbps per IP" "$OUT"
settings
cli info; has "info without limits" "QoS shaping:  disabled" "$OUT"
cli doctor; check "doctor: a healthy server" 0 "$RC"
SERVICE=1; cli doctor; SERVICE=0
check "doctor fails without the background service" 1 "$RC"
has "and says what that means" "quotas and expiry are not enforced" "$OUT"
DOCKER=down STATE=stopped
for c in health doctor; do
    cli "$c"
    has "$c says that Docker is down" "Docker is not running. Start it with: systemctl start docker" "$OUT"
    check "$c fails" 1 "$RC"
done
cli verify; has "verify notices it" "✗ Docker running" "$OUT"
: > "$T/docker"
cli start
has "start says that Docker is down" "Docker is not running" "$OUT"
check "and neither downloads nor compiles" "1 0" "$RC $(grep -cE '^(pull|build) ' "$T/docker")"
DOCKER=up STATE=running

echo "verify with a domain pool"
settings "PROXY_DOMAIN='one.example,two.example'"
: > "$T/curl"
cli verify
check "verify passes" 0 "$RC"
check "each domain is asked by itself" "https://one.example https://two.example " "$(grep 'example' "$T/curl" | tr '\n' ' ')"
check "the handshake uses one name" 1 "$(grep -c -- '-servername one.example$' "$T/openssl")"

echo "Batches and arguments"
settings; users ann bob
cli secret add-batch ann; check "all users of an add-batch failed" 1 "$RC"
hasnt "no green check" "[✓] Batch" "$OUT"
cli secret add-batch ann cid; check "one of two failed" "1 ann bob cid " "$RC $(names)"
cli secret add-batch dan; check "none failed" 0 "$RC"
cli secret remove-batch x y; check "all users of a remove-batch failed" 1 "$RC"
cli secret remove-batch cid dan; check "none failed" "0 ann bob " "$RC $(names)"
cli secret quota-reset ann 5
cli secret quota-reset ann
check "quota-reset without a day changes nothing" "1 5" "$RC $(secret_get_quota_reset_day ann)"
has "it shows usage and setting" "(now: 5)" "$OUT"
cli secret quota-reset ann off; check "off deletes it" "0 " "$RC $(secret_get_quota_reset_day ann)"
cli secret add eve --template; has "--template without a name" "Usage:" "$OUT"
check "is an error" "1 ann bob " "$RC $(names)"

echo "Menus: failed saves and exports"
exports="$INSTALL_DIR/exports"
menu show_secrets_menu 'i\n1\ni\n3\n'
check "exports work" "2 2" "$(grep -c Exported <<< "$OUT") $(grep -l "$K" "$exports"/* | grep -c .)"
before=$(cat "$exports"/*)
(
    _write_file_checked() { return 1; }
    menu show_secrets_menu 'i\n1\ni\n3\n'; printf '%s\n' "$OUT" > "$T/out"
)
check "a failed export says so" "0 2" "$(grep -c '✓' "$T/out") $(grep -c 'Nothing was exported' "$T/out")"
check "and keeps the older one" "$before" "$(cat "$exports"/*)"
quiet secret_generate_links txt "$T/no-such-dir/x"
check "links can be written" 0 "$?"
if [ -e /dev/full ]; then
    cli secret generate-links txt /dev/full
    check "but a full disk is an error" "1 0" "$RC $(grep -c '✓' <<< "$OUT")"
fi
(
    save_settings() { load_settings; log_error "Settings were not saved."; return 1; }
    menu show_telegram_menu '5\n8\nlab\n'; printf '%s\n' "$OUT" > "$T/out"
    menu show_settings_menu '2\n9.8.7.6\n2\nauto\nA\n30\ny\n'; printf '%s\n' "$OUT" >> "$T/out"
)
check "no success after a failed save" "0 5" "$(grep -c '✓' "$T/out") $(grep -c 'not saved' "$T/out")"
check "no save in the menus goes unchecked" "" "$(sed -n '/^show_security_menu() {/,$p' "$SCRIPT" | grep -nE '^ *save_settings$')"
menu show_telegram_menu '3\n'
hasnt "no links are sent without a bot" "Links sent" "$OUT"
has "the menu says why" "not set up" "$OUT"
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=1
telegram_send_message() { return 1; }
OUT=$(_telegram_send_links 2>&1); RC=$?
check "nor when Telegram does not take them" "1 0" "$RC $(grep -c '✓' <<< "$OUT")"
settings
menu show_settings_menu '1\n\n'
has "Enter keeps the port" "Keeping current port: 443" "$OUT"
hasnt "and is no error" "Invalid" "$OUT"

echo "Guards"
# Counters that cannot be read: nobody comes back
metrics() { [ -s "$T/metrics" ] && cat "$T/metrics"; }
_fetch_metrics() { metrics; }
users ann lim; : > "$INSTALL_DIR/relay_stats/user_traffic"
sed -i.bak 's/^lim|\(.*\)|true|0|0|0|/lim|\1|true|0|0|1000|/' "$SECRETS_FILE"
is_on() { awk -F'|' -v l="$1" '$1 == l { print $4 }' "$SECRETS_FILE"; }
printf 'telemt_user_octets_from_client_total{user="lim"} 5000\ntelemt_user_octets_to_client_total{user="lim"} 0\n' > "$T/metrics"
quiet secret_enforce_limits; check "a user over the quota goes off" false "$(is_on lim)"
: > "$T/metrics"
quiet secret_enforce_limits; check "and stays off while the counters are unreadable" false "$(is_on lim)"
printf 'telemt_user_octets_from_client_total{user="lim"} 10\ntelemt_user_octets_to_client_total{user="lim"} 0\n' > "$T/metrics"
quiet secret_enforce_limits; check "until they say that there is quota left" true "$(is_on lim)"

# The sweep publishes what a command saved but did not send
eval "$reload_real"
(
    STATE=stopped; sync_domain_cert_len() { :; }; backup_autoclean() { :; }; _repair_instances() { :; }
    users ann; quiet generate_telemt_config
    printf 'late|%s|1700000000|true|0|0|0|0||\n' "$K" >> "$SECRETS_FILE"
    quiet cli_main sweep
)
check "the sweep publishes a user that is only in the list" 1 "$(grep -c "^\"*late\"* = " "$CONFIG_DIR/config.toml")"

iptables() { echo "$*" >> "$T/iptables"; case " $* " in *" -C "*) return 1 ;; esac; }
ip6tables() { iptables "$@"; }
: > "$T/iptables"; rm -f "$BANLIST_FILE"
for ip in 198.51.100.7 198.51.100.0/24; do
    OUT=$(SSH_CONNECTION="198.51.100.7 50000 203.0.113.1 22" ban_ip "$ip" 2>&1); RC=$?
    check "$ip is not banned when the admin is there" "1 0" "$RC $(grep -c -- '-I INPUT' "$T/iptables")"
done
SSH_CONNECTION="198.51.100.7 50000 203.0.113.1 22" quiet ban_ip 198.51.100.8
check "another address is" "0 198.51.100.8" "$? $(cat "$BANLIST_FILE")"

: > "$T/iptables"
ipset() { return 1; }
_ipt_delete_by_comment() { :; }
GEOBLOCK_MODE=whitelist BLOCKLIST_COUNTRIES=aa _ensure_default_drop
check "a whitelist without a country list locks nobody out" "1 0" "$? $(grep -c DROP "$T/iptables")"
ipset() { return 0; }
GEOBLOCK_MODE=whitelist BLOCKLIST_COUNTRIES=aa _ensure_default_drop
check "with one it drops the others" "0 1" "$? $(grep -c DROP "$T/iptables")"
unset -f ipset iptables ip6tables

users ann:off bob:off
quiet secret_purge_disabled --force
check "purge never takes the last users" "1 ann bob " "$? $(names)"

# Nothing real may be removed when the guard is missing, so the first step ends the test
OUT=$(
    HOME="$T/no-such-home"
    telegram_remove_service() { echo "WENT ON"; exit 7; }
    printf 'yes\ny\n' | uninstall 2>&1
); RC=$?
check "uninstall stops when the export fails" 1 "$RC"
hasnt "before it removes anything" "WENT ON" "$OUT"
has "and says so" "Nothing was removed" "$OUT"

settings; users ann
mkdir "$T/a"; cp "$SETTINGS_FILE" "$T/a/"
printf 'evil|%s|1700000000|true|0|0|0|0||\n' "$K" > "$T/elsewhere"
ln -s "$T/elsewhere" "$T/a/secrets.conf"
tar -czf "$T/link.tgz" -C "$T/a" .
quiet migrate_import "$T/link.tgz"
check "migrate import follows no link" "ann " "$(names)"

echo
echo "Tests: ${TESTS_RUN}, failed: ${TESTS_FAILED}"
[ "$TESTS_FAILED" -eq 0 ]
