#!/bin/bash
# Third fix round, state: a restart that nobody can cut off half way, extra ports that come
# back, changes of users that did not reach the engine, a list of slaves that survives a
# full disk, traffic files that belong together, used voucher codes, and batches.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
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

LOG="$TEST_ROOT/commands.log" METRICS="" EXTRA="" DOWN=""
STATS="$INSTALL_DIR/relay_stats"
KEY=0123456789abcdef0123456789abcdef
logged() { grep -c -- "$1" "$LOG"; }
check_root() { :; }
docker() { echo "docker $*" >> "$LOG"; }
curl() { return 1; }
is_proxy_running() { return 0; }
get_public_ip() { echo 192.0.2.7; }
_engine_start_time() { echo t0; }
_engine_rejects_config() { return 1; }
_engine_restart_pending() { return 1; }
_fetch_metrics() { [ -n "$METRICS" ] && printf '%s\n' "$METRICS"; }
_instance_metrics() { [ -z "$EXTRA" ] || printf '%s\n' "$EXTRA"; }
_read_instance_traffic() { _XD_IN=() _XD_OUT=() _XC=() _XD_TOTAL_IN=0 _XD_TOTAL_OUT=0 _XS_CHANGED=false; }
# Only the first part of a reload: the rest needs an engine
reload_proxy_config() {
    echo reload >> "$LOG"
    local i
    generate_telemt_config || return 1
    load_instances
    for i in "${!INSTANCE_PORTS[@]}"; do _generate_instance_config "${INSTANCE_PORTS[$i]}" "${INSTANCE_METRICS_PORTS[$i]}"; done
}
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

reset_state() {
    rm -rf "$INSTALL_DIR"
    mkdir -p "$CONFIG_DIR" "$STATS"
    : > "$LOG"
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "$@" > "$SETTINGS_FILE"
    {
        echo "alice|$KEY|1|true|0|0|0|0||"
        echo "bob|${KEY//0/f}|1|true|5|0|0|2099-01-01T00:00:00Z||"
        echo "carol|${KEY//0/e}|1|true|0|0|0|0||"
    } > "$SECRETS_FILE"
    METRICS="" EXTRA="" DOWN=""
    load_settings; load_secrets; load_upstreams; load_instances
}
cfg() { grep -c "^$1 = " "${2:-$CONFIG_DIR/config.toml}"; }

echo "State, third round"

# ── A restart runs to its end (Sdata1) ───────────────────────
reset_state
seen() { trap -p HUP INT PIPE | grep -c "''"; }
trap 'echo mine' INT
before=$(trap -p INT HUP PIPE)
check "HUP, Ctrl-C and a closed pipe are ignored meanwhile" 3 "$(_uninterrupted seen)"
_uninterrupted true
check "the caller's own trap is back afterwards" "$before" "$(trap -p INT HUP PIPE)"
trap - INT
long() { : > "$TEST_ROOT/begun"; sleep 1; echo end >> "$LOG"; }
( _uninterrupted long ) & pid=$!
for _ in 1 2 3 4 5; do [ -e "$TEST_ROOT/begun" ] || sleep 0.2; done
kill -HUP "$pid"; wait "$pid" 2>/dev/null
check "a lost terminal does not stop it" 1 "$(logged end)"
failing() { return 3; }
_uninterrupted failing
check "the result is passed on" 3 "$?"
nested() { _uninterrupted failing; }
_uninterrupted nested
check "also from an inner call" 3 "$?"

_prepare_proxy_start() { :; }
_check_proxy_port() { return 0; }
flush_traffic_to_disk() { :; }
traffic_tracking_teardown() { :; }
apply_firewall_rules() { :; }
_note_stopped_on_purpose() { echo note >> "$LOG"; }
_run_prepared_container() { echo "run $(seen)" >> "$LOG"; }
: > "$LOG"; restart_proxy_container >/dev/null 2>&1
check "a restart is protected from the stop to the end" "docker stop --timeout 10 mtproxymax run 3" "$(grep -v '^docker info' "$LOG" | tr '\n' ' ' | sed 's/ $//')"
: > "$LOG"; stop_proxy_container >/dev/null 2>&1
check "only a real stop is noted as one" "1 1" "$(logged '^note') $(logged 'update --restart=no mtproxymax$')"

