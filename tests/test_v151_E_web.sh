#!/bin/bash
# A WEB endpoint must never close the port of the normal links: not when it is prepared,
# applied or imported, and not after a later port change.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

if ! command -v python3 >/dev/null 2>&1 ||
   ! python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    echo "SKIP: Python with a TOML reader and tomli-w is required"
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/server" CONFIG_DIR="$TEST_ROOT/server/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"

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
has() { if grep -c -- "$1" "$2" >/dev/null 2>&1; then echo yes; else echo no; fi; }
there() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }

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

echo "WEB endpoint next to the normal port"

config="$CONFIG_DIR/config.toml"
state="$CONFIG_DIR/.web-import.json"
endpoint=(proxy.example.com 1.1.1.1 127.0.0.1 127.0.0.1 http://127.0.0.1:18081)
# Prints "<address>:<port>" of every listener for normal links. The engine uses
# server.port on the listen addresses only while there are no listeners at all.
native() {
    python3 -I - "$1" <<'PY'
import sys
from pathlib import Path
try:
    import tomllib
except ImportError:
    import tomli as tomllib
server = tomllib.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))["server"]
listeners = server.get("listeners") or [{"ip": server.get("listen_addr_ipv4", "0.0.0.0")}]
print(" ".join(f'{x["ip"]}:{x.get("port", server["port"])}' for x in listeners if x.get("transport") != "web"))
PY
}

secret_add a "$(key 1)" true >/dev/null 2>&1
PROXY_PORT=4430
quiet save_settings
quiet generate_telemt_config
cp "$config" "$TEST_ROOT/plain.toml"

quiet cli_main web prepare "${endpoint[@]}" first
dir=$(find "$CONFIG_DIR" -name '.web-prepare-*' | head -1)
check "a prepared config keeps the normal port" yes "$(native "$dir/config.toml" | grep -c '0.0.0.0:4430' | sed 's/^1$/yes/')"

# A user that is added between prepare and apply must not get lost
secret_add later "$(key 2)" true >/dev/null 2>&1
quiet generate_telemt_config
quiet cli_main web apply "$dir"
check "web apply works" 0 "$?"
check "the endpoint is in the config" yes "$(has '^host = "proxy.example.com"' "$config")"
check "and imported" yes "$(there "$state")"
check "the normal port is still there" yes "$(native "$config" | grep -c '0.0.0.0:4430' | sed 's/^1$/yes/')"
check "a user added after prepare is still there" yes "$(has "^later = \"$(key 2)\"" "$config")"
quiet cli_main web apply "$dir"
check "a second apply is refused" 1 "$?"

PROXY_PORT=4431
quiet save_settings
quiet generate_telemt_config
check "the normal links follow a port change" yes "$(native "$config" | grep -c '0.0.0.0:4431' | sed 's/^1$/yes/')"
check "and leave the old port" no "$(native "$config" | grep -c ':4430' | sed 's/^0$/no/')"
check "the WEB port stays" yes "$(has '^port = 18080' "$config")"

# ── By hand: copy the config, then import ────────────────────
PROXY_PORT=4430
quiet save_settings
rm -f "$state"
cp "$TEST_ROOT/plain.toml" "$config"
quiet cli_main web prepare "${endpoint[@]}" second
for dir in "$CONFIG_DIR"/.web-prepare-*; do ! grep -c '^second = ' "$dir/config.toml" >/dev/null || break; done
cp "$dir/config.toml" "$config"
cp "$config" "$TEST_ROOT/web.toml"
quiet generate_telemt_config
check "an endpoint that is not imported yet is not overwritten" 1 "$?"
check "and stays in the config" yes "$(if cmp -s "$config" "$TEST_ROOT/web.toml"; then echo yes; fi)"

# A config without a listener for normal links, like those from old versions
python3 -I - "$config" <<'PY'
import sys
from pathlib import Path
try:
    import tomllib
except ImportError:
    import tomli as tomllib
import tomli_w
path = Path(sys.argv[1])
data = tomllib.loads(path.read_text(encoding="utf-8"))
data["server"]["listeners"] = [x for x in data["server"]["listeners"] if x.get("transport") == "web"]
path.write_text(tomli_w.dumps(data), encoding="utf-8")
PY
docker() { case "$*" in inspect*State.Pid*) echo $$ ;; *) return 1 ;; esac; }
_pid_listens_on() { [ "$2" = 4430 ]; }
output=$(cli_main web import 2>&1)
check "an import that would close the open port is refused" 1 "$?"
check "the message says how to keep it" yes "$(printf '%s' "$output" | grep -c 'server.listeners' | sed 's/^1$/yes/')"
check "nothing is imported" no "$(there "$state")"
docker() { return 1; }
output=$(cli_main web import 2>&1)
check "an import while the proxy is stopped gives a warning" yes "$(printf '%s' "$output" | grep -c 'WARNING' | sed 's/^1$/yes/')"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
