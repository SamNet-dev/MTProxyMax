#!/bin/bash
# Where the fixes of the second round meet: traffic after a restart of the engine, names that
# look like options, and lists of a replication slave.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/main"
export CONFIG_DIR="$INSTALL_DIR/mtproxy"
mkdir -p "$CONFIG_DIR"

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

STATS="$INSTALL_DIR/relay_stats"
MET="$TEST_ROOT/metrics"      # one file per metrics port
RUN="$TEST_ROOT/containers"   # name -> start time, for the running extra instances
mkdir -p "$MET" "$RUN"
check_root() { :; }
docker() {
    local a n
    case "$*" in
        inspect*'{{.Name}}|'*)
            for a in "$@"; do
                n="${a#mtproxymax-}"
                [ "$n" != "$a" ] && [ -f "$RUN/$n" ] && echo "/$a|true|$(cat "$RUN/$n")"
            done
            [ ! -f "$TEST_ROOT/restart_now" ] || { rm -f "$TEST_ROOT/restart_now"; echo later > "$RUN/8443"; }
            return 0 ;;
        inspect*StartedAt*) cat "$TEST_ROOT/primary" 2>/dev/null ;;
        "ps "*) for a in "$RUN"/*; do [ ! -f "$a" ] || echo "mtproxymax-${a##*/}"; done ;;
        "run "*) echo "$*" >> "$TEST_ROOT/runs" ;;
        *) return 1 ;;
    esac
}
curl() {
    local a
    for a in "$@"; do
        [[ "$a" =~ :([0-9]+)/metrics$ ]] || continue
        cat "$MET/${BASH_REMATCH[1]}" 2>/dev/null
        return
    done
    return 1
}
is_proxy_running() { return 0; }
proxy_state() { echo running; }
restart_proxy_container() { return 0; }
reload_proxy_config() { return 0; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
backup_autoclean() { :; }
telegram_send_message() { :; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
# What a full disk does: files can be made, but nothing can be written into them
full_disk() { ( trap '' XFSZ; ulimit -f 0; "$@" ) </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }
field() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f"$2"; }
reason() { sed -n "s/^$1|//p" "$INSTALL_DIR/secrets_disabled.conf" 2>/dev/null; }
used() { awk -F'|' -v u="$1" '($1 "") == (u "") { print $2 + $3 }' "$STATS/user_traffic"; }
# Usage: engine <metrics port> <label> <from client> <to client> ...
engine() {
    local f="$MET/$1"; shift
    echo "telemt_uptime_seconds 5" > "$f"
    while [ "$#" -ge 3 ]; do
        printf 'telemt_user_octets_from_client_total{user="%s"} %s\ntelemt_user_octets_to_client_total{user="%s"} %s\ntelemt_user_connections_current{user="%s"} 1\n' "$1" "$2" "$1" "$3" "$1" >> "$f"
        shift 3
    done
}
OLD=0
# Usage: users <label|enabled|quota> ...  A fresh installation with these users
users() {
    local l e q n=0
    OLD=$((OLD + 1))
    mv "$INSTALL_DIR" "$TEST_ROOT/old$OLD"
    mkdir -p "$STATS" "$CONFIG_DIR" "$BACKUP_DIR"
    rm -f "${RUN:?}"/* "${MET:?}"/*
    printf "PROXY_PORT='443'\nPROXY_DOMAIN='cover.example'\n" > "$SETTINGS_FILE"
    echo "# header" > "$SECRETS_FILE"
    for l in "$@"; do
        IFS='|' read -r l e q <<< "$l"
        n=$((n + 1))
        echo "${l}|$(key $n)|1700000000|${e:-true}|0|0|${q:-0}|0||" >> "$SECRETS_FILE"
    done
    engine 9090
    load_settings
    load_secrets
}
# Another command, with its own copy of everything
outside() { ( load_secrets; "$@" ) </dev/null >/dev/null 2>&1; }

quiet telegram_generate_service_script
DAEMON="$INSTALL_DIR/mtproxymax-telegram.sh"
bash -n "$DAEMON"
check "the generated service is valid bash" 0 "$?"
awk '/^(validate_happy_hours_win|check_in_happy_hours|_in_free_window|_write_file_checked|_replace_files_checked|_instance_metrics|_engine_start_time|_read_instance_traffic|_instance_snapshot_text) \(\)/,/^}/
    /^(apply_pending_traffic_resets|load_traffic|update_traffic|save_traffic|_save_traffic_locked|_lock_fd|_flock_supports_wait)\(\) \{/,/^}/
    /^(_XS_TEXT|_engine_start)=/ { print }' "$DAEMON" > "$TEST_ROOT/daemon.sh"
# Run $1 with the functions of the background service
in_daemon() {
    (
        unset -f _in_free_window check_in_happy_hours validate_happy_hours_win _write_file_checked \
            _replace_files_checked _instance_metrics _engine_start_time _read_instance_traffic _instance_snapshot_text _lock_fd
        source "$TEST_ROOT/daemon.sh"
        TRAFFIC_FILE="$STATS/cumulative_traffic" USER_TRAFFIC_FILE="$STATS/user_traffic"
        declare -A _prev_user_in=() _prev_user_out=() _cum_user_in=() _cum_user_out=() _bucket_user_in=() _bucket_user_out=() _seen_user_in=() _seen_user_out=()
        declare -A _XS_START=() _XS_IN=() _XS_OUT=() _XD_IN=() _XD_OUT=() _XC=()
        _tg_refresh_web_users() { :; }
        _web_users_cache=""
        load_traffic
        eval "$1"
    ) 2>/dev/null
}

# ── The primary engine starts again ──────────────────────────
start() { echo "$1" > "$TEST_ROOT/primary"; }
total() { cat "$STATS/cumulative_traffic"; }
shown() { ( _load_all_cumulative_user_stats; echo "$((${_batch_cum_in[u]:-0} + ${_batch_cum_out[u]:-0}))"; get_cumulative_proxy_stats | cut -d' ' -f1-2 ) 2>/dev/null | tr '\n' ' '; }
users 'u' 'z'
start t1; engine 9090 u 3000 100
quiet flush_traffic_to_disk
check "traffic of the first engine" "3100 3000|100" "$(used u) $(total)"
start t2; engine 9090 u 9000 200
check "after a restart the views count from 0" "12300 12000 300 " "$(shown)"
quiet flush_traffic_to_disk
check "so does the flush, although the counter is higher than before" "12300 12000|300" "$(used u) $(total)"
quiet flush_traffic_to_disk; in_daemon update_traffic; quiet flush_traffic_to_disk
check "and nobody adds it twice" "12300 12000|300" "$(used u) $(total)"
start t3; engine 9090 u 9500 200
in_daemon update_traffic
check "the service counts from 0 too" "22000 21500|500" "$(used u) $(total)"
R=$(in_daemon 'start t4; engine 9090 u 9700 200; _replace_files_checked() { return 1; }; update_traffic; update_traffic; echo "$((_cum_user_in[u] + _cum_user_out[u]))"')
check "once, also when the disk is full" "31900" "$R"
start t5; engine 9090 u 20000 200
R=$(in_daemon '_engine_start_time() { echo "$RANDOM$RANDOM"; }; update_traffic; echo "$((_cum_user_in[u] + _cum_user_out[u]))"')
check "a restart during the reading is not counted now" "22000" "$R"
quiet secret_reset_traffic u; quiet flush_traffic_to_disk; in_daemon update_traffic
check "a reset right after a restart stays, and the total is complete" "0 41500|700" "$((0 + $(used u))) $(total)"
start t6; engine 9090 u 20001 200 z 5 5
quiet _move_user_data 'gone|'
quiet flush_traffic_to_disk
check "a removed user does not hide the restart from the others" "20201 10" "$(used u) $(used z)"
rm -f "$STATS/engine_traffic_start"; engine 9090 u 20002 200 z 5 5
quiet flush_traffic_to_disk
check "files of an older version count on" "20202" "$(used u)"
: > "$TEST_ROOT/primary"; engine 9090 u 20003 200 z 5 5; quiet flush_traffic_to_disk
start t6; quiet flush_traffic_to_disk
check "an unknown start time does not count twice" "20203" "$(used u)"

# ── Names that look like options ─────────────────────────────
cli() { ( cli_main "$@" ) </dev/null 2>&1; }

labels() { grep '^[^#].*|' "$SECRETS_FILE" | cut -d'|' -f1 | tr '\n' ' '; }
users 'u' '--all' '--no-restart' '--dry-run' '--help'
K1=$(key 1)
quiet cli secret rotate -- --all
check "rotate -- --all changes that user" yes "$([ "$(field --all 2)" != "$(key 2)" ] && echo yes)"
check "and nobody else" "$K1 $(key 3)" "$(field u 2) $(field --no-restart 2)"
export MTPROXYMAX_NO_HELP=true
K2=$(field --all 2)
quiet cli secret rotate --all
check "for the bot and the Web UI every word is a name" "yes $K1" "$([ "$(field --all 2)" != "$K2" ] && echo yes) $(field u 2)"
quiet cli secret rotate --nobody; check "a name that does not exist is an error" 1 "$?"
quiet cli secret disable --help; check "such a user can be turned off" false "$(field --help 4)"
quiet cli secret setlimit --no-restart conns 7; check "gets limits" 7 "$(field --no-restart 5)"
quiet cli secret setlimit u conns 8 ips --no-restart
check "an option in place of a value is an error, and nothing is saved" "1 0" "$? $(field u 5)"
quiet cli secret remove --dry-run; quiet cli secret remove --no-restart
check "and can be removed" "u --all --help " "$(labels)"
for l in --template --no-restart -x; do quiet cli secret add "$l"; done
check "but no new one can be made" "u --all --help " "$(labels)"
unset MTPROXYMAX_NO_HELP
quiet cli secret setlimit u conns 9 ips; check "a field without its value is an error" "1 0" "$? $(field u 5)"
quiet cli secret remove -- --help; check "remove -- --help is no request for help" "u --all " "$(labels)"
quiet cli secret rotate --all; check "rotate --all still rotates every key" yes "$([ "$(field u 2)" != "$K1" ] && echo yes)"

# ── The Web UI, asked over HTTP ──────────────────────────────
if command -v python3 >/dev/null 2>&1; then
    _webui_write_server
    printf '%s\n' '#!/bin/bash' 'echo "$* ${MTPROXYMAX_NO_HELP:-}" >> "$TEST_ROOT/calls"' > "$TEST_ROOT/cli"
    chmod +x "$TEST_ROOT/cli"
    grep -c 'MTPROXYMAX_NO_HELP=true' <<< "$(declare -f _webui_run)" >/dev/null
    check "the Web UI tells the manager that its words are text" 0 "$?"
    R=$(TEST_ROOT="$TEST_ROOT" MTPROXYMAX_NO_HELP=true python3 - "$INSTALL_DIR/webui_server.py" "$TEST_ROOT/cli" << 'PY'
import http.client, importlib.util, json, sys, threading
try:
    spec = importlib.util.spec_from_file_location("server", sys.argv[1])
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
except ImportError:
    print("skip")
    sys.exit()
old = m.cfg_env
m.cfg_env = lambda: {**old(), "cli": sys.argv[2]}
m.Handler._authed = lambda self: True
m.Handler.log_message = lambda *a: None
s = m.ReusableTCPServer(("127.0.0.1", 0), m.Handler)
threading.Thread(target=s.serve_forever, daemon=True).start()
out = []
for action, user in (("native_add", "--all"), ("web_add", "-x"), ("native_add", "ok-1"), ("native_rotate", "--all"), ("web_remove", "-x"), ("native_rotate", "a b")):
    c = http.client.HTTPConnection("127.0.0.1", s.server_address[1])
    c.request("POST", "/api/action", json.dumps({"action": action, "user": user}))
    out.append(str(c.getresponse().status))
print(" ".join(out))
PY
    )
    if [ "$R" != skip ]; then
        check "the Web UI makes no user with such a name, but still changes one" "400 400 200 200 200 400" "$R"
        check "and calls the manager only for valid names" "secret add ok-1 true;secret rotate --all true;web remove -x true;" "$(tr '\n' ';' < "$TEST_ROOT/calls")"
    fi
fi

# ── Lists on a replication slave ─────────────────────────────
users 'u'
quiet run_pool create p 5G; quiet template_save t 1 1 1G 0; quiet secret_set_tags u vip
printf "REPLICATION_ROLE='slave'\n" >> "$SETTINGS_FILE"
printf '%s\n' pools.conf templates.conf secrets_tags.conf speed_limits.conf > "$INSTALL_DIR/.replicated_files"
cp "$INSTALL_DIR/pools.conf" "$TEST_ROOT/p"; cp "$INSTALL_DIR/templates.conf" "$TEST_ROOT/t"
for c in 'run_pool create q 1G' 'run_pool add p u' 'run_pool delete p' 'template_save x 1 1 1G 0' 'template_delete t' 'secret_set_tags u no'; do
    quiet $c; check "slave refuses: $c" 1 "$?"
done
check "and changed nothing" "0 0 vip" "$(cmp -s "$TEST_ROOT/p" "$INSTALL_DIR/pools.conf"; echo $?) $(cmp -s "$TEST_ROOT/t" "$INSTALL_DIR/templates.conf"; echo $?) $(secret_get_tags u)"
echo '443|port|8000|4000|true' > "$SPEED_LIMITS_FILE"
PROXY_PORT=8443; save_settings >/dev/null 2>&1
R=$(speed_limit_follow_port 443 2>&1)
check "a new port on a slave explains the master's speed limit" yes "$([[ "$R" == *"come from the master"* && "$R" != *"Nothing was changed"* ]] && echo yes)"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
