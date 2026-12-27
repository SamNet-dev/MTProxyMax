#!/bin/bash
# Second round of fixes: slaves that are down for a reason, the DDNS address, a Web UI
# start without lookups, a config written by an older script, WEB-only servers, lists of a
# slave, and the port of the WEB endpoint.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/server" CONFIG_DIR="$TEST_ROOT/server/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"

SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
# The note about a stopped proxy has a fixed place in /tmp: use another one here
sed "s|/tmp/\.mtproxymax_stopped|$TEST_ROOT/stopped|g" "$SCRIPT" > "$TEST_ROOT/script.sh"
MTPROXYMAX_SOURCE_ONLY=true source "$TEST_ROOT/script.sh"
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
has() { if grep -c -- "$1" "$2" >/dev/null 2>&1; then echo yes; else echo no; fi; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }

OUT="$TEST_ROOT/out"
NOTE="$TEST_ROOT/stopped"
CONTAINER=""    # "<status> <restart policy>", empty: no container
check_root() { :; }
docker() {
    case "$1 $*" in
        inspect*RestartPolicy*) [ -n "$CONTAINER" ] && echo "$CONTAINER" ;;
        *) return 1 ;;
    esac
}
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
restart_proxy_container() { return 0; }
run_proxy_container() { echo started >> "$OUT"; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
sync_domain_cert_len() { :; }
iptables() { :; }
ip6tables() { :; }
secret_add a "$(key 1)" true >/dev/null 2>&1
quiet save_settings
quiet generate_telemt_config

echo "Slave that is down"
applied() { : > "$OUT"; replication_apply "secrets.conf" "secrets.conf" "" >> "$OUT" 2>&1; has '^started' "$OUT"; }
REPLICATION_ROLE=slave
echo 1798355619 > "$NOTE"
CONTAINER=""
check "a failed restart of v1.5 is started again" yes "$(applied)"
check "and its note is gone" no "$([ -e "$NOTE" ] && echo yes || echo no)"
echo 1798355619 > "$NOTE"
CONTAINER="exited no"
check "a stop by hand with v1.5 stays stopped" no "$(applied)"
check "and is told to the master" yes "$(has 'was stopped by hand' "$OUT")"
rm -f "$NOTE"
check "also when /tmp was cleaned up" no "$(applied)"
quiet stop_proxy_container
CONTAINER=""
check "also when the stopped container was pruned" no "$(applied)"
rm -f "$NOTE"
CONTAINER="exited unless-stopped"
check "a container that just died is started" yes "$(applied)"
rm -f "$NOTE"
CONTAINER=""

# The master: a fake ssh that answers like a slave
REPLICATION_ROLE=master REPLICATION_ENABLED=true REPLICATION_LOG="$TEST_ROOT/sync.log"
quiet save_settings
quiet replication_generate_sync_script
BIN="$TEST_ROOT/bin"
mkdir -p "$BIN"
export ANSWER="$TEST_ROOT/answer" UP="$TEST_ROOT/up" SENT="$TEST_ROOT/sent"
cat > "$BIN/ssh" <<'FAKE'
#!/bin/bash
case "$*" in
    *"replication apply"*) cat "$ANSWER" ;;
    *) printf 'mtproxymax-role=slave\nmtproxymax-had=secrets.conf\nmtproxymax-up=%s\n' "$(cat "$UP")" ;;