# ── The regular check brings extra ports back (Sdata1) ───────
reset_state
echo '9443|9092|true|port-9443' > "$INSTANCES_FILE"; load_instances
proxy_state() { case " $DOWN " in *" ${1:-main} "*) echo stopped ;; *) echo running ;; esac; }
apply_host_state() { echo host >> "$LOG"; }
_repair_instances
check "nothing to do while all ports are up" 0 "$(logged host)"
DOWN="mtproxymax-9443"; _repair_instances
check "an extra port that is down is started again" 1 "$(logged host)"
: > "$LOG"; DOWN="main mtproxymax-9443"; _repair_instances
check "not while the proxy is stopped" 0 "$(logged host)"
DOWN="mtproxymax-9443"
_uninterrupted _repair_instances
check "not while a restart is running" 0 "$(logged host)"
is_port_available() { return 1; }
telegram_service_running() { return 0; }
check "health shows an extra port that is down" 1 "$(health_check 2>/dev/null | plain | grep -c 'Port 9443: .*stopped')"

# ── A saved change always reaches the engine (Sdata3) ────────
reset_state
echo '9443|9092|true|port-9443' > "$INSTANCES_FILE"
reload_proxy_config >/dev/null 2>&1; : > "$LOG"
_publish_users_if_changed
check "nothing happens while list and config agree" 0 "$(logged reload)"
# What a full disk or Ctrl-C leaves: saved, but not in the config
cp "$CONFIG_DIR/config.toml" "$TEST_ROOT/old.toml"
load_secrets; SECRETS_ENABLED[1]=false; save_secrets
_publish_users_if_changed >/dev/null 2>&1
check "a user who is off leaves the config of every port" "1 0 0" "$(logged reload) $(cfg bob) $(cfg bob "$CONFIG_DIR/config-9443.toml")"
SECRETS_KEYS[0]="${KEY//0/a}"; save_secrets; : > "$LOG"; _publish_users_if_changed >/dev/null 2>&1
check "so does an old key" "1 1" "$(logged reload) $(grep -c "^alice = \"${KEY//0/a}\"" "$CONFIG_DIR/config.toml")"
SECRETS_MAX_CONNS[0]=7; save_secrets; : > "$LOG"; _publish_users_if_changed >/dev/null 2>&1
check "and an old limit" "1 1" "$(logged reload) $(grep -c '^alice = 7' "$CONFIG_DIR/config.toml")"
sed 's/^carol = .*/carol = "00"/' "$CONFIG_DIR/config-9443.toml" > "$TEST_ROOT/x"; cp "$TEST_ROOT/x" "$CONFIG_DIR/config-9443.toml"
: > "$LOG"; _publish_users_if_changed >/dev/null 2>&1
check "an extra port alone is noticed too" 1 "$(logged reload)"
: > "$LOG"; _publish_users_if_changed
check "after that it is quiet again" 0 "$(logged reload)"
SECRETS_ENABLED=(false false false); save_secrets; reload_proxy_config >/dev/null 2>&1; : > "$LOG"; _publish_users_if_changed
check "also with nobody left in the config" 0 "$(logged reload)"
QUOTA_ENFORCEMENT_MODE=engine; SECRETS_ENABLED[0]=true; SECRETS_QUOTA[0]=5000; save_secrets
reload_proxy_config >/dev/null 2>&1; : > "$LOG"; _publish_users_if_changed
check "the changing quota of the engine does not count" 0 "$(logged reload)"
QUOTA_ENFORCEMENT_MODE=manager
echo '{}' > "$CONFIG_DIR/.web-import.json"
_users_are_published <(sed 's/^alice = .*/&\nweb_user = "11"/' "$CONFIG_DIR/config-9443.toml") && a=same || a=differs
sed '/^\[access.users\]/a web_user = "11"' "$CONFIG_DIR/config.toml" > "$TEST_ROOT/x"; cp "$TEST_ROOT/x" "$CONFIG_DIR/config.toml"
_users_are_published "$CONFIG_DIR/config.toml" && b=same || b=differs
sed '/^\[access.users\]/a carol = "11"' "$CONFIG_DIR/config.toml" > "$TEST_ROOT/x"; cp "$TEST_ROOT/x" "$CONFIG_DIR/config.toml"
_users_are_published "$CONFIG_DIR/config.toml" && c=same || c=differs
check "imported WEB users are fine, a native user who is off is not" "same differs" "$b $c"
rm -f "$CONFIG_DIR/.web-import.json"

reset_state; reload_proxy_config >/dev/null 2>&1; cp "$CONFIG_DIR/config.toml" "$TEST_ROOT/old.toml"
secret_toggle bob disable >/dev/null 2>&1; cp "$TEST_ROOT/old.toml" "$CONFIG_DIR/config.toml"
secret_toggle bob disable >/dev/null 2>&1
check "turning off again repairs the engine config" 0 "$(cfg bob)"

