#!/bin/bash
# Where the fixes of the fourth round meet: a restart inside a step that does not need the
# start lock, and the regular check that looks at that lock.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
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

START="$INSTALL_DIR/.start.lock"
echo "Fourth round, merged"

if command -v flock >/dev/null 2>&1; then
    # Can somebody else take the lock right now?
    lock_state() { if (exec 7>>"$START"; flock -n 7); then echo free; else echo held; fi; }
    seen() { STATE="${STATE:-}$(lock_state) "; }
    with_restart() { seen; _uninterrupted seen; seen; }

    # ── A restart inside a voucher, a rename or an "instance add" ─
    STATE=""; _uninterrupted --no-lock with_restart
    check "a restart inside another step has the start lock" "free held free " "$STATE"
    STATE=""; _uninterrupted with_restart; seen
    check "a stop inside a restart does not wait for its own lock" "held held held free " "$STATE"
    failing() { return 7; }
    fails_inside() { _uninterrupted failing; }
    _uninterrupted --no-lock fails_inside
    check "and its result comes back" 7 $?

    # ── The regular check looks at the lock while a restart begins ─
    (exec 7>>"$START"; flock 7; sleep 1; echo looked > "$TEST_ROOT/check") &
    sleep 0.3
    STATE=""; seen() { STATE="$(cat "$TEST_ROOT/check" 2>/dev/null) $(lock_state)"; }
    _uninterrupted seen
    wait
    # Without the lock, the check would take the note of this restart for one of a killed one
    check "a restart waits until the regular check has looked" "looked held" "$STATE"
fi

echo ""
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
