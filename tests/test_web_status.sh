#!/bin/bash
# WEB discovery uses the same CLI path as a real installation.
set -eo pipefail

if ! command -v python3 >/dev/null 2>&1 ||
   ! python3 -I -c 'import importlib.util; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    echo "SKIP: Python with tomllib or tomli is required"
    exit 0
fi

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
test_dir=$(mktemp -d)
export INSTALL_DIR="$test_dir"
export CONFIG_DIR="$test_dir"
MTPROXYMAX_SOURCE_ONLY=true source "$repo/mtproxymax.sh"
trap 'rm -rf "$test_dir"' EXIT
config="$CONFIG_DIR/config.toml"

contains() {
    if [[ "$output" != *"$1"* ]]; then
        printf 'Expected WEB status to include %s\n' "$1" >&2
        exit 1
    fi
}

if output=$(cli_main web status 2>&1); then
    echo "WEB status unexpectedly succeeded without a config" >&2
    exit 1
fi
contains 'Cannot read Telemt configuration'

printf '[server]\nport = 443\n' > "$config"
output=$(cli_main web status)
contains 'WEB proxy is not configured.'
echo '  PASS  missing config and existing native-only installations'

cat > "$config" <<'TOML'
[access.users]
web-test = "11111111111111111111111111111111"

[server.api]
auth_header = "Bearer status-test-token"

[[server.listeners]]
ip = "0.0.0.0"
port = 443

[[server.listeners]]
ip = "127.0.0.1"
port = 18080
transport = "web"

[[server.listeners]]
ip = "::1"
port = 18081
transport = "web"

[web]
enabled = true
carrier = "https"
carriers = ["websocket", "websocket-lanes"]

[[web.vhosts]]
host = "proxy.example.com"
base_path = "telegram/web"

[[web.vhosts.profiles]]
user = "web-test"
secret_mode = "dd"

[[web.vhosts]]
hosts = ["other.example.com", "alias.example.com"]

[[web.vhosts.profiles]]
user = "missing-test-user"
secret_mode = "plain"
TOML
cp "$config" "$test_dir/before.toml"
output=$(cli_main web status)
contains 'WEB proxy configuration (on disk)'
contains 'Enabled: yes'
contains 'Carrier: https'
contains 'Carrier candidates: websocket, websocket-lanes'
contains 'WEB listener: 127.0.0.1:18080'
contains 'WEB listener: [::1]:18081'
contains 'proxy.example.com  path=/telegram/web'
contains 'other.example.com, alias.example.com  path=/'
contains 'Profile: web-test  secret mode=dd  access user=present'
contains 'Profile: missing-test-user  secret mode=plain  access user=missing'
if [[ "$output" == *'11111111111111111111111111111111'* ||
      "$output" == *'status-test-token'* || "$output" == *'0.0.0.0:443'* ]]; then
    echo 'WEB status exposed a credential or included the native listener' >&2
    exit 1
fi
cmp "$config" "$test_dir/before.toml"
echo '  PASS  listener and profile discovery preserves the config and omits credentials'

printf '[web]\nenabled = false\n' > "$config"
output=$(cli_main web status)
contains 'Enabled: no'
contains 'WEB listener: none configured'

printf '[web]\nhosts = "bad"\nenabled = ["wrong type"]\n' > "$config"
if output=$(cli_main web status 2>&1); then
    echo "WEB status unexpectedly accepted an invalid field" >&2
    exit 1
fi
contains 'Unexpected WEB structure'

printf '[web]\nsecret = "malformed-private-value\n' > "$config"
if output=$(cli_main web status 2>&1); then
    echo "WEB status unexpectedly accepted invalid TOML" >&2
    exit 1
fi
contains 'Cannot parse Telemt configuration as TOML'
if [[ "$output" == *'malformed-private-value'* ]]; then
    echo 'WEB status exposed source text from invalid TOML' >&2
    exit 1
fi
echo '  PASS  disabled WEB and sanitized configuration errors'
