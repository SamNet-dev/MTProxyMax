#!/bin/bash
# Users and settings must survive parallel commands, open menus, full disks and callers
# that never loaded the user list.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT" CONFIG_DIR="$TEST_ROOT/mtproxy"
mkdir -p "$CONFIG_DIR" "$TEST_ROOT/relay_stats" "$TEST_ROOT/backups"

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

check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
restart_proxy_container() { return 0; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
audit_log() { :; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
names() { grep -v '^#' "$SECRETS_FILE" | cut -d'|' -f1 | tr '\n' ' '; }
field() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f"$2"; }
key() { printf '%032x' "$1"; }
# Start again with users a, b and c
reset_users() {
    {
        echo "# header"
        echo "a|$(key 1)|1700000000|true|0|0|0|0||"
        echo "b|$(key 2)|1700000000|true|5|3|1000|2030-01-31T23:59:59Z|note b|$(key 9)"
        echo "c|$(key 3)|1700000000|false|0|0|0|0||"
    } > "$SECRETS_FILE"
    load_secrets
}

echo "User list and settings: saving"

# ── Parallel commands ────────────────────────────────────────
reset_users
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    ( load_secrets; secret_add "p$i" "" true ) >/dev/null 2>&1 &
done
wait
check "20 parallel adds keep all 20 users" 20 "$(grep -c '^p[0-9]*|' "$SECRETS_FILE")"
check "20 parallel adds keep the old users" 3 "$(grep -c '^[abc]|' "$SECRETS_FILE")"
quiet generate_telemt_config
check "the engine config has all of them" 20 "$(grep -c '^p[0-9]* = "' "$CONFIG_DIR/config.toml")"

# ── An open menu and another command ─────────────────────────
reset_users
( load_secrets; secret_add outside "" true; secret_set_limits b 9 3 1000 0; secret_remove a true ) </dev/null >/dev/null 2>&1
SECRETS_NOTES[1]="from the menu"
save_secrets >/dev/null 2>&1
check "a user added elsewhere stays" 1 "$(grep -c '^outside|' "$SECRETS_FILE")"
check "a user removed elsewhere stays removed" 0 "$(grep -c '^a|' "$SECRETS_FILE")"
check "a limit changed elsewhere stays" 9 "$(field b 5)"
check "the change made here is saved" "from the menu" "$(field b 9)"
check "the arrays show the merged list" "b c outside" "${SECRETS_LABELS[*]}"

reset_users
( load_secrets; secret_add same "$(key 7)" true ) >/dev/null 2>&1
secret_add_rc=0
( SECRETS_LABELS+=(same); SECRETS_KEYS+=("$(key 8)"); SECRETS_CREATED+=(1); SECRETS_ENABLED+=(true); save_secrets ) >/dev/null 2>&1 || secret_add_rc=1
check "the second add of one name fails" 1 "$secret_add_rc"
check "the first add of one name is kept" "$(key 7)" "$(field same 2)"

reset_users
quiet secret_sort name
check "sorting is saved" "a b c " "$(names)"
SECRETS_LABELS=(c b a); SECRETS_KEYS=("$(key 3)" "$(key 2)" "$(key 1)"); SECRETS_ENABLED=(false true true)
SECRETS_MAX_CONNS=(0 5 0); SECRETS_MAX_IPS=(0 3 0); SECRETS_QUOTA=(0 1000 0)
SECRETS_EXPIRES=(0 2030-01-31T23:59:59Z 0); SECRETS_NOTES=("" "note b" ""); SECRETS_AD_TAGS=("" "$(key 9)" "")
quiet save_secrets
check "the caller's order is kept" "c b a " "$(names)"

# ── A caller that never loaded the list ──────────────────────
reset_users
# In a new process, like a real command. $1: what to run after the script was read
fresh() {
    INSTALL_DIR="$TEST_ROOT" CONFIG_DIR="$CONFIG_DIR" MTPROXYMAX_SOURCE_ONLY=true bash -c '
        source "$1"; set +e
        check_root() { :; }; docker() { return 1; }; curl() { return 1; }; is_proxy_running() { return 1; }
        proxy_state() { echo stopped; }; restart_proxy_container() { return 0; }; sync_domain_cert_len() { :; }
        get_public_ip() { :; }; flush_traffic_to_disk() { :; }
        eval "$2"' bash "$SCRIPT" "$1" </dev/null >/dev/null 2>&1
}
fresh save_secrets
check "a caller without the list cannot empty it" "a b c " "$(names)"
fresh 'save_settings; cli_main domain www.example.org --rotate'
check "domain --rotate keeps every user" "a b c " "$(names)"
check "domain --rotate gives a new key" no "$([ "$(field a 2)" = "$(key 1)" ] && echo yes || echo no)"
SECRETS_LABELS=(); reset_users
SECRETS_LABELS=(only); SECRETS_KEYS=("$(key 5)"); SECRETS_CREATED=(1); SECRETS_ENABLED=(true)
quiet save_secrets --replace
check "--replace starts a new list" "only " "$(names)"

# ── Full disk ────────────────────────────────────────────────
# A file size limit makes the writes fail for real. Without the trap it is a signal.
reset_users
for i in $(seq 40); do echo "u$i|$(key $((100 + i)))|1700000000|true|0|0|0|0||"; done >> "$SECRETS_FILE"
load_secrets; quiet generate_telemt_config
cp "$SECRETS_FILE" "$TEST_ROOT/before"; cp "$CONFIG_DIR/config.toml" "$TEST_ROOT/before.toml"
out=$(trap '' XFSZ; ulimit -f 1; secret_add full "" true 2>&1); rc=$?
check "an add on a full disk fails" 1 "$rc"
check "an add on a full disk does not claim success" 0 "$(printf '%s\n' "$out" | grep -c "'full' created")"
check "an add on a full disk keeps the user list" yes "$(cmp -s "$SECRETS_FILE" "$TEST_ROOT/before" && echo yes)"
( trap '' XFSZ; ulimit -f 1; generate_telemt_config ) >/dev/null 2>&1; rc=$?
check "a config that cannot be written is an error" 1 "$rc"
check "the live config is not cut off" yes "$(cmp -s "$CONFIG_DIR/config.toml" "$TEST_ROOT/before.toml" && echo yes)"
save_settings; cp "$SETTINGS_FILE" "$TEST_ROOT/before.conf"
( trap '' XFSZ; ulimit -f 1; PROXY_DOMAIN=full.example; save_settings ) >/dev/null 2>&1; rc=$?
check "settings that cannot be written are an error" 1 "$rc"
check "the old settings are kept" yes "$(cmp -s "$SETTINGS_FILE" "$TEST_ROOT/before.conf" && echo yes)"
check "no temp files are left" 0 "$(find "$TEST_ROOT"/. -maxdepth 2 \( -name '.mtproxymax*' -o -name 'tmp.*' \) | wc -l | tr -d ' ')"

# ── Settings ─────────────────────────────────────────────────
load_settings
( load_settings; PROXY_CONCURRENCY=4242; save_settings ) >/dev/null 2>&1
TELEGRAM_INTERVAL=9
quiet save_settings
check "a setting changed elsewhere stays" 1 "$(grep -c "^PROXY_CONCURRENCY='4242'" "$SETTINGS_FILE")"
check "the setting changed here is saved" 1 "$(grep -c "^TELEGRAM_INTERVAL='9'" "$SETTINGS_FILE")"
check "the merged value is in memory" 4242 "$PROXY_CONCURRENCY"

# ── Loaders must not overwrite a caller's variables ──────────
caller() { local port=1 label=mine enabled=x; load_instances; echo "$port $label $enabled"; }
echo "8443|9092|true|two" > "$INSTANCES_FILE"
check "load_instances leaves the caller's variables alone" "1 mine x" "$(caller)"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failures"
[ "$TESTS_FAILED" -eq 0 ]
