#!/bin/bash
# Regression tests for LXC RAM detection, container resource limits & self-healing (#127).
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_TMPDIR=$(mktemp -d 2>/dev/null || mktemp -d -t 'mtp_test_XXXXXX')
INSTALL_DIR="$TEST_TMPDIR/install"
SETTINGS_FILE="$INSTALL_DIR/settings.conf"
mkdir -p "$INSTALL_DIR"

MTPROXYMAX_SOURCE_ONLY=true source "$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh"
_HOST_STATE_DIR="$TEST_TMPDIR/host"
set +e
trap 'rm -rf "$TEST_TMPDIR"' EXIT

TESTS_RUN=0
TESTS_FAILED=0
PROXY_RUNNING=false

is_proxy_running() {
    [ "$PROXY_RUNNING" = "true" ]
}
check_root() { :; }

assert_eq() {
    local name="$1" want="$2" got="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$got" = "$want" ]; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (got=%q want=%q)\n' "$name" "$got" "$want"
    fi
}

assert_contains() {
    local name="$1" needle="$2" haystack="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if echo "$haystack" | grep -q "$needle"; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (needle=%q not found in output)\n' "$name" "$needle"
    fi
}

echo "LXC RAM Detection & Resource Management Tests (#127)"

# ── 1. RAM Auto-Tune detection in simulated LXCFS container ──
# The real function, with its system paths below a directory of this test
MOCK_ROOT="$TEST_TMPDIR/sysroot"
mkdir -p "$MOCK_ROOT/lxcfs" "$MOCK_ROOT/proc/self" "$MOCK_ROOT/cgroup/lxc/100/app" "$MOCK_ROOT/sysctl.d"
use_mock_root() {
    eval "$(declare -f "$1" | sed -e "s#/var/lib/lxcfs/proc/#${MOCK_ROOT}/lxcfs/#g" \
        -e "s#/proc/#${MOCK_ROOT}/proc/#g" -e "s#/sys/fs/cgroup#${MOCK_ROOT}/cgroup#g")"
}
use_mock_root detect_system_ram_mb
_TUNING_DIR="$MOCK_ROOT/sysctl.d" _HOST_STATE_DIR="$MOCK_ROOT/state"
free() { echo "Mem: 65536 1 1 0 0 1"; }
meminfo() { printf 'MemTotal: %15d kB\nMemFree: 1 kB\n' "$(($1 * 1024))"; }
meminfo 65536 > "$MOCK_ROOT/proc/meminfo"
assert_eq "a server without limits uses its physical RAM" "65536" "$(detect_system_ram_mb)"
meminfo 512 > "$MOCK_ROOT/lxcfs/meminfo"
assert_eq "LXC container ceiling preferred over host physical RAM" "512" "$(detect_system_ram_mb)"
rm "$MOCK_ROOT/lxcfs/meminfo"
echo "0::/lxc/100/app" > "$MOCK_ROOT/proc/self/cgroup"
echo max > "$MOCK_ROOT/cgroup/lxc/100/app/memory.max"
echo $((768 * 1048576)) > "$MOCK_ROOT/cgroup/lxc/100/memory.max"
assert_eq "the limit of a parent cgroup counts" "768" "$(detect_system_ram_mb)"
rm -r "$MOCK_ROOT/cgroup/lxc"; echo max > "$MOCK_ROOT/cgroup/memory.max"

