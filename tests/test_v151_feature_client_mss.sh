#!/bin/bash
# "client-mss tspu-fast" (experimental): tiny packets for the first answer only. Off and tspu
# stay as they were, and extra ports get the same mode.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy"
mkdir -p "$INSTALL_DIR/relay_stats" "$CONFIG_DIR"
SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
trap 'rm -rf "${T:?}"' EXIT # the script has set one of its own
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$3" ;; *) check "$1" no no ;; esac; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

check_root() { :; }
docker() { :; }
is_proxy_running() { return 1; }
get_public_ip() { echo 203.0.113.9; }

save_settings >/dev/null
printf 'ann|0123456789abcdef0123456789abcdef|1700000000|true|0|0|0|0||\n' > "$SECRETS_FILE"
mss() { grep -n '^client_mss' "$1" | cut -d: -f2- | tr '\n' ';'; }
set_mode() { (set -eo pipefail; cli_main client-mss "$@") > "$T/out" 2>&1 </dev/null; RC=$?; load_settings; generate_telemt_config "$T/c.toml" >/dev/null 2>&1; }

echo "client-mss tspu-fast"
set_mode off
check "off: nothing in the config" "" "$(mss "$T/c.toml")"
cp "$T/c.toml" "$T/off.toml"
set_mode tspu
check "tspu: as before" 'client_mss = "tspu";' "$(mss "$T/c.toml")"
set_mode tspu-fast
check "tspu-fast: exit code" 0 "$RC"
check "tspu-fast: tiny first answer, normal packets after it" 'client_mss = "tspu";client_mss_bulk = "1400";' "$(mss "$T/c.toml")"
check "both are in [server]" "[server]" "$(awk '/^\[/ { s = $1 } /^client_mss_bulk/ { print s }' "$T/c.toml")"
check "it is stored" "CLIENT_MSS='tspu-fast'" "$(grep '^CLIENT_MSS=' "$SETTINGS_FILE")"
has "it says that it is an experiment" "experimental" "$(cat "$T/out")"
CLIENT_MSS=""; load_settings
check "and read again" tspu-fast "$CLIENT_MSS"

_generate_instance_config 8443 9191 >/dev/null 2>&1
check "an extra port gets the same" 'client_mss = "tspu";client_mss_bulk = "1400";' "$(mss "$CONFIG_DIR/config-8443.toml")"

STATUS=$(run_client_mss status | plain)
has "status: mode" "tspu-fast" "$STATUS"
has "status: the config lines" 'client_mss = "tspu" client_mss_bulk = "1400"' "$STATUS"
has "status: experimental" "Experimental" "$STATUS"
has "doctor names it" "tspu-fast" "$(awk '/^show_doctor\(\)|^run_doctor\(\)/,/^}/' "$SCRIPT")"

set_mode tspu_fast
check "a misspelled mode is refused" "1 tspu-fast" "$RC $CLIENT_MSS"
set_mode off
check "off again: the same config as before" "" "$(diff "$T/off.toml" "$T/c.toml" | grep '^[<>]' | grep -v 'Generated:\|no-users.mtproxymax')"
sed -i.bak "s/^CLIENT_MSS=.*/CLIENT_MSS='tspu-fast\"; x'/" "$SETTINGS_FILE"
load_settings
check "a bad value counts as off" "" "$CLIENT_MSS"

# "client-mss" on its own must still work on an old settings file
sed -i.bak "/^CLIENT_MSS=/d" "$SETTINGS_FILE"
CLIENT_MSS=""; load_settings
check "settings of an old version: off" "" "$CLIENT_MSS"

has "help" "tspu-fast" "$(show_cli_help 2>/dev/null)"
eval "$(emit_completion)"
COMP_WORDS=(mtproxymax client-mss tspu-) COMP_CWORD=2; _mtproxymax_completion
check "completion" "tspu-fast" "${COMPREPLY[*]}"

# With an imported WEB config the manager only takes over what it changed itself
if python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    set_mode off
    LIVE="$CONFIG_DIR/config.toml"
    generate_telemt_config >/dev/null 2>&1
    sed -i.bak '/^\[access.users\]/a web-test = "22222222222222222222222222222222"' "$LIVE"
    cat >> "$LIVE" <<'TOML'

[[server.listeners]]
ip = "127.0.0.1"
port = 18080
transport = "web"
web_trusted_proxy_cidrs = ["127.0.0.1/32"]

[web]
enabled = true
carrier = "https"

[[web.vhosts]]
host = "proxy.example.com"
base_path = "telegram/web"
public_addr = "203.0.113.10:443"

[[web.vhosts.profiles]]
user = "web-test"
secret_mode = "dd"
TOML
    (cli_main web import) >/dev/null 2>&1 </dev/null
    check "a WEB config is imported" yes "$([ -f "$CONFIG_DIR/.web-import.json" ] && echo yes || echo no)"
    set_mode tspu-fast; generate_telemt_config >/dev/null 2>&1
    check "tspu-fast with an imported WEB config" 'client_mss = "tspu";client_mss_bulk = "1400";' "$(mss "$LIVE")"
    has "the WEB listener stays" "18080" "$(cat "$LIVE")"
    set_mode tspu; generate_telemt_config >/dev/null 2>&1
    check "back to tspu" 'client_mss = "tspu";' "$(mss "$LIVE")"
    set_mode off; generate_telemt_config >/dev/null 2>&1
    check "back to off" "" "$(mss "$LIVE")"
fi

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
