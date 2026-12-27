#!/bin/bash
# The protections that users rely on, checked in the real functions: blocked addresses,
# private ports, links, new keys, quotas, and honest results of start, verify and health.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
DAEMON=""
trap '[ -z "$DAEMON" ] || kill "$DAEMON" 2>/dev/null; rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"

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

LOG="$TEST_ROOT/commands.log"
: > "$LOG"
# A rule that is looked up (-C) or deleted (-D) is never there, and no chain exists (-S)
no_rule() { case " $* " in *" -C "* | *" -D "* | *" -S "*) return 0 ;; *) return 1 ;; esac; }
iptables() { no_rule "$@" && return 1; echo "iptables $*" >> "$LOG"; }
ip6tables() { no_rule "$@" && return 1; echo "ip6tables $*" >> "$LOG"; }
ipset() { [ "$1" = restore ] && cat >/dev/null; return 0; }
DOCKER_RUN=0
docker() { case "$1" in info) return 0 ;; run) echo "docker run" >> "$LOG"; return "$DOCKER_RUN" ;; *) return 1 ;; esac; }
curl() { return 1; }
check_root() { :; }
is_proxy_running() { return 1; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
rc() { "$@" </dev/null >/dev/null 2>&1; echo $?; }
logged() { grep -c -- "$1" "$LOG"; }

echo "Protections"

# ── Banned addresses ─────────────────────────────────────────
check "a ban is accepted" 0 "$(rc ban_ip 192.0.2.0/24)"
check "a ban drops the packets" 1 "$(logged '^iptables -I INPUT -s 192.0.2.0/24 -j DROP')"
quiet ban_ip 2001:db8::1
check "an IPv6 ban drops the packets" 1 "$(logged '^ip6tables -I INPUT -s 2001:db8:0:0:0:0:0:1 -j DROP')"
: > "$LOG"; bans_reapply
check "bans come back at start" 2 "$(logged ' -j DROP')"
check "a wrong address is not banned" 1 "$(rc ban_ip 300.1.1.1)"

# ── Blocked countries ────────────────────────────────────────
mkdir -p "$GEOBLOCK_CACHE_DIR"
echo 192.0.2.0/24 > "${GEOBLOCK_CACHE_DIR}/zz.zone"
PROXY_PORT=443 BLOCKLIST_COUNTRIES=zz GEOBLOCK_MODE=blacklist
: > "$LOG"; quiet geoblock_reapply_all
check "a blocked country is dropped" 1 "$(logged '^iptables .*mtpmax_zz .*-j DROP')"
GEOBLOCK_MODE=whitelist
: > "$LOG"; quiet geoblock_reapply_all
check "with an allowed country, everybody outside it is dropped" 1 "$(logged '^iptables .*! --match-set mtpmax_zz src .*default -j DROP')"
check "an allowed country gets no drop rule of its own" 1 "$(logged ' -j DROP')"
GEOBLOCK_MODE=blacklist BLOCKLIST_COUNTRIES=""

# ── Links and keys ───────────────────────────────────────────
KEY=0123456789abcdef0123456789abcdef
PROXY_DOMAIN=example.com
check "a link has the key and the domain" "ee${KEY}6578616d706c652e636f6d" "$(build_faketls_secret "$KEY")"
save_settings
quiet secret_add alice "$KEY"; quiet secret_add bob
check "a new user is in the engine config" 1 "$(grep -c "^alice = \"${KEY}\"" "$CONFIG_DIR/config.toml")"
quiet secret_rotate alice
load_secrets
NEW=$(awk -F'|' '$1 == "alice" { print $2 }' "$SECRETS_FILE")
check "a rotated key is a new key" yes "$([[ "$NEW" =~ ^[0-9a-f]{32}$ ]] && [ "$NEW" != "$KEY" ] && echo yes)"
check "the engine gets the new key" 1 "$(grep -c "^alice = \"${NEW}\"" "$CONFIG_DIR/config.toml")"
check "the old key is gone" 0 "$(cat "$CONFIG_DIR/config.toml" "$SECRETS_FILE" | grep -c "$KEY")"
quiet secret_toggle bob disable
check "a user who is off is not in the engine config" 0 "$(grep -c '^bob = ' "$CONFIG_DIR/config.toml")"
quiet secret_remove bob true
check "a removed user is gone" 0 "$(cat "$CONFIG_DIR/config.toml" "$SECRETS_FILE" | grep -c '^bob')"

# ── The engine config ────────────────────────────────────────
check "metrics are only on this machine" 1 "$(grep -c '^metrics_listen = "127\.0\.0\.1:' "$CONFIG_DIR/config.toml")"
check "metrics are allowed only from this machine" 1 "$(grep -c '^metrics_whitelist = \["127\.0\.0\.1", "::1"\]' "$CONFIG_DIR/config.toml")"
MASKING_ENABLED=true; quiet generate_telemt_config
check "masking is on when it is set" 1 "$(grep -c '^mask = true' "$CONFIG_DIR/config.toml")"
MASKING_ENABLED=false; quiet save_settings; quiet generate_telemt_config
check "masking is off when it is not set" 1 "$(grep -c '^mask = false' "$CONFIG_DIR/config.toml")"
MASKING_ENABLED=true; quiet save_settings

