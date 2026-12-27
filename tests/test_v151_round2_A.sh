#!/bin/bash
# Second fix round, life cycle: firewall rules stay when nothing restarts, a restore removes
# instances that the backup does not have, a start works without the registry, metrics ports
# of other programs are skipped, and a bind address of another server is not taken over.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
trap 'rm -rf "$TEST_ROOT"' EXIT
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

LOG="$TEST_ROOT/commands.log" RULES="$TEST_ROOT/rules" IMAGES="" CONTAINERS="" RUNNING=true RESTART_RC=0 PULL_RC=1 BUILD_RC=1
logged() { grep -c -- "$1" "$LOG"; }
check_root() { :; }
docker() {
    echo "docker $*" >> "$LOG"
    case "$1" in
        ps) printf '%s\n' "$CONTAINERS" ;;
        image) [[ " $IMAGES " == *" $3 "* ]] ;;
        pull) return "$PULL_RC" ;;
        build) return "$BUILD_RC" ;;
        inspect) [ "$2" != -f ] && return 1; echo "$CONFIG_DIR" ;;
    esac
}
# The geo-block and ban rules as words in a file
geoblock_remove_all() { grep -v '^geo' "$RULES" > "$RULES.new"; mv "$RULES.new" "$RULES"; }
geoblock_reapply_all() { geoblock_remove_all; [ -z "$BLOCKLIST_COUNTRIES" ] || echo "geo $PROXY_PORT" >> "$RULES"; }
_ipt_delete_by_comment() { [ "$1" != mtproxymax-ban ] || { grep -v '^ban' "$RULES" > "$RULES.new"; mv "$RULES.new" "$RULES"; }; }
bans_reapply() { [ ! -f "$BANLIST_FILE" ] || sed 's/^/ban /' "$BANLIST_FILE" >> "$RULES"; }
rules() { sort "$RULES" | tr '\n' ' '; }
ipset() { :; }
iptables() { return 1; }
ip() { [ "$*" != "-4 addr show" ] || echo "    inet 192.0.2.1/24 scope global eth0"; }
is_proxy_running() { [ "$RUNNING" = true ]; }
apply_engine_settings() { save_settings; }
engine_settings_begin() { :; }
restart_proxy_container() { echo restart >> "$LOG"; return "$RESTART_RC"; }
reload_proxy_config() { :; }
_fetch_missing_geo_lists() { :; }
_host_tuning() { :; }
_port_blocked() { return 1; }
_port_listening() { [[ " ${LISTENING:-} " == *" $1 "* ]]; }
generate_telemt_config() { :; }

reset_state() {
    rm -rf "$INSTALL_DIR"
    mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
    : > "$LOG"; : > "$RULES"
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "$@" > "$SETTINGS_FILE"
    printf 'alice|%s|1|true|0|0|0|0||\n' 0123456789abcdef0123456789abcdef > "$SECRETS_FILE"
    BLOCKLIST_COUNTRIES="" PROXY_BIND_IPV4="" PROXY_BIND_IPV6="" RUNNING=true RESTART_RC=0 CONTAINERS=""
    load_settings; load_secrets; load_upstreams; load_instances
}

echo "Life cycle, second round"

# ── Geo-blocking and the port (RA1) ──────────────────────────
reset_state "BLOCKLIST_COUNTRIES='ir'"; geoblock_reapply_all
cli_main port 443 >/dev/null 2>&1
check "the same port again keeps geo-blocking" "0 geo 443 " "$? $(rules)"
RUNNING=false; cli_main port 8443 >/dev/null 2>&1
check "a new port of a stopped proxy moves the rules" "0 geo 8443 " "$? $(rules)"
apply_engine_settings() { return 1; }
RUNNING=true; cli_main port 9443 >/dev/null 2>&1
check "a refused port keeps the rules of the old one" "1 geo 8443 " "$? $(rules)"
apply_engine_settings() { save_settings; }

# The restored state was not accepted: the old engine still serves, so it stays protected
reset_state "BLOCKLIST_COUNTRIES='ir'"; echo 198.51.100.2 > "$BANLIST_FILE"
geoblock_reapply_all; RESTART_RC=3; sed -i.bak "s/'443'/'7777'/" "$SETTINGS_FILE"
_activate_restored_state >/dev/null 2>&1
check "a refused restart keeps bans and geo-blocking" "1 ban 198.51.100.2 geo 443 " "$? $(rules)"

