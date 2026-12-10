#!/bin/bash
# Provisioning writes a private candidate and leaves the existing EE config intact.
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
docker() { touch "$test_dir/docker-called"; return 1; }

mkdir -p "$CONFIG_DIR"
config="$CONFIG_DIR/config.toml"
cat > "$config" <<'TOML'
[server]
port = 443

[access.users]
native = "01010101010101010101010101010101"
TOML
cp "$config" "$test_dir/original.toml"
printf 'disabled-native|02020202020202020202020202020202|0|false\n' > "$SECRETS_FILE"

endpoint=(proxy.example.com 1.1.1.1 127.0.0.1 127.0.0.1 http://127.0.0.1:18081)
root_output=$(cli_main web prepare "${endpoint[@]}" web-root)
path_output=$(cli_main web prepare "${endpoint[@]}" web-path \
    --carrier websocket --port 18443 --base-path /telegram/WeB)
[[ "$root_output" == *'https://proxy.example.com/ -> http://127.0.0.1:18080'* ]]
[[ "$path_output" == *'https://proxy.example.com/telegram/WeB/ -> http://127.0.0.1:18443'* ]]
[[ "$root_output$path_output" != *'secret='* ]]
cmp "$config" "$test_dir/original.toml"
[ ! -e "$CONFIG_DIR/.web-import.json" ]
[ ! -e "$test_dir/docker-called" ]
echo '  PASS  provisioning leaves the live config, import state and engine untouched'

python3 -I - "$CONFIG_DIR" <<'PY'
import base64
import os
import sys
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

try:
    import tomllib
except ImportError:
    import tomli as tomllib

root = Path(sys.argv[1])
candidates = list(root.glob(".web-prepare-*"))
assert len(candidates) == 2
for candidate in candidates:
    config = tomllib.loads((candidate / "config.toml").read_text(encoding="utf-8"))
    listeners = config["server"]["listeners"]
    assert listeners[0]["web_trusted_proxy_cidrs"] == ["127.0.0.1/32"]
    assert listeners[0]["web_client_ip_source"] == "x_forwarded_for"
    assert config["server"]["port"] == 443
    assert config["access"]["users"]["native"] == "01" * 16
    vhost = config["web"]["vhosts"][0]
    user = vhost["profiles"][0]["user"]
    uri = urlsplit((candidate / "link.txt").read_text(encoding="utf-8").strip())
    assert (uri.scheme, uri.netloc) == ("tg", "webproxy")
    fields = parse_qs(uri.query)
    key = bytes.fromhex(config["access"]["users"][user])
    if user == "web-root":
        assert config["web"]["carrier"] == "https"
        assert "base_path" not in vhost
        assert fields == {"server": ["proxy.example.com"], "secret": ["dd" + key.hex()]}
    else:
        assert config["web"]["carrier"] == "websocket" and listeners[0]["port"] == 18443
        assert vhost["base_path"] == "telegram/WeB"
        assert fields["server"] == ["proxy.example.com/telegram/WeB"]
        assert base64.urlsafe_b64decode(fields["secret"][0] + "====") == b"\x70\xdd" + key
    nginx_context = (candidate / "nginx-http.conf").read_text(encoding="utf-8")
    nginx = (candidate / "nginx-server.conf").read_text(encoding="utf-8")
    caddy = (candidate / "caddy-site.conf").read_text(encoding="utf-8")
    haproxy_frontend = (candidate / "haproxy-frontend.cfg").read_text(encoding="utf-8")
    haproxy_backend = (candidate / "haproxy-backend.cfg").read_text(encoding="utf-8")
    upstream = f"127.0.0.1:{listeners[0]['port']}"
    assert 'map $http_upgrade $mtproxymax_web_connection' in nginx_context
    assert f"proxy_pass http://{upstream};" in nginx
    assert "proxy_set_header X-Forwarded-For $remote_addr;" in nginx
    assert "proxy_read_timeout 75s;" in nginx and "proxy_set_header Upgrade $http_upgrade;" in nginx
    assert f" {upstream} {{" in caddy and "versions 1.1" in caddy
    assert "header_up X-Forwarded-For {http.request.remote.host}" in caddy
    assert "response_header_timeout 75s" in caddy
    assert f"server telemt_web {upstream} proto h1" in haproxy_backend
    assert "http-request set-header X-Forwarded-For %[src]" in haproxy_backend
    assert "timeout server 75s" in haproxy_backend and "timeout tunnel 1h" in haproxy_backend
    if user == "web-path":
        assert 'location ~ "(?-i:^/telegram/WeB(?:/|$))"' in nginx
        assert "^/telegram/WeB([/?]|$)" in caddy
        assert "path -m str /telegram/WeB" in haproxy_frontend
        assert "path_beg /telegram/WeB/" in haproxy_frontend
    else:
        assert "location / {" in nginx and "reverse_proxy 127.0.0.1:" in caddy
        assert "mtproxymax_web_scope" not in haproxy_frontend
    if os.name != "nt":
        assert candidate.stat().st_mode & 0o777 == 0o700
        assert all(path.stat().st_mode & 0o777 == 0o600 for path in candidate.iterdir())
PY
echo '  PASS  default HTTPS and explicit WebSocket produce private files, links and frontend snippets'

reject() {
    local expected="$1" output
    shift
    if output=$(cli_main web prepare "$@" 2>&1); then
        echo 'Invalid WEB preparation unexpectedly succeeded' >&2
        exit 1
    fi
    [[ "$output" == *"$expected"* ]]
}
reject 'Choose a new WEB username' "${endpoint[@]}" native
reject 'Choose a new WEB username' "${endpoint[@]}" disabled-native
reject 'Use / or a WEB path' "${endpoint[@]}" web-fail --base-path '/telegram/../web'
reject 'Use / or a WEB path' "${endpoint[@]}" web-fail --base-path '/telegram//web'
reject 'listener port is already in use' "${endpoint[@]}" web-fail --port 443
reject 'Use a public IP' proxy.example.com 1.1.1.1 0.0.0.0 127.0.0.1 http://127.0.0.1:18081 web-fail
reject 'requires a local TLS frontend' proxy.example.com 1.1.1.1 127.0.0.1 10.1.1.2 http://127.0.0.1:18081 web-fail
: > "$CONFIG_DIR/.web-import.json"
reject 'already contains WEB' "${endpoint[@]}" web-fail
cmp "$config" "$test_dir/original.toml"
candidates=("$CONFIG_DIR"/.web-prepare-*)
[ "${#candidates[@]}" -eq 2 ]
echo '  PASS  rejected names, paths, bind addresses and an existing import create no candidates'
