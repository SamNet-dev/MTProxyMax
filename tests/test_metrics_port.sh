#!/bin/bash
# The port of the engine's statistics: random at the installation, replaced when another
# program has it, and the messages about ports that are in use.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
HOLDERS=()
trap 'kill "${HOLDERS[@]}" 2>/dev/null; command rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "*${2}*" "$3" ;; esac; }
in_range() { [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge 20000 ] && [ "$1" -le 29999 ] && echo yes || echo "no: $1"; }
saved() { sed -n "s/^PROXY_METRICS_PORT='\(.*\)'/\1/p" "$SETTINGS_FILE"; }

check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
_ensure_engine_image() { return 0; }
get_public_ip() { echo 203.0.113.5; }

REAL=$(declare -f _port_listening _listening_sockets _port_holder)
# Which ports are taken, and by whom
BUSY=""
_port_listening() { case " $BUSY " in *" $1 "*) return 0 ;; esac; return 1; }
_listening_sockets() { :; }
_port_holder() { case " $BUSY " in *" $1 "*) echo "cockpit-tls (PID 77)" ;; esac; }

base() {
    BUSY="$1"; shift
    rm -f "$INSTANCES_FILE"; load_instances
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "$@" > "$SETTINGS_FILE"
    echo "u1|0123456789abcdef0123456789abcdef|1700000000|true|0|0|0|0||" > "$SECRETS_FILE"
    load_settings; load_secrets
}

echo "A random port"
base ""
a=$(_random_metrics_port); check "in the range" yes "$(in_range "$a")"
check "not always the same" yes "$(for _ in 1 2 3 4 5 6; do _random_metrics_port; done | sort -u | awk 'END { print (NR > 1 ? "yes" : "no") }')"
_port_listening() { [ "$1" != 443 ]; }
check "none free is an error" 1 "$(_random_metrics_port >/dev/null 2>&1; echo $?)"
_port_listening() { case " $BUSY " in *" $1 "*) return 0 ;; esac; return 1; }

echo "Before a start"
base "" "PROXY_METRICS_PORT='9090'"; out=$(_prepare_proxy_start 2>&1)
check "a free port stays as it is" 9090 "$(saved)$(printf %s "$out" | grep -o statistics)"
base "9090" "PROXY_METRICS_PORT='9090'"; _prepare_proxy_start 2> "$TEST_ROOT/err"; check "the start goes on" 0 $?
new=$(saved)
check "another port is saved" yes "$(in_range "$new")"
check "the engine gets it" "metrics_listen = \"127.0.0.1:${new}\"" "$(grep '^metrics_listen' "$CONFIG_DIR/config.toml")"
has "the message names the port" "Port 9090" "$(cat "$TEST_ROOT/err")"
has "the message names the program" "cockpit-tls (PID 77)" "$(cat "$TEST_ROOT/err")"
_prepare_proxy_start 2>/dev/null; check "the next start keeps it" "$new" "$(saved)"
base "" "PROXY_METRICS_PORT='443'"; _prepare_proxy_start 2>/dev/null
check "never the port of the proxy" yes "$(in_range "$(saved)")"
base "9090" "PROXY_METRICS_PORT='9090'"
( _save_settings_locked() { return 1; }; _prepare_proxy_start >/dev/null 2>&1; echo "$? $PROXY_METRICS_PORT" ) > "$TEST_ROOT/r"
check "not saved: no start, nothing changed" "1 9090 9090" "$(cat "$TEST_ROOT/r") $(saved)"

echo "Extra instances"
base "9092" "PROXY_METRICS_PORT='9090'"
printf '8443|9092|true|a\n8444|9094|true|b\n' > "$INSTANCES_FILE"
p=$(_ensure_instance_metrics_port 8443 9092 2>/dev/null)
check "a busy port is replaced" yes "$(in_range "$p")"
check "and saved, the other one stays" "8443|${p}|true|a 8444|9094|true|b" "$(grep -v '^#' "$INSTANCES_FILE" | xargs)"
check "a free port stays" 9094 "$(_ensure_instance_metrics_port 8444 9094 2>&1)"
printf '8443|9092|true|a\n' > "$INSTANCES_FILE"
out=$(REPLICATION_ROLE=slave _ensure_instance_metrics_port 8443 9092 2>&1); rc=$?
check "a slave does not change the list of its master" "1 8443|9092|true|a" "$rc $(cat "$INSTANCES_FILE")"
has "a slave says why" "cockpit-tls" "$out"