# ── The list of slaves and a full disk (Sdata2) ──────────────
reset_state
REPL_HOSTS=(192.0.2.10) REPL_PORTS=(22) REPL_LABELS=(one) REPL_ENABLED=(true) REPL_LAST_SYNC=(0) REPL_STATUS=(unknown)
save_replication
check "the list of slaves is saved" "192.0.2.10|22|one|true|0|unknown" "$(tail -n 1 "$REPLICATION_FILE")"
(
    # A write that fails like on a full disk
    _write_file_checked() { : > "$1"; return 1; }
    REPL_STATUS=(ok); save_replication 2>/dev/null
)
check "a failed save says so and keeps the list" "1 1" "$? $(grep -c '|unknown$' "$REPLICATION_FILE")"
replication_generate_sync_script >/dev/null
sed '$d' "$INSTALL_DIR/mtproxymax-sync.sh" > "$TEST_ROOT/sync.sh"
env -i PATH="$PATH" bash -c '. "$1"; load_sync_replication; REPL_STATUS=(ok); save_sync_status' _ "$TEST_ROOT/sync.sh"
check "the timer saves its result" 1 "$(grep -c '^192.0.2.10|22|one|true|0|ok$' "$REPLICATION_FILE")"
env -i PATH="$PATH" bash -c '. "$1"; load_sync_replication; REPL_STATUS=(error); _write_file_checked() { : > "$1"; return 1; }; printf() { return 1; }; echo() { return 1; }; save_sync_status' _ "$TEST_ROOT/sync.sh" 2>/dev/null
check "the timer keeps the list when it cannot write" 1 "$(grep -c '^192.0.2.10|22|one|true|0|ok$' "$REPLICATION_FILE")"
(
    tail() { :; }
    replication_generate_sync_script >/dev/null 2>&1
)
check "a script that was not written completely does not replace the old one" "1 main" "$? $(tail -n 1 "$INSTALL_DIR/mtproxymax-sync.sh")"

# ── Traffic files that belong together (Sdata4) ──────────────
reset_state
printf 'alice|100|0\n' > "$STATS/user_traffic"; printf 'alice|100|0\n' > "$STATS/user_traffic_snapshot"
(
    # Killed right after the first file was swapped
    mv() { command mv "$@"; case "$*" in */user_traffic) exit 9 ;; esac; }
    _replace_files_checked "$STATS/user_traffic" $'alice|150|0\n' "$STATS/user_traffic_snapshot" $'alice|150|0\n'
)
check "the kill came in between" "150 100" "$(cut -d'|' -f2 "$STATS/user_traffic") $(cut -d'|' -f2 "$STATS/user_traffic_snapshot")"
_finish_replacing "$STATS" 2>/dev/null
check "the next command finishes it" "150 150" "$(cut -d'|' -f2 "$STATS/user_traffic") $(cut -d'|' -f2 "$STATS/user_traffic_snapshot")"
check "and nothing is left over" "" "$(ls -A "$STATS" | grep -v '^user_traffic')"
_replace_files_checked "$STATS/user_traffic" $'alice|160|0\n' "$STATS/user_traffic_snapshot" $'alice|160|0\n'
check "a complete save leaves nothing to finish" "160 0" "$(cut -d'|' -f2 "$STATS/user_traffic") $([ -e "$STATS/.replace_files" ]; echo $((1 - $?)))"
telegram_generate_service_script
check "the background service finishes it before it reads and saves" "1 4" \
    "$(grep -c '^_finish_replacing ()' "$INSTALL_DIR/mtproxymax-telegram.sh") $(grep -c '_finish_replacing' "$INSTALL_DIR/mtproxymax-telegram.sh")"

# ── A used voucher code (Susers1) ────────────────────────────
reset_state
day=$(date -u '+%Y-%m-%d %H:%M:%S UTC')
echo "MTP-A|1048576|30|15|5|gold|ACTIVE|$day|-|-" > "$VOUCHERS_FILE"
voucher_redeem MTP-A tg_1 >/dev/null 2>&1
check "a code makes an account" "0 1" "$? $(grep -c '^tg_1|' "$SECRETS_FILE")"
secret_remove tg_1 true >/dev/null 2>&1
out=$(voucher_redeem MTP-A tg_1 2>&1); rc=$?; load_secrets
check "not again when the account was removed" "1 0" "$rc $(grep -c '^tg_1|' "$SECRETS_FILE")"
check "the administrator reads why" 1 "$(grep -c 'does not exist any more' <<< "$out")"
voucher_redeem --recreate tg_1 >/dev/null 2>&1
check "the option in place of the code does nothing" 0 "$(grep -c '^tg_1|' "$SECRETS_FILE")"
voucher_redeem MTP-A tg_2 --recreate >/dev/null 2>&1
check "the option does not move a code to another account" 0 "$(grep -c '^tg_2|' "$SECRETS_FILE")"
voucher_redeem MTP-A --recreate >/dev/null 2>&1
check "an administrator can repair it with the option" "0 1" "$? $(grep -c '^tg_1|' "$SECRETS_FILE")"

