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
secret_add native-spare 44444444444444444444444444444444 true > /dev/null
generate_telemt_config
# Simulate manual Telemt settings on the deployed primary instance, in a config written
# by v1.5-LTS or older: those had no [server.api] table.
sed -e 's/^use_middle_proxy = true$/use_middle_proxy = false/' -e '/^\[server\.api\]$/,/^enabled = false$/d' "$config" > "$test_dir/manual.toml"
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
chmod 640 "$config"
config_inode=$(python3 -I -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).stat().st_ino)' "$config")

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
cp "$config" "$test_dir/with-native.toml"
cli_main secret remove new-native </dev/null >/dev/null
python3 -I - "$test_dir" "$config_inode" <<'PY'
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
    assert (primary / "config.toml").stat().st_mode & 0o777 == 0o640
assert (primary / "config.toml").stat().st_ino == int(sys.argv[2])

before = tomllib.loads((root / "before.toml").read_text(encoding="utf-8"))
after = tomllib.loads((primary / "config.toml").read_text(encoding="utf-8"))
instance = tomllib.loads((primary / "config-8443.toml").read_text(encoding="utf-8"))
assert after["web"] == before["web"]
# The engine API has no password and lists every key, so it is switched off
assert after["server"].pop("api") == {**before["server"].pop("api"), "enabled": False}
assert after["server"] == before["server"]
assert not after["general"]["use_middle_proxy"]
added = tomllib.loads((root / "with-native.toml").read_text(encoding="utf-8"))
assert added["server"].pop("api")["enabled"] is False
assert added["web"] == before["web"] and added["server"] == before["server"]
assert added["access"]["users"] == {**before["access"]["users"], "new-native": "3" * 32}
assert after["access"]["users"] == before["access"]["users"]
assert "web" not in instance and "web-test" not in instance["access"]["users"]
PY
echo '  PASS  native user creation and removal preserve WEB identity, inode and permissions'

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
# The config is always built from the users on disk
echo "web-test|$native_key|1700000000|true|0|0|0|0|||" >> "$SECRETS_FILE"
if generate_telemt_config > /dev/null 2>&1; then
    echo 'A native secret unexpectedly replaced a WEB credential' >&2
    exit 1
fi
cp "$test_dir/secrets.before" "$SECRETS_FILE"
load_secrets
cmp "$config" "$test_dir/active.toml"
printf 'broken snapshot\n' > "$state"
if cli_main secret remove native </dev/null >/dev/null 2>&1; then
    echo 'Native user removal unexpectedly succeeded with corrupt WEB state' >&2
    exit 1
fi
cmp "$SECRETS_FILE" "$test_dir/secrets.before"
if generate_telemt_config > /dev/null 2>&1; then
    echo 'A corrupt WEB snapshot unexpectedly allowed a live rewrite' >&2
    exit 1
fi
cmp "$config" "$test_dir/active.toml"
echo '  PASS  conflicting credentials and corrupt state cannot overwrite the live config'

# User mutations work against the existing import format and keep the live inode.
cp "$test_dir/state.json" "$state"
is_proxy_running() { return 0; }
_engine_config_in_sync() { return 0; }
docker() { [ "$*" = "kill -s SIGHUP $CONTAINER_NAME" ] && [ "${TEST_WEB_RELOAD_FAIL:-0}" = 0 ]; }
_fetch_metrics() { return 1; }

original_link=$(cli_main web link web-test)
[[ "$original_link" == 'tg://webproxy?server=proxy.example.com%2Ftelegram%2Fweb&secret='* ]]
cli_main web add web-next proxy.example.com
next_link=$(cli_main web link web-next)
if cli_main secret add web-next "$native_key" >/dev/null 2>&1; then
    echo 'Native user creation unexpectedly claimed the new WEB name' >&2
    exit 1
fi
if cli_main web add web-next >/dev/null 2>&1; then
    echo 'WEB user creation unexpectedly reused a name' >&2
    exit 1
fi
if cli_main web rotate native >/dev/null 2>&1 || cli_main web remove native >/dev/null 2>&1; then
    echo 'WEB operation unexpectedly changed an EE credential' >&2
    exit 1
fi
cli_main web setlimit web-test quota 5G
cli_main web setlimit web-test ips 3
cli_main web setlimit web-test expires 2032-05-01
[[ "$(cli_main web info web-test)" == 'web-test||0|true|0|3|5368709120|2032-05-01T23:59:59Z||' ]]
cli_main web disable web-test
generate_telemt_config
[[ "$(cli_main web users)" == *'web-test|disabled'* ]]
[[ "$(cli_main traffic)" == *'[WEB, disabled]'* ]]
cli_main web enable web-test
[[ "$(cli_main web users)" == *'web-test|enabled'* ]]
echo '  PASS  WEB access, quotas and traffic reporting use the imported profiles'

cp "$config" "$test_dir/pre-mutation.toml"
export TEST_WEB_RELOAD_FAIL=1
for action in rotate remove; do
    if cli_main web "$action" web-test >/dev/null 2>&1; then
        echo "WEB $action unexpectedly succeeded after a failed reload" >&2
        exit 1
    fi
    cmp "$config" "$test_dir/pre-mutation.toml"
    cmp "$state" "$test_dir/state.json"
done
unset TEST_WEB_RELOAD_FAIL
[[ "$(cli_main web link web-test)" == "$original_link" ]]
echo '  PASS  failed rotation and removal restore the exact live config'

cli_main web rotate web-test
rotated_link=$(cli_main web link web-test)
[[ "$rotated_link" == 'tg://webproxy?server=proxy.example.com%2Ftelegram%2Fweb&secret='* ]]
[[ "$rotated_link" != "$original_link" ]]
generate_telemt_config
[[ "$(cli_main web link web-test)" == "$rotated_link" ]]
[[ "$(cli_main web link web-next)" == "$next_link" ]]
[[ "$(cli_main web info web-test)" == 'web-test||0|true|0|3|5368709120|2032-05-01T23:59:59Z||' ]]
echo '  PASS  rotation changes the key and preserves both the endpoint and configured limits'

cli_main web remove web-test
generate_telemt_config
[[ "$(cli_main web users)" == 'web-next|enabled' ]]
[[ "$(cli_main web link web-next)" == "$next_link" ]]
python3 -I - "$config" "$config_inode" <<'PY'
import sys
from pathlib import Path
try:
    import tomllib
except ImportError:
    import tomli as tomllib

path = Path(sys.argv[1])
config = tomllib.loads(path.read_text(encoding="utf-8"))
assert path.stat().st_ino == int(sys.argv[2])
assert all(profile["user"] != "web-test" for vhost in config["web"]["vhosts"]
           for profile in vhost["profiles"])
assert all("web-test" not in values for values in config["access"].values() if isinstance(values, dict))
assert config["access"]["users"]["native"] == "1" * 32
PY
cli_main web remove web-next
generate_telemt_config
[[ -z "$(cli_main web users)" ]]
cli_main secret add web-test "$new_key" --no-restart >/dev/null
generate_telemt_config
[[ -z "$(cli_main web users)" ]]
cli_main web add web-next
[[ "$(cli_main web link web-next)" != "$next_link" ]]
cmp "$state" "$test_dir/state.json"
echo '  PASS  removal cannot resurrect an imported key and leaves empty vhosts available for new users'
