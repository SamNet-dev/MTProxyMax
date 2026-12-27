#!/bin/bash
# Start the pinned engine image with a config from the real generator and connect to it.
#
# The unit tests check the text of the config. Only the engine itself can say whether it
# accepts that text and lets users in. Needs root, Docker, python3 and access to the
# image registry; use a throw-away machine.
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[ "$(id -u)" -eq 0 ] || { echo "run this as root" >&2; exit 1; }

TEST_ROOT=$(mktemp -d) || exit 1
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
export BIN_FILE="$TEST_ROOT/bin/mtproxymax"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
cp "$ROOT/mtproxymax.sh" "$INSTALL_DIR/mtproxymax"

MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
set +e
CONTAINER_NAME=mtproxymax-handshake-test
trap 'docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1; rm -rf "$TEST_ROOT"' EXIT

FAILED=0
check() {
    if [ "$2" = "$3" ]; then
        printf '  PASS  %s\n' "$1"
    else
        FAILED=$((FAILED + 1))
        printf '  FAIL  %s (want=%q got=%q)\n' "$1" "$2" "$3"
    fi
}
# Firewall rules, kernel settings and messages of the machine stay as they are
apply_host_state() { :; }
telegram_notify_proxy_started() { :; }
_startup_warnings() { :; }
get_public_ip() { return 1; }

PROXY_PORT=18443 PROXY_METRICS_PORT=19090 PROXY_DOMAIN=cloudflare.com
save_settings || exit 1

ALICE=0123456789abcdef0123456789abcdef
BOB=fedcba9876543210fedcba9876543210
secret_add alice "$ALICE" >/dev/null || exit 1
secret_add bob "$BOB" >/dev/null || exit 1

connect() {
    python3 "$ROOT/tests/integration/faketls_client.py" 127.0.0.1 "$PROXY_PORT" \
        "$(build_faketls_secret "$1")" >/dev/null
}
# The engine reads a changed config within a few seconds. $1: 0 = gets in, 1 = does not
wait_for() {
    local _try _rc=9
    for _try in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
        connect "$2"; _rc=$?
        [ "$_rc" -ne "$1" ] || break
        sleep 1
    done
    echo "$_rc"
}

echo "Pinned engine ${TELEMT_MIN_VERSION}-${TELEMT_COMMIT}"
IMAGE="${REGISTRY_IMAGE}:${TELEMT_MIN_VERSION}-${TELEMT_COMMIT}"
LOCAL_IMAGE="${DOCKER_IMAGE_BASE}:${TELEMT_MIN_VERSION}-${TELEMT_COMMIT}"
docker image inspect "$LOCAL_IMAGE" >/dev/null 2>&1 || {
    docker pull -q "$IMAGE" && docker tag "$IMAGE" "$LOCAL_IMAGE"
} || { echo "cannot get ${IMAGE}" >&2; exit 1; }
get_docker_image() { echo "$LOCAL_IMAGE"; }

run_proxy_container
check "the engine starts with the generated config" 0 "$?"
check "alice gets in" 0 "$(wait_for 0 "$ALICE")"
check "bob gets in" 0 "$(wait_for 0 "$BOB")"
check "an unknown key does not get in" 1 "$(connect 00000000000000000000000000000001; echo $?)"
check "the metrics answer on this machine" 0 \
    "$(curl -fsS --max-time 5 -o /dev/null "http://127.0.0.1:${PROXY_METRICS_PORT}/metrics"; echo $?)"

# Changes to users must reach the running engine
STARTED=$(docker inspect -f '{{.State.StartedAt}}' "$CONTAINER_NAME")
secret_toggle bob disable >/dev/null
check "bob does not get in after a disable" 1 "$(wait_for 1 "$BOB")"
secret_rotate alice >/dev/null; load_secrets
NEW=$(awk -F'|' '$1 == "alice" { print $2 }' "$SECRETS_FILE")
check "alice gets in with the new key" 0 "$(wait_for 0 "$NEW")"
check "the old key of alice does not get in" 1 "$(wait_for 1 "$ALICE")"
check "all of this without a restart" "$STARTED" "$(docker inspect -f '{{.State.StartedAt}}' "$CONTAINER_NAME")"

# dd links (no FakeTLS) work only while masking is off. The engine counts who got in.
dd_connections() {
    python3 "$ROOT/tests/integration/faketls_client.py" 127.0.0.1 "$PROXY_PORT" "dd$1"
    sleep 1
    curl -fsS --max-time 5 "http://127.0.0.1:${PROXY_METRICS_PORT}/metrics" |
        awk '/^telemt_user_connections_total\{/ { n += $NF } END { print n + 0 }'
}
restart_proxy_container >/dev/null
check "a dd link does not get in while masking is on" 0 "$(dd_connections "$NEW")"
MASKING_ENABLED=false
save_settings && restart_proxy_container >/dev/null
check "a dd link gets in while masking is off" 1 "$(dd_connections "$NEW")"
check "an unknown dd key does not" 1 "$(dd_connections 00000000000000000000000000000001)"
check "a FakeTLS link still gets in" 0 "$(wait_for 0 "$NEW")"

if [ "$FAILED" -ne 0 ]; then
    echo "--- engine log ---"
    docker logs --tail 40 "$CONTAINER_NAME" 2>&1
fi
[ "$FAILED" -eq 0 ]
