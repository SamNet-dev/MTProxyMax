#!/bin/bash
# Places where several v1.5.1 fixes meet: alerts of the regular check go to Telegram and
# the webhooks, a replication slave never changes users by itself, and one list of files
# per purpose knows every state file.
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

KEY=0123456789abcdef0123456789abcdef
SENT="$TEST_ROOT/sent" HOOK="$TEST_ROOT/hook"
check_root() { :; }
is_proxy_running() { return 1; }
reload_proxy_config() { :; }
apply_engine_settings() { :; }
_fetch_metrics() { return 1; }
curl() { local _a; for _a in "$@"; do case "$_a" in '{'*) printf '%s\n' "$_a" >> "$HOOK" ;; esac; done; }
telegram_send_message() { printf '%s\n' "$1" >> "$SENT"; }
users() {
    printf 'a_b|%s|1700000000|true|0|0|1000|0||\nold|%s|1700000000|true|0|0|0|2020-01-01T23:59:59Z||\nok|%s|1700000000|true|0|0|0|0||\n' \
        "$KEY" "$KEY" "$KEY" > "$SECRETS_FILE"
    echo 'a_b|600|600' > "$STATS_DIR/user_traffic"
    rm -f "$INSTALL_DIR/secrets_disabled.conf" "$STATS_DIR/.quota_alerts_sent"
    : > "$SENT"; : > "$HOOK"
}
state() { awk -F'|' '!/^#/ && NF { printf "%s=%s ", $1, $4 }' "$SECRETS_FILE"; }
count() { grep -c -- "$1" "$2"; }

echo "Merged fixes"

# ── Alerts of the regular check ──────────────────────────────
echo 'https://hooks.example/x' > "$INSTALL_DIR/webhooks.conf"
TELEGRAM_ENABLED=true TELEGRAM_ALERTS_ENABLED=true; save_settings >/dev/null
users; secret_enforce_limits >/dev/null 2>&1; wait
check "users over a limit are off" "a_b=false old=false ok=true " "$(state)"
check "Telegram hears of the quota, with a plain label in bold" 1 "$(count '\*a_b\* used' "$SENT")"
check "webhooks hear of the quota" 1 "$(count 'a_b used' "$HOOK")"
check "the bot sends the expiry alert, so there is no second one" 0 "$(count Expired "$SENT")"
TELEGRAM_ENABLED=false
users; secret_enforce_limits >/dev/null 2>&1; wait
check "webhooks work without Telegram" "1 1 0" "$(count 'a_b used' "$HOOK") $(count 'old (exp' "$HOOK") $(grep -c . "$SENT")"

# ── Failover ─────────────────────────────────────────────────
printf 'up_1|socks5|192.0.2.1:1080|||10||true\ndirect|direct||||10||false\n' > "$UPSTREAMS_FILE"
upstream_test() { [ "$1" = direct ]; }
: > "$HOOK"
for _ in 1 2 3; do failover_check >/dev/null 2>&1; done; wait
check "webhooks hear of a failover" 1 "$(count 'up_1 failed 3 checks' "$HOOK")"

# ── Replication slave ────────────────────────────────────────
users; REPLICATION_ROLE=slave; save_settings >/dev/null
secret_enforce_limits >/dev/null 2>&1; wait
check "a slave leaves the users to the master" "a_b=true old=true ok=true " "$(state)"
check "and sends no alert about them" 0 "$(grep -c . "$HOOK")"
REPLICATION_ROLE=standalone; save_settings >/dev/null
check "slaves get the reasons why users are off" 1 "$(printf '%s\n' "${_REPLICATED_FILES[@]}" | grep -c '^secrets_disabled.conf$')"
missing=""
for _f in "${_REPLICATED_FILES[@]}"; do
    [ "$_f" = mtproxymax ] || [[ " ${MIGRATION_FILES[*]##*/} " == *" $_f "* ]] || missing+=" $_f"
done
check "everything that slaves get is also in backups" "" "$missing"

# ── The background service ───────────────────────────────────
telegram_generate_service_script >/dev/null 2>&1
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
check "the service has the functions for free hours" 1 "$(grep -c '^_in_free_window ()' "$BOT")"
check "the traffic log starts at 0 like the counters it uses" 0 "$(grep -c '_prev_log_in\[.*_cum_user_in' "$BOT")"

# The bot measures with the uptime, which is small after a boot. "Now" must still mean now.
late=""
for _v in $(sed -n 's/.*_last_enforcement=\(-\{0,1\}[0-9]*\)$/\1/p' "$BOT"); do [ $((30 - _v)) -ge 300 ] || late+="$_v "; done
check "after an update from the bot the regular check runs at once, also right after a boot" "" "$late"

# ── Commands that start or stop the proxy wait for each other ─
_uninterrupted eval 'command sleep 8 >/dev/null 2>&1 & BG=$!'
_take_file_lock "$INSTALL_DIR/.start.lock" 0; got=$?; [ "$got" -ne 0 ] || _release_file_lock "$_LOCK_FD"
kill "$BG" 2>/dev/null
check "a message that is still being sent does not keep the next command waiting" 0 "$got"

# ── A name that somebody wrote into settings.conf by hand ─────
PROXY_DOMAIN="my_host.example.com, b.example.com"; _normalise_settings
check "a domain with _ keeps its links" "my_host.example.com, b.example.com" "$PROXY_DOMAIN"
PROXY_DOMAIN='a.example.com;id'; _normalise_settings
check "a domain with other characters is not used" cloudflare.com "$PROXY_DOMAIN"

# ── A restore that is cut off keeps no copy of the keys ───────
mkdir -p "$INSTALL_DIR/snapshots" "$TEST_ROOT/snap"; cp "$SECRETS_FILE" "$SETTINGS_FILE" "$TEST_ROOT/snap/"
tar czf "$INSTALL_DIR/snapshots/s1.tar.gz" -C "$TEST_ROOT/snap" .
( trap _cleanup EXIT; _safety_backup() { ls -d "$INSTALL_DIR"/.rst-stage.* > "$TEST_ROOT/seen"; exit 1; }; run_snapshot restore s1 ) >/dev/null 2>&1
check "a snapshot restore that ends in the middle removes its folder" "1 0" "$(grep -c . "$TEST_ROOT/seen") $(ls -d "$INSTALL_DIR"/.rst-stage.* 2>/dev/null | grep -c .)"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
