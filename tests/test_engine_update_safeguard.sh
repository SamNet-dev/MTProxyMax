#!/bin/bash
# An update must not stop a working proxy: the real self_update and its second half
# (_finish_update, run by the new script), with a fake download and a fake engine image.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

SCRIPT="${1:-${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}}"
TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR"
cp "$SCRIPT" "$INSTALL_DIR/mtproxymax"
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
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

_UPDATE_BADGE="$TEST_ROOT/badge"
REMOTE="$TEST_ROOT/remote.sh"
RESTARTS="$TEST_ROOT/restarts"
IMAGE_RESULT=0 ENGINE=3.0.0-0000000 RUNNING=true
check_root() { :; }
flock() { return 0; }
# Gives $REMOTE to `curl ... -o <file> <url>`, and no answer to other requests
curl() {
    local out=""
    while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done
    [ -n "$out" ] && [ -f "$REMOTE" ] && cp "$REMOTE" "$out"
}
docker() { return 0; }
get_telemt_version() { echo "$ENGINE"; }
build_telemt_image() { return "$IMAGE_RESULT"; }
is_proxy_running() { [ "$RUNNING" = true ]; }
restart_proxy_container() { echo restart >> "$RESTARTS"; }
ensure_background_service() { return 1; }
telegram_service_running() { return 0; }
update() { echo "$1" | self_update >/dev/null 2>&1; }
engine() { : > "$RESTARTS"; _finish_update </dev/null >/dev/null 2>&1; }
restarts() { grep -c . "$RESTARTS"; }
installed() { cmp -s "$INSTALL_DIR/mtproxymax" "$1" && echo yes || echo no; }

echo "Update"

# ── The engine ───────────────────────────────────────────────
IMAGE_RESULT=1; engine
check "no engine image: the update is an error" 1 "$?"
check "no engine image: the running proxy is not touched" 0 "$(restarts)"
IMAGE_RESULT=0; engine
check "a new engine image: the update works" 0 "$?"
check "a new engine image: the proxy restarts once" 1 "$(restarts)"
RUNNING=false; engine
check "a stopped proxy stays stopped" 0 "$(restarts)"
RUNNING=true ENGINE="${TELEMT_MIN_VERSION}-${TELEMT_COMMIT}"; engine
check "the same engine: no restart" 0 "$(restarts)"

# ── The script ───────────────────────────────────────────────
# A harmless new version, so that its post-update step does nothing on this machine
{
    printf '#!/bin/bash\nVERSION="99.0"\nGITHUB_REPO="SamNet-dev/MTProxyMax"\n[ "$1" = version ] && echo v99.0\n[ "$1" = post-update ] && echo "$*" > "%s/post-update"\nexit 0\n' "$TEST_ROOT"
    awk 'BEGIN { for (i = 0; i < 4000; i++) print "# filler line to pass the size check"; print "# END OF MTPROXYMAX" }'
} > "$REMOTE"
update n
check "without a yes the old script stays" yes "$(installed "$SCRIPT")"
cp "$REMOTE" "$REMOTE.ok"
{ echo if; cat "$REMOTE.ok"; } > "$REMOTE"; update y
check "a broken download is an error" 1 "$?"
check "a broken download is not installed" yes "$(installed "$SCRIPT")"
sed '$d' "$REMOTE.ok" > "$REMOTE"; update y
check "a cut-off download is not installed" yes "$(installed "$SCRIPT")"
mv "$REMOTE.ok" "$REMOTE"; update y
check "with a yes the new script is installed" yes "$(installed "$REMOTE")"
check "the new script finishes the update" "post-update --engine" "$(cat "$TEST_ROOT/post-update" 2>/dev/null)"
check "the old script is in the backups" yes "$(cmp -s "$BACKUP_DIR"/mtproxymax.v* "$SCRIPT" && echo yes)"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
