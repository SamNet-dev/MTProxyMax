#!/bin/bash
# Regression coverage for adopting a live Telemt WEB config and regenerating it.
set -eo pipefail

if ! command -v python3 >/dev/null 2>&1 ||
   ! python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    echo "SKIP: Python with a TOML reader and tomli-w is required"
    exit 0
fi

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
test_dir=$(mktemp -d)
export INSTALL_DIR="$test_dir"
export CONFIG_DIR="$test_dir/mtproxy"
MTPROXYMAX_SOURCE_ONLY=true source "$repo/mtproxymax.sh"
trap 'rm -rf "$test_dir"' EXIT

check_root() { :; }
get_public_ip() { printf '203.0.113.10\n'; }
is_proxy_running() { return 1; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
audit_log() { :; }

config="$CONFIG_DIR/config.toml"
state="$CONFIG_DIR/.web-import.json"
native_key=11111111111111111111111111111111
web_key=22222222222222222222222222222222
new_key=33333333333333333333333333333333

secret_add native "$native_key" true > /dev/null
generate_telemt_config
# Simulate manual Telemt settings on the deployed primary instance.
sed 's/^use_middle_proxy = true$/use_middle_proxy = false/' "$config" > "$test_dir/manual.toml"
cat "$test_dir/manual.toml" > "$config"
cat >> "$config" <<'TOML'

[server.api]
auth_header = "Bearer status-test-token"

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

if output=$(cli_main web import --dry-run 2>&1); then
    echo 'Import unexpectedly accepted a missing access user' >&2
    exit 1
fi
[[ "$output" == *'missing or invalid access user'* ]]
[ ! -e "$state" ]
echo '  PASS  import refuses a dangling WEB profile before writing state'

sed "/^\[access.users\]/a web-test = \"$web_key\"" "$config" > "$test_dir/manual.toml"
cat "$test_dir/manual.toml" > "$config"
cp "$config" "$test_dir/before.toml"

output=$(cli_main web import --dry-run)
[[ "$output" == *'Profile: web-test'* && "$output" != *"$web_key"* ]]
[ ! -e "$state" ]
cmp "$config" "$test_dir/before.toml"
cli_main web import
[ -f "$state" ]
cmp "$config" "$test_dir/before.toml"
cp "$state" "$test_dir/state.json"
if cli_main web import >/dev/null 2>&1; then
    echo 'Repeated import unexpectedly replaced the saved snapshot' >&2
    exit 1
fi
cmp "$state" "$test_dir/state.json"
echo '  PASS  preview and import leave the live config intact and preserve the original snapshot'

# The ordinary CLI path updates secrets.conf and then regenerates config.toml.
cli_main secret add new-native "$new_key" > /dev/null
generate_telemt_config "$CONFIG_DIR/config-8443.toml"
python3 -I - "$test_dir" <<'PY'
import os
import sys
from pathlib import Path

try:
    import tomllib
except ImportError:
    import tomli as tomllib

root = Path(sys.argv[1])
primary = root / "mtproxy"
if os.name != "nt":
    assert (primary / ".web-import.json").stat().st_mode & 0o777 == 0o600

before = tomllib.loads((root / "before.toml").read_text(encoding="utf-8"))
after = tomllib.loads((primary / "config.toml").read_text(encoding="utf-8"))
instance = tomllib.loads((primary / "config-8443.toml").read_text(encoding="utf-8"))
assert after["web"] == before["web"]
assert after["server"] == before["server"]
assert not after["general"]["use_middle_proxy"]
assert after["access"]["users"] == {**before["access"]["users"], "new-native": "3" * 32}
assert "web" not in instance and "web-test" not in instance["access"]["users"]
PY
echo '  PASS  normal native user creation keeps the WEB link identity and manual settings'

# A conflicting primary render or a corrupt snapshot must leave the live config readable.
cp "$config" "$test_dir/active.toml"
cp "$SECRETS_FILE" "$test_dir/secrets.before"
if output=$(cli_main secret add web-test "$native_key" 2>&1); then
    echo 'Native user creation unexpectedly claimed the imported WEB name' >&2
    exit 1
fi
[[ "$output" == *'conflicts with an imported WEB access user'* ]]
cmp "$SECRETS_FILE" "$test_dir/secrets.before"
cmp "$config" "$test_dir/active.toml"
SECRETS_LABELS+=("web-test")
SECRETS_KEYS+=("$native_key")
SECRETS_ENABLED+=(true)
if generate_telemt_config > /dev/null 2>&1; then
    echo 'A native secret unexpectedly replaced a WEB credential' >&2
    exit 1
fi
cmp "$config" "$test_dir/active.toml"
printf 'broken snapshot\n' > "$state"
if generate_telemt_config > /dev/null 2>&1; then
    echo 'A corrupt WEB snapshot unexpectedly allowed a live rewrite' >&2
    exit 1
fi
cmp "$config" "$test_dir/active.toml"
echo '  PASS  conflicting credentials and corrupt state cannot overwrite the live config'