echo "An engine that crashes because of the port"
base "9090" "PROXY_METRICS_PORT='9090'"; echo 'metrics_listen = "127.0.0.1:9090"' > "$CONFIG_DIR/config.toml"
STATE=restarting
proxy_state() { echo "$STATE"; }
restart_proxy_container() { echo restart >> "$TEST_ROOT/restarts"; }
restarts() { cat "$TEST_ROOT/restarts" 2>/dev/null | wc -l | tr -d ' '; rm -f "$TEST_ROOT/restarts"; }
_start_all_instances() { :; }; apply_host_state() { echo host >> "$TEST_ROOT/host"; }
_wait_background_service() { return 0; }; _update_engine() { return 0; }; _engine_restart_pending() { return 1; }
_repair_instances >/dev/null 2>&1; check "the regular check restarts it" 1 "$(restarts)"
_finish_update >/dev/null 2>&1; check "an update restarts it" 1 "$(restarts)"
BUSY=""; _repair_instances >/dev/null 2>&1; check "not when it crashes for another reason" 0 "$(restarts)"
BUSY=9090 STATE=running; _repair_instances >/dev/null 2>&1; _finish_update >/dev/null 2>&1
check "never while it serves" 0 "$(restarts)"
BUSY=9092; printf '8443|9092|true|a\n' > "$INSTANCES_FILE"
proxy_state() { [ "${2:-}" = 8443 ] && echo restarting || echo running; }
_repair_instances >/dev/null 2>&1; check "an extra instance is made again" 1 "$(wc -l < "$TEST_ROOT/host" | tr -d ' ')"
REPLICATION_ROLE=slave _repair_instances >/dev/null 2>&1; check "not on a slave, which cannot change its port" 1 "$(wc -l < "$TEST_ROOT/host" | tr -d ' ')"
BUSY=9090; rm -f "$INSTANCES_FILE"
out=$(_explain_busy_port 'Error: Os { code: 98, kind: AddrInUse, message: "Address already in use" }')
has "the message names the port" "Port 9090" "$out"; has "and the program" "cockpit-tls (PID 77)" "$out"
check "other errors stay as they are" "" "$(_explain_busy_port 'Error: bad config')"

echo "mtproxymax metrics-port"
base "9191 9443" "PROXY_METRICS_PORT='9090'" "WEBUI_PORT='8440'"
check "show" 9090 "$(cli_main metrics-port 2>&1)"
cli_main metrics-port 9190 >/dev/null 2>&1; check "set" "0 9190" "$? $(saved)"
cli_main metrics-port 9191 >/dev/null 2>&1; check "a busy port is refused" "1 9190" "$? $(saved)"
cli_main metrics-port 443 >/dev/null 2>&1; check "the proxy port is refused" "1 9190" "$? $(saved)"
cli_main metrics-port 8440 >/dev/null 2>&1; check "the Web UI port is refused" "1 9190" "$? $(saved)"
cli_main metrics-port abc >/dev/null 2>&1; check "text is refused" "1 9190" "$? $(saved)"
cli_main metrics-port auto >/dev/null 2>&1; check "auto" yes "$(in_range "$(saved)")"