# ── Many users at once (Susers2) ─────────────────────────────
reset_state; reload_proxy_config >/dev/null 2>&1
eval "real_$(declare -f save_secrets)"
save_secrets() { echo save >> "$LOG"; real_save_secrets "$@"; }
: > "$LOG"; out=$(secret_add_batch true n1 n2 'bad name' n3 n1 2>&1); load_secrets
check "a batch saves once" "1 3" "$(logged '^save') $(grep -c '^n[123]|' "$SECRETS_FILE")"
check "and reports every user" "3 1" "$(grep -c "' created" <<< "$out") $(grep -c 'Batch complete: 3 added, 2 failed' <<< "$out")"
: > "$LOG"; out=$(secret_remove_batch true true n1 nobody n2 2>&1); load_secrets
check "removing saves once too" "1 1" "$(logged '^save') $(grep -c '^n[123]|' "$SECRETS_FILE")"
check "and names the missing one" "1 1" "$(grep -c "'nobody' not found" <<< "$out") $(grep -c 'Batch complete: 2 removed, 1 failed' <<< "$out")"
check "the others keep their values" "bob|${KEY//0/f}|1|true|5|0|0|2099-01-01T00:00:00Z||" "$(grep '^bob|' "$SECRETS_FILE")"
SECRETS_ENABLED[0]=false SECRETS_ENABLED[1]=false; real_save_secrets; : > "$LOG"
secret_purge_disabled --force >/dev/null 2>&1; load_secrets
check "a purge saves once" "1 carol n3" "$(logged '^save') ${SECRETS_LABELS[*]}"
save_secrets() { load_secrets; return 1; }
out=$(secret_add_batch true m1 m2 2>&1); rc=$?
check "a batch that was not saved reports no user" "1 0" "$rc $(grep -c "created\|Batch complete" <<< "$out")"
eval "$(declare -f real_save_secrets | sed '1s/real_//')"

# ── An extra port counts (Susers3) ───────────────────────────
reset_state
METRICS='telemt_uptime_seconds 5'
EXTRA='telemt_user_connections_current{user="alice"} 2
telemt_user_octets_from_client_total{user="alice"} 2048'
out=$(secret_info alice 2>/dev/null | plain)
check "secret info shows a client of an extra port" "1 1" "$(grep -c 'Active conns: 2' <<< "$out") $(grep -c '2.0* KB' <<< "$out")"

# ── Imported users who are off (Susers4) ─────────────────────
reset_state
printf '%s\n' "q1|${KEY//0/1}|false|0|0|2048|0||" "q2|${KEY//0/2}|false|0|0|0|2020-01-01||" "q3|${KEY//0/3}|true|0|0|0|0||" > "$TEST_ROOT/in"
out=$(secret_import "$TEST_ROOT/in" 2>&1 | plain)
check "an import names who stays off, without the expired ones" 1 "$(grep -c 'stay off.*stopped: q1\. .*secret enable' <<< "$out")"
printf '%s\n' "q4|${KEY//0/4}|true|0|0|0|0||" > "$TEST_ROOT/in"
check "and is silent when all are on" 0 "$(secret_import "$TEST_ROOT/in" 2>&1 | grep -c 'stay off')"

# ── The top list (Susers5) ───────────────────────────────────
reset_state
METRICS='telemt_uptime_seconds 5'
check "no traffic at all" 1 "$(secret_top traffic 3 2>/dev/null | grep -c 'No traffic yet')"
printf '%s\n' 'alice|1024|0' 'carol|5120|0' 'gone|9999|0' > "$STATS/user_traffic"
out=$(secret_top traffic 3 2>/dev/null | plain | awk '$0 ~ /total:/ { print $1 }' | tr '\n' ' ')
check "stored totals are ranked after an engine restart, users only" "carol alice " "$out"
METRICS=""
check "also while the engine is down" 2 "$(secret_top traffic 3 2>/dev/null | grep -c 'total:')"
METRICS='telemt_user_connections_current{user="bob"} 3
telemt_user_octets_from_client_total{user="bob"} 1'
check "connections are live" 1 "$(secret_top conns 3 2>/dev/null | grep -c 'bob .* 3 active')"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