# The tuning must follow the detected size
SYSCTL_LOG="$TEST_TMPDIR/sysctl.log"
# Remembers what is written (-w) and reads it back (-n)
sysctl() {
    echo "$*" >> "$SYSCTL_LOG"
    case "$1" in
        -w) echo "${2#*=}" > "$TEST_TMPDIR/sysctl.${2%%=*}" ;;
        -n) cat "$TEST_TMPDIR/sysctl.$2" 2>/dev/null || echo 1 ;;
    esac
}
for size in 512:8388608 2048:16777216 65536:33554432; do
    : > "$SYSCTL_LOG"
    meminfo "${size%:*}" > "$MOCK_ROOT/proc/meminfo"
    run_ram_tune auto < /dev/null >/dev/null
    assert_eq "ram-tune with ${size%:*} MB sets the buffer limit" "1" \
        "$(grep -c "net.core.rmem_max=${size#*:}$" "$SYSCTL_LOG")"
    assert_eq "ram-tune with ${size%:*} MB keeps it after a reboot" "1" \
        "$(grep -c "^net.core.rmem_max = ${size#*:}$" "$MOCK_ROOT/sysctl.d/99-mtproxymax-ramtune.conf")"
done
unset -f free

# ── 2. Resource Management CLI (mtproxymax resources) ──
# Test initial status
res_status=$(run_resources status)
assert_contains "resources status shows CPU Cores" "CPU Cores:" "$res_status"
assert_contains "resources status shows Memory" "Memory:" "$res_status"

# Test setting limits via CLI
run_resources set 1.5 512m < /dev/null >/dev/null
assert_eq "run_resources set configures PROXY_CPUS" "1.5" "$PROXY_CPUS"
assert_eq "run_resources set configures PROXY_MEMORY" "512m" "$PROXY_MEMORY"
load_settings
assert_eq "PROXY_CPUS persisted in settings.conf" "1.5" "$PROXY_CPUS"
assert_eq "PROXY_MEMORY persisted in settings.conf" "512m" "$PROXY_MEMORY"

# Test clearing limits via 'none'
run_resources set none none < /dev/null >/dev/null
assert_eq "run_resources set none clears PROXY_CPUS" "" "$PROXY_CPUS"
assert_eq "run_resources set none clears PROXY_MEMORY" "" "$PROXY_MEMORY"
load_settings
assert_eq "cleared PROXY_CPUS persisted in settings.conf" "" "$PROXY_CPUS"
assert_eq "cleared PROXY_MEMORY persisted in settings.conf" "" "$PROXY_MEMORY"

# Test 'run_resources clear' command
run_resources set 2 1g < /dev/null >/dev/null
assert_eq "run_resources set 2 1g active" "2" "$PROXY_CPUS"
run_resources clear < /dev/null >/dev/null
assert_eq "run_resources clear resets PROXY_CPUS" "" "$PROXY_CPUS"
assert_eq "run_resources clear resets PROXY_MEMORY" "" "$PROXY_MEMORY"
load_settings
assert_eq "run_resources clear persists empty PROXY_CPUS" "" "$PROXY_CPUS"
assert_eq "run_resources clear persists empty PROXY_MEMORY" "" "$PROXY_MEMORY"

# Test invalid inputs rejected
set_bad_cpu=$(run_resources set abc 512m 2>&1 || true)
assert_contains "invalid CPU input rejected" "Invalid CPU value" "$set_bad_cpu"
set_bad_mem=$(run_resources set 1 invalid_mem 2>&1 || true)
assert_contains "invalid memory input rejected" "Invalid memory value" "$set_bad_mem"

# ── 3. Auto-Healer output, without touching this machine ──
use_mock_root run_heal
PROXY_RUNNING=true
free() { echo "Mem: 1000 1 1 0 0 1"; }
sync() { :; }
ss() { echo "LISTEN 0 1 127.0.0.1:1 0.0.0.0:*"; }
mkdir -p "$MOCK_ROOT/proc/sys/vm"
heal_out=$(run_heal 2>&1)
assert_contains "socket count is cleanly formatted without newline triplets" \
    'Purged Dead Sockets:    0 -> 0                     │' "$heal_out"
ss() { printf 'TIME-WAIT 0 0 1.1.1.1:1 2.2.2.2:2\nTIME-WAIT 0 0 1.1.1.1:1 2.2.2.2:3\n'; }
assert_contains "TIME-WAIT sockets are counted" 'Purged Dead Sockets:    2 -> 2 ' "$(run_heal 2>&1)"

# ── 4. Drop Caches Read-Only Safety Check ──
heal_err=$(run_heal 2>&1 >/dev/null)
assert_eq "without a writable drop_caches there is no error output" "" "$heal_err"
assert_eq "and the file is not created" "no" "$([ -e "$MOCK_ROOT/proc/sys/vm/drop_caches" ] && echo yes || echo no)"
: > "$MOCK_ROOT/proc/sys/vm/drop_caches"
run_heal >/dev/null 2>&1
assert_eq "a writable drop_caches is used" "3" "$(cat "$MOCK_ROOT/proc/sys/vm/drop_caches")"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