echo "The engine that still runs during the change"
ANSWER=""
curl() { case "$*" in *:9090/*) echo "$ANSWER" ;; *) return 1 ;; esac; }
old_engine() { (PROXY_METRICS_PORT=9190 _METRICS_PORT_BEFORE=9090 _METRICS_CACHE=""; _fetch_metrics); }
ANSWER="telemt_uptime_seconds 5"
check "its counters are read from the port from before" "telemt_uptime_seconds 5" "$(old_engine)"
ANSWER="<html>Cockpit</html>"
check "the page of another program is not taken for counters" "" "$(old_engine)"
curl() { return 1; }

echo "Setup"
wizard() { # stdin: the answers. Prints what the wizard would save.
    ( BUSY="$1"; rm -rf "$INSTALL_DIR"; PROXY_PORT=443 PROXY_METRICS_PORT=9090
      check_dependencies() { :; }; install_docker() { :; }; wait_for_docker() { :; }; clear() { :; }
      sync_domain_cert_len() { :; }; build_telemt_image() { :; }
      save_settings() { echo "SAVED ${PROXY_PORT} ${PROXY_METRICS_PORT}"; exit 0; }
      run_installer 2>&1 )
}
result() { sed -n 's/.*SAVED \([0-9]*\) .*/\1/p' <<< "$1"; }
nl=$'\n\n\n\n\n\n\n\n\n\n\n\n'
out=$(wizard "" <<< "$nl"); check "443 free: Enter takes it" 443 "$(result "$out")"
check "the statistics port is random" yes "$(in_range "$(sed -n 's/.*SAVED [0-9]* //p' <<< "$out")")"
out=$(wizard "443" <<< "$nl"); check "443 busy: Enter takes the suggestion" 8443 "$(result "$out")"
has "it names the program" "cockpit-tls (PID 77)" "$out"
out=$(wizard "443 8443" <<< "$nl"); check "the suggestion is free" 2053 "$(result "$out")"
out=$(wizard "443 9443" <<< "9443"$'\n'"9444$nl"); check "another busy port is asked again" 9444 "$(result "$out")"
out=$(wizard "443" < /dev/null); check "without anybody to ask it stops" "" "$(result "$out")"
has "and says so" "no free port was given" "$out"

echo "Real sockets"
eval "$REAL"
if command -v python3 >/dev/null 2>&1; then
    hold() { # address; prints the port
        python3 -c '
import socket, sys, time
a = sys.argv[1]
s = socket.socket(socket.AF_INET6 if ":" in a else socket.AF_INET)
if ":" in a: s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
s.bind((a, 0)); s.listen(1)
print(s.getsockname()[1], flush=True)
time.sleep(120)' "$1" > "$TEST_ROOT/port" 2>/dev/null &
        HOLDERS+=($!)
        local _; for _ in {1..50}; do [ -s "$TEST_ROOT/port" ] && break; sleep 0.1; done
        cat "$TEST_ROOT/port"; : > "$TEST_ROOT/port"
    }
    blocked() { _metrics_port_blocked "$1" && echo yes || echo no; }
    # Not in $( ): the shell would wait for the holder
    hold 127.0.0.1 > "$TEST_ROOT/p"; p=$(cat "$TEST_ROOT/p")
    check "127.0.0.1 is in the way" yes "$(blocked "$p")"
    if command -v ss >/dev/null 2>&1 || command -v netstat >/dev/null 2>&1; then
        has "the program is found" "(PID ${HOLDERS[0]})" "$(_port_holder "$p")"
    fi
    hold 0.0.0.0 > "$TEST_ROOT/p"; check "0.0.0.0 is in the way" yes "$(blocked "$(cat "$TEST_ROOT/p")")"
    hold 127.0.0.2 > "$TEST_ROOT/p"; check "another address is not" no "$(blocked "$(cat "$TEST_ROOT/p")")"
    hold ::ffff:127.0.0.1 > "$TEST_ROOT/p"; p=$(cat "$TEST_ROOT/p")
    [ -z "$p" ] || check "127.0.0.1 in its IPv6 form is in the way" yes "$(blocked "$p")"
else
    echo "  SKIP  python3 is missing"
fi

echo ""
echo "$((TESTS_RUN - TESTS_FAILED))/${TESTS_RUN} passed"
[ "$TESTS_FAILED" -eq 0 ]