# ── Instances that a restored backup does not have (RA2) ─────
reset_state
create_backup >/dev/null 2>&1; backup=$(ls "$BACKUP_DIR"/mtproxymax-[0-9]*.tar.gz)
add_instance() { echo '8444|9092|true|x' > "$INSTANCES_FILE"; : > "$CONFIG_DIR/config-8444.toml"; CONTAINERS=$'mtproxymax\nmtproxymax-8444'; }
add_instance
echo y | restore_backup "$backup" >/dev/null 2>&1
check "restore removes a later instance at once" "0 1 0" \
    "$? $(logged '^docker rm -f mtproxymax-8444') $(ls "$CONFIG_DIR" | grep -c config-8444)"
: > "$LOG"; add_instance; rm -rf "$BACKUP_DIR"; create_backup >/dev/null 2>&1
echo y | restore_backup "$(ls "$BACKUP_DIR"/mtproxymax-[0-9]*.tar.gz)" >/dev/null 2>&1
check "restore keeps an instance that the backup has" 0 "$(logged '^docker rm -f mtproxymax-8444')"
: > "$LOG"; rm -f "$INSTANCES_FILE"; _start_all_instances >/dev/null 2>&1
check "a start leaves an instance alone that is just being added" 0 "$(logged '^docker rm')"
touch -t 202001010000 "$CONFIG_DIR/config-8444.toml"; _start_all_instances >/dev/null 2>&1
check "a start removes an old one without an instance list" 1 "$(logged '^docker rm -f mtproxymax-8444')"

# ── The new engine cannot be downloaded (RA3) ────────────────
reset_state
have="${DOCKER_IMAGE_BASE}:3.5.17-0000000" pin="${DOCKER_IMAGE_BASE}:3.5.17-1111111"
TELEMT_MIN_VERSION=3.5.17 TELEMT_COMMIT=1111111
engine() { : > "$LOG"; echo "$1" > "$INSTALL_DIR/.telemt_version"; _prepare_proxy_start >/dev/null 2>&1; }
IMAGES="$have"; engine 3.5.17-0000000
check "a start uses the installed engine, without building" "0 1 0 $have" \
    "$? $(logged '^docker pull') $(logged '^docker build') $(get_docker_image)"
PULL_RC=0; engine 3.5.17-0000000
check "a start takes the new engine when it can" "0 $pin" "$? $(get_docker_image)"
PULL_RC=1 IMAGES="$have $pin"; engine 3.5.17-0000000
check "an engine that an update took back stays" "0 0 $have" "$? $(logged '^docker pull') $(get_docker_image)"
IMAGES="${DOCKER_IMAGE_BASE}:3.6.0-2222222"; engine 3.6.0-2222222
check "a newer engine is not replaced at a start" "0 0" "$? $(logged '^docker pull')"
IMAGES=""; engine 3.5.17-0000000
check "without any engine it is built" "1 1" "$? $(logged '^docker build')"

# ── Metrics port of an instance (RA4) ────────────────────────
reset_state; PROXY_METRICS_PORT=9090
check "a port of another program is skipped" 9093 "$(LISTENING=9092 _next_free_metrics_port 8500)"
check "the instance's own port is skipped" 9093 "$(_next_free_metrics_port 9092)"
check "a normal instance gets the same port as before" 9092 "$(_next_free_metrics_port 8500)"

# ── A bind address of another server (RA5) ───────────────────
binds() { (. "$SETTINGS_FILE"; echo "$PROXY_BIND_IPV4 $PROXY_BIND_IPV6"); }
reset_state "PROXY_BIND_IPV4='203.0.113.5'" "PROXY_BIND_IPV6='2001:db8::5'"
migrate_export "$TEST_ROOT/other.tgz" >/dev/null 2>&1
reset_state
out=$(migrate_import "$TEST_ROOT/other.tgz" 2>&1); rc=$?
check "import does not take a foreign bind address" "0 0.0.0.0 ::" "$rc $(binds)"
check "import says so" 1 "$(printf '%s' "$out" | grep -c '203.0.113.5 and 2001:db8::5')"
reset_state; echo y | restore_backup "$TEST_ROOT/other.tgz" >/dev/null 2>&1
check "restore does not take it either" "0 0.0.0.0 ::" "$? $(binds)"
reset_state "PROXY_BIND_IPV4='192.0.2.1'" "PROXY_BIND_IPV6='::1'"; migrate_export "$TEST_ROOT/own.tgz" >/dev/null 2>&1
migrate_import "$TEST_ROOT/own.tgz" >/dev/null 2>&1
check "an address of this server stays" "192.0.2.1 ::1" "$(binds)"

printf '\n%s tests, %s failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