esac
FAKE
printf '#!/bin/bash\ncat "$SENT"\n' > "$BIN/rsync"
printf '#!/bin/bash\nexit 0\n' > "$BIN/flock"
chmod +x "$BIN"/*
printf '%s\n' "10.9.9.9|22|one|true|0|ok" > "$INSTALL_DIR/replication.conf"
sync_now() {
    PATH="$BIN:$PATH" timeout 60 bash "$INSTALL_DIR/mtproxymax-sync.sh" >/dev/null 2>&1
    load_replication
    echo "${REPL_STATUS[0]}"
}
echo '<fcsT...... secrets.conf' > "$SENT"
echo 'The proxy on this slave was stopped by hand and stays stopped' > "$ANSWER"
echo false > "$UP"
check "the master shows a slave stopped by hand" stopped "$(sync_now)"
check "and does not log a restart" no "$(has 'Container restarted' "$TEST_ROOT/sync.log")"
: > "$SENT"
check "it still does when nothing changed" stopped "$(sync_now)"
echo true > "$UP"
check "until the slave runs again" ok "$(sync_now)"
REPLICATION_ROLE=standalone REPLICATION_ENABLED=false
quiet save_settings

echo "DDNS address"
DDNS_ENABLED=true DDNS_CF_TOKEN=token DDNS_CF_ZONE_ID=zone DDNS_RECORD_NAME=p.example.com
CALLS="$TEST_ROOT/calls"
curl() {
    case "$*" in
        *"-X PUT"*) echo "$*" >> "$CALLS"; echo '{"success":true}' ;;
        *cloudflare*) echo '{"success":true,"result":[{"id":"r1","content":"198.51.100.1"}]}' ;;
        *) echo 203.0.113.9 ;;
    esac
}
CUSTOM_IP=p.example.com
quiet save_settings
quiet run_ddns run
check "the record gets the address, not the link domain" yes "$(has '"content":"203.0.113.9"' "$CALLS")"
CUSTOM_IP=203.0.113.50
quiet save_settings
quiet run_ddns run
check "an address set by hand is still used" yes "$(has '"content":"203.0.113.50"' "$CALLS")"
curl() { return 1; }
CUSTOM_IP=p.example.com
quiet save_settings
quiet run_ddns run
check "without a known address nothing is sent" "1 2" "$? $(grep -c . "$CALLS")"
CUSTOM_IP="" DDNS_ENABLED=false _PUBLIC_IP_CACHE=""
quiet save_settings

echo "Web UI start without the public address"
if command -v python3 >/dev/null 2>&1; then
    start=$SECONDS
    (
        get_public_ip() { sleep 6; return 1; }
        exec() { case "$1" in python3) echo "serving" > "$OUT" ;; *) builtin exec "$@" ;; esac; }
        _webui_run
    ) >/dev/null 2>&1
    check "the server starts at once" "serving yes" "$(cat "$OUT") $([ $((SECONDS - start)) -lt 5 ] && echo yes || echo no)"
fi

echo "Config written by an older script"
rm -f "$INSTALL_DIR/relay_stats/.engine_config_state"
quiet generate_telemt_config
quiet generate_telemt_config
changed() { cut -d' ' -f3 "$INSTALL_DIR/relay_stats/.engine_config_state"; }
check "an unchanged config needs no restart" 0 "$(changed)"
sed 's/^fast_mode = .*/fast_mode = false/' "$CONFIG_DIR/config.toml" > "$TEST_ROOT/other" && cat "$TEST_ROOT/other" > "$CONFIG_DIR/config.toml"
quiet generate_telemt_config
check "one that replaced a foreign config does" yes "$([ "$(changed)" -gt 0 ] && echo yes || echo no)"
was=$(changed)
quiet generate_telemt_config
check "and that is not forgotten" "$was" "$(changed)"

echo "Lists of a slave"
printf 'secrets.conf\nbanlist.conf\nvouchers.conf\npools.conf\nsecrets_tags.conf\n' > "$INSTALL_DIR/.replicated_files"
REPLICATION_ROLE=slave
quiet save_settings
quiet ban_ip 198.51.100.9
check "a ban is refused" "1 no" "$? $(has 198.51.100.9 "$BANLIST_FILE")"
quiet voucher_create 1 1G 5
check "a voucher is refused" "1 no" "$? $(has MTP- "$VOUCHERS_FILE")"
quiet run_pool create family 10G
check "a pool is refused" 1 "$?"
quiet secret_tag a vip
check "a tag is refused" "1 no" "$? $(has vip "$INSTALL_DIR/secrets_tags.conf")"
quiet template_save small 1 1 1G
check "a list that the master does not have can be used" "0 yes" "$? $(has '^small' "$INSTALL_DIR/templates.conf")"
template_save small 1 1 1G > "$OUT" 2>&1
check "with a warning" yes "$(has 'replication slave' "$OUT")"
printf 'old|%s|1|false|0|0|0|0||\n' "$(key 9)" >> "$SECRETS_FILE"
load_secrets
quiet secret_purge_disabled --force
check "purge-disabled fails when nothing was removed" 1 "$?"
grep -v '^old|' "$SECRETS_FILE" > "$TEST_ROOT/s"; cat "$TEST_ROOT/s" > "$SECRETS_FILE"
REPLICATION_ROLE=standalone
quiet save_settings
load_secrets
quiet ban_ip 198.51.100.9
check "a server that is no slave can ban" yes "$(has 198.51.100.9 "$BANLIST_FILE")"