# ── Start tells the truth ────────────────────────────────────
_port_blocked() { return 1; }
get_docker_image() { echo image; }
apply_host_state() { :; }
_explain_unhealthy() { :; }
_startup_warnings() { :; }
telegram_notify_proxy_started() { :; }
get_public_ip() { return 1; }
HEALTH=0
_wait_proxy_healthy() { return "$HEALTH"; }
check "start works when the engine opens its port" 0 "$(rc run_proxy_container --prepared)"
HEALTH=1
check "start fails when the engine keeps stopping" 1 "$(rc run_proxy_container --prepared)"
HEALTH=0 DOCKER_RUN=1
check "start fails when Docker refuses the container" 1 "$(rc run_proxy_container --prepared)"

# ── verify, health and doctor tell the truth ─────────────────────────
STATE=running PORT_OPEN=0 CURL=0
proxy_state() { echo "$STATE"; }
_port_listening() { return "$PORT_OPEN"; }
is_port_available() { [ "$PORT_OPEN" -ne 0 ]; }
is_proxy_running() { [ "$STATE" = running ]; }
telegram_service_running() { return 0; }
timeout() { shift; "$@"; }
df() { printf 'Filesystem Size Used Avail Use%% Mounted\nroot 10G 1G 9G 10%% /\n'; }
openssl() { cat >/dev/null; echo CONNECTED; }
curl() { return "$CURL"; }
check "verify passes on a good server" 0 "$(rc run_verify)"
check "health passes on a good server" 0 "$(rc health_check)"
check "doctor passes on a good server" 0 "$(rc run_doctor)"
STATE=restarting
check "verify fails in a crash loop" yes "$([ "$(rc run_verify)" -ne 0 ] && echo yes)"
check "health fails in a crash loop" 1 "$(rc health_check)"
STATE=running PORT_OPEN=1
check "verify fails when the port is closed" yes "$([ "$(rc run_verify)" -ne 0 ] && echo yes)"
check "health fails when the port is closed" 1 "$(rc health_check)"
check "doctor fails when the port is closed" 1 "$(rc run_doctor)"
PORT_OPEN=0 CURL=1
check "health fails without metrics" 1 "$(rc health_check)"

# ── The background service enforces quotas ───────────────────
# The whole generated service runs, with a clock that moves 200 seconds at each look
BIN="$TEST_ROOT/bin"; mkdir -p "$BIN"
REAL_DATE=$(command -v date)
cat > "$BIN/date" <<EOF
#!/bin/bash
[ "\$*" = +%s ] || exec "$REAL_DATE" "\$@"
n=\$(cat "$TEST_ROOT/clock" 2>/dev/null || echo 1800000000)
echo \$((n + 200)) > "$TEST_ROOT/clock"
echo "\$n"
EOF
REAL_SLEEP=$(command -v sleep)
printf '#!/bin/sh\nexec "%s" 0.1\n' "$REAL_SLEEP" > "$BIN/sleep"
printf '#!/bin/sh\nexit 1\n' | tee "$BIN/docker" "$BIN/curl" >/dev/null
printf '#!/bin/sh\necho "$*" >> "%s"\n' "$TEST_ROOT/daemon.log" > "$INSTALL_DIR/mtproxymax"
chmod +x "$BIN"/* "$INSTALL_DIR/mtproxymax"
TELEGRAM_ENABLED=false; quiet save_settings
cat > "$SECRETS_FILE" <<EOF
over|${KEY}|1700000000|true|0|0|1000|0||
under|${KEY}|1700000000|true|0|0|1000|0||
nolimit|${KEY}|1700000000|true|0|0|0|0||
EOF
printf 'over|600|400\nunder|100|100\nnolimit|9000|9000\n' > "$INSTALL_DIR/relay_stats/user_traffic"
quiet telegram_generate_service_script
# It measures its intervals with the uptime, which no test can move: let it use "date" instead
sed -i 's#/proc/uptime#/nowhere#' "$INSTALL_DIR/mtproxymax-telegram.sh"
PATH="$BIN:$PATH" bash "$INSTALL_DIR/mtproxymax-telegram.sh" </dev/null >/dev/null 2>&1 &
DAEMON=$!
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    grep -c '^sweep$' "$TEST_ROOT/daemon.log" >/dev/null 2>&1 && break
    sleep 0.5
done
sleep 0.5
kill "$DAEMON" 2>/dev/null; wait "$DAEMON" 2>/dev/null; DAEMON=""
check "the service runs the periodic tasks" yes "$(grep -c '^sweep$' "$TEST_ROOT/daemon.log" >/dev/null && echo yes)"
# The task that the sweep does first
is_proxy_running() { return 1; }
unset -f timeout; quiet secret_enforce_limits
check "a user over the quota is turned off" 1 "$(grep -c '^over|.*|false|' "$SECRETS_FILE")"
check "other users stay on" 2 "$(grep -c '^\(under\|nolimit\)|.*|true|' "$SECRETS_FILE")"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
