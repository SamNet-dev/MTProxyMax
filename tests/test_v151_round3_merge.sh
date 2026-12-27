#!/bin/bash
# Where the fixes of the third round meet: an extra port that the main proxy serves itself,
# two commands that start the proxy together, and what a WEB endpoint must not do.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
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

LOG="$TEST_ROOT/log"; : > "$LOG"
UP="$TEST_ROOT/up"; mkdir "$UP" # one file for each container that runs
check_root() { :; }
check_docker() { :; }
sleep() { command sleep 0.1; }
log_line() { echo "$*" >> "$LOG"; }
docker() {
    case "$1" in
        ps) ls "$UP" ;;
        inspect) [ -e "$UP/${!#}" ] && echo true ;;
        rm) rm -f "$UP/${!#}"; log_line "rm ${!#}" ;;
        *) log_line "docker $*" ;;
    esac
}
proxy_state() { [ -e "$UP/${1:-mtproxymax}" ] && echo running || echo stopped; }
is_proxy_running() { [ -e "$UP/mtproxymax" ]; }
telegram_service_running() { return 0; }
is_port_available() { return 1; }
curl() { return 0; }
flush_traffic_to_disk() { :; }
_flush_before_change() { :; }
apply_host_state() { log_line host_state; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

echo "Third round, merged"

# ── The main proxy serves the port of an extra instance ──────
printf "%s\n" "PROXY_PORT='8444'" "PROXY_DOMAIN='cloudflare.com'" > "$SETTINGS_FILE"
printf '%s\n' '8444|9091|true|one' '9443|9093|true|two' > "$INSTANCES_FILE"
load_settings; load_instances
: > "$UP/mtproxymax"; : > "$UP/mtproxymax-9443"
_repair_instances >/dev/null 2>&1
check "the regular check does not miss its container" 0 "$(grep -c host_state "$LOG")"
out=$(health_check 2>&1 | plain)
check "health does not call it stopped" 0 "$(printf '%s\n' "$out" | grep -c 'Port 8444:.*Extra port')"
check "health shows the other one" 1 "$(printf '%s\n' "$out" | grep -c 'Port 9443:.*Extra port, listening')"
rm -f "$UP/mtproxymax-9443"
if command -v flock >/dev/null 2>&1; then
    _repair_instances >/dev/null 2>&1
    check "a real one that is down is put back" 1 "$(grep -c host_state "$LOG")"
fi
: > "$UP/mtproxymax-8444"; : > "$LOG"
_wait_proxy_healthy() { return 0; }; _port_blocked() { return 1; }; get_docker_image() { echo image; }
_engine_quota_refresh() { :; }; get_public_ip() { return 1; }; _startup_warnings() { :; }; telegram_notify_proxy_started() { :; }
run_proxy_container --prepared >/dev/null 2>&1
check "it goes before the main proxy starts" "rm mtproxymax-8444" "$(grep -m1 . "$LOG")"

# ── A restart and a start at the same time ───────────────────
if command -v flock >/dev/null 2>&1; then
    rm -f "$UP"/*; : > "$LOG"
    restart_steps() { command sleep 1; : > "$UP/mtproxymax"; }
    run_proxy_container() { log_line second_start; }
    _uninterrupted restart_steps &
    command sleep 0.4
    start_proxy_container >/dev/null 2>&1
    wait
    check "a start waits for a restart that is going on" 0 "$(grep -c second_start "$LOG")"
    rm -f "$UP"/*
    start_proxy_container >/dev/null 2>&1
    check "and starts a proxy that is down" 1 "$(grep -c second_start "$LOG")"
fi

# ── The copies in the generated scripts are complete ─────────
replication_generate_sync_script >/dev/null 2>&1
telegram_generate_service_script >/dev/null 2>&1
for f in mtproxymax-sync.sh mtproxymax-telegram.sh; do
    missing=""
    # Every helper of the manager that a copied helper calls has to be there too
    for h in _mktemp _write_file_checked _move_file_synced _replace_file_checked _replace_files_checked _finish_replacing _lock_fd; do
        grep -E "(^|[^A-Za-z0-9_])$h( |\$)" "$INSTALL_DIR/$f" | grep -vE '^ *#' | grep -vc '()' >/dev/null || continue
        grep -c "^$h *()" "$INSTALL_DIR/$f" >/dev/null || missing+="$h "
    done
    check "$f has every helper that it calls" "" "$missing"
done

# ── A WEB endpoint on a port that leads to the proxy ─────────
printf "%s\n" "PROXY_PORT='443'" "PORT_POOL_PORTS='8446'" > "$SETTINGS_FILE"
mkdir "$TEST_ROOT/web"
web() { printf '[[server.listeners]]\nip = "%s"\nport = %s\ntransport = "web"\n' "$1" "$2" > "$TEST_ROOT/web/config.toml"; }
_install_prepared_web() { log_line web_installed; return 1; }
web 192.0.2.9 8446; : > "$LOG"
out=$(apply_web_config "$TEST_ROOT/web" 2>&1)
check "a WEB port of the port pool is refused" "1 0" "$(printf '%s' "$out" | grep -c 'port-pool remove 8446') $(grep -c web_installed "$LOG")"
web 127.0.0.1 8446; apply_web_config "$TEST_ROOT/web" >/dev/null 2>&1
check "behind a reverse proxy on this server it is fine" 1 "$(grep -c web_installed "$LOG")"
web 192.0.2.9 8447; apply_web_config "$TEST_ROOT/web" >/dev/null 2>&1
check "and so is another port" 2 "$(grep -c web_installed "$LOG")"

echo ""
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