echo "Server with only a WEB endpoint"
get_public_ip() { echo 203.0.113.1; }
PROXY_PORT=4430
quiet save_settings
quiet generate_telemt_config
config="$CONFIG_DIR/config.toml"
cp "$config" "$TEST_ROOT/plain.toml"
check "a normal config does not count" 1 "$(_normal_port_closed; echo $?)"
printf '\n[[server.listeners]]\nip = "127.0.0.1"\nport = 18080\ntransport = "web"\n\n[web]\nenabled = true\n' >> "$config"
check "only WEB listeners: the normal port is closed" 0 "$(_normal_port_closed; echo $?)"
get_proxy_link a > "$OUT" 2> "$TEST_ROOT/err"
check "the link itself stays clean" 1 "$(grep -c . "$OUT")"
check "and a warning names the command" yes "$(has 'web open-port' "$TEST_ROOT/err")"
show_status > "$OUT" 2>/dev/null
check "status says closed" yes "$(has 'closed, WEB only' "$OUT")"
show_status_json > "$OUT" 2>/dev/null
check "also as JSON" yes "$(has '"web_only": true' "$OUT")"
quiet _check_proxy_port 18080
check "the WEB port is no port for normal links" 1 "$?"
printf '\n[[server.listeners]]\nip = "0.0.0.0"\n' >> "$config"
check "a second, normal listener opens it" 1 "$(_normal_port_closed; echo $?)"
check "entries keep their port" "18080 web 127.0.0.1/4430 mtproxy 0.0.0.0/" "$(_engine_listeners | tr '\n' '/')"
printf '[server]\nlisteners = [ { ip = "127.0.0.1", port = 18080, transport = "web" }, { ip = "::", port = 4430 } ]\n' > "$config"
check "also in one line" "18080 web 127.0.0.1/4430 mtproxy ::/" "$(_engine_listeners | tr '\n' '/')"

if command -v python3 >/dev/null 2>&1 &&
   python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    # What an import with v1.5 left behind
    cp "$TEST_ROOT/plain.toml" "$config"
    printf '\n[[server.listeners]]\nip = "127.0.0.1"\nport = 18080\ntransport = "web"\n\n[web]\nenabled = true\n\n[[web.vhosts]]\nhost = "web.example.com"\nprofiles = [ { user = "w1", secret_mode = "dd" } ]\n' >> "$config"
    sed "s/^\[access\.users\]\$/&\nw1 = \"$(key 7)\"/" "$config" > "$TEST_ROOT/w" && cat "$TEST_ROOT/w" > "$config"
    quiet import_web_config import
    check "the WEB config is imported" yes "$([ -f "$CONFIG_DIR/.web-import.json" ] && echo yes || echo no)"
    PROXY_PORT=4431
    quiet save_settings
    quiet generate_telemt_config
    check "the update alone changes nothing" 0 "$(_normal_port_closed; echo $?)"
    cp "$CONFIG_DIR/.web-import.json" "$TEST_ROOT/import"
    (
        is_proxy_running() { return 0; }
        restart_proxy_container() { return 1; }
        quiet cli_main web open-port
    )
    check "an engine that does not start is an error" 1 "$?"
    check "and the import is as before" yes "$(cmp -s "$TEST_ROOT/import" "$CONFIG_DIR/.web-import.json" && echo yes || echo no)"
    quiet cli_main web open-port
    check "web open-port works" 0 "$?"
    check "the port for normal links is in the config" yes "$(_engine_listeners | grep -c '^4431 mtproxy 0.0.0.0' | sed 's/^1$/yes/')"
    check "next to the WEB port" yes "$(_engine_listeners | grep -c '^18080 web' | sed 's/^1$/yes/')"
    check "WEB users stay" yes "$(has "$(key 7)" "$config")"
    PROXY_PORT=4432
    quiet save_settings
    quiet generate_telemt_config
    check "it follows a port change" "4432 18080" "$(echo $(_primary_ports))"
    quiet cli_main web open-port
    check "a second time does no harm" 0 "$?"
else
    echo "  SKIP  web open-port (needs Python with a TOML reader and tomli-w)"
fi

echo
echo "Ran $TESTS_RUN checks, $TESTS_FAILED failed"
[ "$TESTS_FAILED" -eq 0 ]
