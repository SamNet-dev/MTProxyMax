#!/bin/bash
# The engine config must always be one that telemt accepts, a change that the engine
# cannot live with must be undone, and the reported state must be the real one.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT" CONFIG_DIR="$TEST_ROOT/mtproxy"
mkdir -p "$CONFIG_DIR" "$TEST_ROOT/relay_stats" "$TEST_ROOT/backups"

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

ENGINE="" # what the stub engine answers to a config check; empty means fine
INSPECT="" RUNNING=false
docker() {
    case "$1" in
        exec) [ -z "$ENGINE" ] || { printf '%s\n' "$ENGINE"; return 1; } ;;
        inspect) [ -n "$INSPECT" ] && echo "$INSPECT" ;;
    esac
}
check_root() { :; }
curl() { return 1; }
is_proxy_running() { [ "$RUNNING" = true ]; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
sync_domain_cert_len() { :; }
get_public_ip() { echo 203.0.113.1; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
CFG="$CONFIG_DIR/config.toml"
KEY=11111111111111111111111111111111

echo "Engine config, settings changes and state"

# ── Limits and dates ─────────────────────────────────────────
limit() { _valid_uint_limit "$@" && echo "$_VALID_VALUE" || echo bad; }
expiry() { _valid_expiry "$1" && echo "$_VALID_VALUE" || echo bad; }
check "leading zeros are removed" 7 "$(limit 007)"
check "zero stays zero" 0 "$(limit 000)"
check "a number above the maximum is refused" bad "$(limit 1000001)"
check "a number that overflows is refused" bad "$(limit 99999999999999999999 9223372036854775807)"
check "a negative number is refused" bad "$(limit -5)"
check "a date gets the end of its day" "2030-02-28T23:59:59Z" "$(expiry 2030-02-28)"
check "29 February exists in a leap year" "2028-02-29T23:59:59Z" "$(expiry 2028-02-29)"
check "29 February does not exist in other years" bad "$(expiry 2030-02-29)"
check "month 13 does not exist" bad "$(expiry 2030-13-01)"
check "a time with an offset is accepted" "2030-01-01T10:00:00+02:00" "$(expiry 2030-01-01T10:00:00+02:00)"
check "hour 25 does not exist" bad "$(expiry 2030-01-01T25:00:00Z)"
check "never means no expiry" 0 "$(expiry never)"

# ── Bad values that are already in the file ──────────────────
save_settings
cat > "$SECRETS_FILE" <<EOF
zeros|$KEY|1700000000|true|0010|007|0100|0||
huge|${KEY/1/2}|1700000000|true|0|0|99999999999999999999|0||
nodate|${KEY/1/3}|1700000000|true|0|0|0|2030-02-31||
short|${KEY/1/4}|1700000000|true|0|0|0|2030-02-01||
EOF
QUOTA_ENFORCEMENT_MODE=engine; save_settings
load_secrets; quiet generate_telemt_config
check "leading zeros do not reach the engine" "zeros = 10 zeros = 7 zeros = 100" "$(echo $(grep '^zeros = [0-9]' "$CFG"))"
check "a quota above the engine's maximum becomes the maximum" "huge = 9223372036854775807" "$(grep '^huge = 9' "$CFG")"
check "a user with an impossible date is off" 0 "$(grep -c '^nodate' "$CFG")"
check "a date without a time gets one" 'short = "2030-02-01T23:59:59Z"' "$(grep '^short = "2030' "$CFG")"
quiet secret_toggle nodate enable
check "a user with an impossible date cannot be enabled" false "$(load_secrets; echo "${SECRETS_ENABLED[2]}")"
quiet secret_set_limits zeros 1 1 0 2030-02-31
check "an impossible date is refused" 0 "$(grep -c '^zeros.*2030-02-31' "$SECRETS_FILE")"

# ── The engine API and ignored keys ──────────────────────────
check "the engine API is off" "enabled = false" "$(grep -A1 '^\[server.api\]' "$CFG" | tail -n 1)"
check "keys that the engine ignores are gone" 0 "$(grep -c 'stats_listen' "$CFG")"

# ── No enabled user ──────────────────────────────────────────
echo "last|$KEY|1700000000|true|0|0|0|0||" > "$SECRETS_FILE"; load_secrets; quiet generate_telemt_config
SECRETS_ENABLED[0]=false; quiet save_secrets; quiet generate_telemt_config
check "the key of the last user is gone" 0 "$(grep -c "$KEY" "$CFG")"
check "one user that nobody knows keeps the config valid" 1 "$(sed -n '/^\[access.users\]/,/^$/p' "$CFG" | grep -c ' = "[0-9a-f]\{32\}"$')"
check "that user is in no link list" 0 "$(grep '^show = ' "$CFG" | grep -c no-users)"
check "that user is not in the user list" 0 "$(grep -c no-users "$SECRETS_FILE")"
curl() { printf 'telemt_user_unique_ips_current{user="%s"} 0\ntelemt_x 1\n' "$_PLACEHOLDER_USER"; }
_METRICS_CACHE="" _METRICS_CACHE_AGE=0
check "that user is not in the metrics" 0 "$(_fetch_metrics | grep -c no-users)"
curl() { return 1; }

# ── The config comes from the disk, and a refused one is not used ─
echo "disk|$KEY|1700000000|true|0|0|0|0||" > "$SECRETS_FILE"
quiet generate_telemt_config
check "an old process cannot publish its old user list" 1 "$(grep -c '^disk = ' "$CFG")"
cp "$CFG" "$TEST_ROOT/good.toml"; inode=$(ls -i "$CFG" | awk '{print $1}')
echo "next|${KEY/1/5}|1700000000|true|0|0|0|0||" >> "$SECRETS_FILE"; load_secrets
ENGINE='[telemt] healthcheck failed: config load failed: Config error: TOML parse error at line 64, column 10
   |
64 | next = "51111111111111111111111111111111"'
out=$(generate_telemt_config 2>&1); rc=$?
check "a config that the engine refuses is an error" 1 "$rc"
check "the message has the reason" 1 "$(printf '%s\n' "$out" | grep -c 'TOML parse error at line 64')"
check "the message has no key" 0 "$(printf '%s\n' "$out" | grep -c '5111')"
check "the config in use is not touched" yes "$(cmp -s "$CFG" "$TEST_ROOT/good.toml" && echo yes)"
ENGINE='Error response from daemon: container is restarting'
quiet generate_telemt_config
check "an engine that cannot answer does not block a config" 1 "$(grep -c '^next = ' "$CFG")"
sed '/^next/d' "$SECRETS_FILE" > "$TEST_ROOT/s" && cp "$TEST_ROOT/s" "$SECRETS_FILE"
ENGINE='[telemt] healthcheck failed: config load failed: Config error: No such file or directory (os error 2)'
quiet generate_telemt_config
check "an engine that cannot see the file does not block a config" 0 "$(grep -c '^next = ' "$CFG")"
check "the config file stays the same file" "$inode" "$(ls -i "$CFG" | awk '{print $1}')"
ENGINE=""

# ── Settings that need a restart ─────────────────────────────
RUNNING=true RESTART_RC=0
restart_proxy_container() { echo x >> "$TEST_ROOT/restarts"; return "$RESTART_RC"; }
restarts() { cat "$TEST_ROOT/restarts" 2>/dev/null | grep -c x; }
reload_proxy_config() { :; }
load_settings; quiet generate_telemt_config
engine_settings_begin; MASKING_PORT=8443; quiet apply_engine_settings done; rc=$?
check "a setting that is read at start restarts the engine" "0 1" "$rc $(restarts)"
check "that setting is saved" 1 "$(grep -c "^MASKING_PORT='8443'" "$SETTINGS_FILE")"
rm -f "$TEST_ROOT/restarts"
engine_settings_begin; TELEGRAM_INTERVAL=5; quiet apply_engine_settings done
check "other settings do not restart the engine" 0 "$(restarts)"
RESTART_RC=1
engine_settings_begin; MASKING_PORT=9443; out=$(apply_engine_settings done 2>&1); rc=$?
check "a change that breaks the engine is an error" 1 "$rc"
check "a change that breaks the engine is undone" 1 "$(grep -c "^MASKING_PORT='8443'" "$SETTINGS_FILE")"
check "a change that breaks the engine is not called done" 0 "$(printf '%s\n' "$out" | grep -c 'done$')"

# ── State ────────────────────────────────────────────────────
OPEN=true
_pid_listens_on() { [ "$OPEN" = true ]; }
INSPECT="running 0 42"; check "running with an open port" running "$(proxy_state)"
OPEN=false; check "running without its port" starting "$(proxy_state)"
INSPECT="running 3 42"; check "between two crashes" restarting "$(proxy_state)"
INSPECT="restarting 3 0"; check "waiting for the next try" restarting "$(proxy_state)"
INSPECT="exited 0 0"; check "stopped" stopped "$(proxy_state)"
INSPECT=""; check "no container" stopped "$(proxy_state)"

# ── Ports of an imported WEB config ──────────────────────────
PROXY_PORT=443
check "a normal config opens the proxy port" 443 "$(_primary_ports)"
printf '[server]\nport = 443\n\n[[server.listeners]]\nip = "127.0.0.1"\nport = 18080\n\n[web]\nenabled = true\n' > "$CFG"
check "a WEB config opens its own ports" 18080 "$(_primary_ports)"
printf '[server]\nlisteners = [\n    { ip = "0.0.0.0", port = 443 },\n    { ip = "127.0.0.1", port = 18080 },\n]\n' > "$CFG"
check "also when they are written in one table" "443 18080" "$(echo $(_primary_ports))"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failures"
[ "$TESTS_FAILED" -eq 0 ]
