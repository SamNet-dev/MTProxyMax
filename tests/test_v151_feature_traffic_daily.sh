#!/bin/bash
# Traffic per day: the days get exactly what the totals get, from the manager and from the
# background service, and lose nothing in resets, restarts, renames or on a full disk.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ] ||
    { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]:-0}" -lt 2 ]; }; then
    echo "SKIP: bash 4.2+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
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
quiet() { "$@" </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }
RS="$INSTALL_DIR/relay_stats" NOW="$INSTALL_DIR/relay_stats/daily_traffic_now" DONE="$INSTALL_DIR/relay_stats/daily_traffic"
printf -v TODAY '%(%Y-%m-%d)T' -1

# A pretend engine: ENGINE holds "user in out" lines, STARTED its start time, ANSWER the exit
# code of curl
ENGINE="" STARTED=t1 ANSWER=0
check_root() { :; }
docker() { [ "$1" = inspect ] && echo "$STARTED"; }
curl() {
    local u i o
    case "$*" in *:9090/*) ;; *) return 1 ;; esac
    echo "telemt_uptime_seconds 5"
    while read -r u i o; do
        [ -z "$u" ] || printf 'telemt_user_octets_from_client_total{user="%s"} %s\ntelemt_user_octets_to_client_total{user="%s"} %s\n' "$u" "$i" "$u" "$o"
    done <<< "$ENGINE"
    return "$ANSWER"
}
is_proxy_running() { return 0; }
telegram_service_running() { return 0; }
reload_proxy_config() { :; }
get_public_ip() { return 1; }
# "in out" of user $1 ("*": everybody) over all days
sum() { cat "$DONE" "$NOW" 2>/dev/null | awk -F'|' -v u="$1" '($1 "") == u { i += $3; o += $4 } END { printf "%.0f %.0f\n", i, o }'; }
quota() { awk -F'|' -v u="$1" '$1 == u { n = $2 + $3 } END { print n + 0 }' "$RS/user_traffic"; }

echo "Traffic per day"
save_settings
secret_add alice "$(key 1)" true >/dev/null 2>&1
secret_add bob "$(key 2)" true >/dev/null 2>&1

# The first count after an update: weeks of traffic, and nobody knows the days
ENGINE=$'alice 70 700\nbob 5 50'
quiet flush_traffic_to_disk
check "the first count goes to the total" "75|750" "$(cat "$RS/cumulative_traffic")"
check "and to the quota" 770 "$(quota alice)"
check "but to no day" "0 0|0 0" "$(sum '*')|$(sum alice)"
check "which is known from now on" "*|$TODAY|0|0" "$(cat "$NOW")"
ENGINE=$'alice 71 703\nbob 5 50'
quiet flush_traffic_to_disk
check "the next one does" "1 3|1 3" "$(sum '*')|$(sum alice)"
rm -f "${RS:?}"/*traffic*
: > "$RS/server_traffic_snapshot"

ENGINE=$'alice 10 100\nbob 1 5'
quiet flush_traffic_to_disk
check "a flush counts for the user" "10 100" "$(sum alice)"
check "and for the server" "11 105" "$(sum '*')"
check "on the present day" "$TODAY" "$(cut -d'|' -f2 "$NOW" | sort -u)"
quiet flush_traffic_to_disk
check "nothing counts twice" "11 105" "$(sum '*')"
STARTED=t2 ENGINE=$'alice 20 300\nbob 0 0'
quiet flush_traffic_to_disk
check "a new engine starts at 0" "30 400" "$(sum alice)"
ENGINE=$'alice 25 350\nbob 0 0'
quiet secret_reset_traffic alice
check "a reset keeps the day, with the traffic since the last count" "35 450" "$(sum alice)"
check "while the quota starts at 0" "0" "$(quota alice)"
ENGINE=$'alice 26 351\nbob 0 7'
quiet secret_reset_traffic all
check "so does a reset of everybody" "37 463" "$(sum '*')"

# Free hours: not in the quota, but in the day
free=$(declare -f _in_free_window)
_in_free_window() { return 0; }
ENGINE=$'alice 27 361\nbob 0 7'
quiet flush_traffic_to_disk
check "free hours count for the day" "37 461" "$(sum alice)"
check "and not for the quota" "0" "$(quota alice)"
eval "$free"

# ── The engine forgets users who were idle for 24 hours ──────
total() { tr '|' ' ' < "$RS/cumulative_traffic"; }
live() { _METRICS_CACHE=""; get_cumulative_proxy_stats | cut -d' ' -f1,2; }
STARTED=t3 ENGINE=$'alice 1000 5000\nbob 2000 6000\nold 300 400'
quiet flush_traffic_to_disk
days=$(sum '*') all=$(total)
plus() { echo "$1 $2" | awk -v i="$3" -v o="$4" '{ printf "%.0f %.0f\n", $1 + i, $2 + o }'; }
ENGINE=$'alice 1001 5010\nold 300 400'
# shellcheck disable=SC2086
check "the shown total after the engine forgot a user" "$(plus $all 1 10)" "$(live)"
quiet flush_traffic_to_disk
# shellcheck disable=SC2086
check "the day gets only what is new" "$(plus $days 1 10)" "$(sum '*')"
# shellcheck disable=SC2086
check "so does the total" "$(plus $all 1 10)" "$(total)"
ENGINE=$'alice 9001 9010\nbob 7 8'
quiet flush_traffic_to_disk
# shellcheck disable=SC2086
check "also when the sum grows, and the user comes back" "$(plus $days 8008 4018)" "$(sum '*')"
check "a removed user the engine still knew counted once" "$(total)" "$(live)"
days=$(sum '*') u=$(sum alice)
ENGINE='bob 7 8' ANSWER=28
quiet flush_traffic_to_disk
ENGINE=$'alice 9001 9010\nbob 7 8' ANSWER=0
quiet flush_traffic_to_disk
check "half an answer changes nothing" "$days $u" "$(sum '*') $(sum alice)"
rm -f "$RS/server_traffic_snapshot"
ENGINE=$'alice 9002 9012\nbob 7 8'
quiet flush_traffic_to_disk
# shellcheck disable=SC2086
check "the first count after an update goes on" "$(plus $days 1 2)" "$(sum '*')"
ENGINE=$'alice 9003 9013\nbob 7 8'
quiet run_traffic_reset_global --force
ENGINE='bob 8 8'
quiet flush_traffic_to_disk
check "a reset total starts at 0" "1 0" "$(total)"
# shellcheck disable=SC2086
check "and the day goes on" "$(plus $days 3 3)" "$(sum '*')"

# ── Renames and removed users ────────────────────────────────
printf 'alice|2026-01-05|1|2\nbob|2026-01-05|3|4\ncarol|2026-01-05|100|100\n*|2026-01-05|104|106\n' > "$DONE"
quiet secret_rename alice carol
check "a new name takes the days along" 1 "$(grep -c '^carol|2026-01-05|1|2$' "$DONE")"
check "and leaves none behind" "0 0" "$(sum alice)"
load_secrets
before=$(sum '*')
quiet secret_remove bob true
check "a removed user is gone" "0 0" "$(sum bob)"
check "the server total stays" "$before" "$(sum '*')"
load_secrets
before=$(ls -i "$DONE")
quiet secret_add dave "$(key 4)" true
check "a new user does not rewrite the history" "$before" "$(ls -i "$DONE")"

# ── The sweep closes the days ────────────────────────────────
printf 'carol|2026-01-05|1|2\n*|2026-01-05|1|2\n' > "$DONE"
printf 'carol|2026-01-06|5|6\n*|2026-01-06|5|6\ncarol|2026-01-05|1|1\n*|%s|7|8\ncarol|%s|7|8\nbad row\nx|y|z|1\n' "$TODAY" "$TODAY" > "$NOW"
all=$(sum carol)
_daily_close
check "the days that are over move" "carol|2026-01-06|5|6" "$(grep '^carol|2026-01-06' "$DONE")"
check "a day that comes again is added up" "carol|2026-01-05|2|3" "$(grep '^carol|2026-01-05' "$DONE")"
check "only today is left" "$TODAY" "$(cut -d'|' -f2 "$NOW" | sort -u)"
check "nothing got lost" "$all" "$(sum carol)"
check "broken rows are dropped" 0 "$(grep -c -e bad -e 'x|y' "$DONE")"
cp "$DONE" "$TEST_ROOT/done"
_daily_close
check "a second time changes nothing" same "$(cmp -s "$DONE" "$TEST_ROOT/done" && echo same)"

for m in 01 02 03 04; do for d in $(seq -w 1 28); do printf '*|2025-%s-%s|1|1\n' "$m" "$d"; done; done > "$DONE"
printf '*|2026-01-07|1|1\n' > "$NOW"
_daily_close
check "90 days are kept" 90 "$(grep -c . "$DONE")"
check "the newest ones" "2025-01-24 2026-01-07" "$(cut -d'|' -f2 "$DONE" | sort | sed -n '1p;$p' | tr '\n' ' ' | sed 's/ $//')"

cp "$DONE" "$TEST_ROOT/done"; printf '*|2026-01-08|1|1\n' > "$NOW"; cp "$NOW" "$TEST_ROOT/now"
(_write_file_checked() { return 1; }; _daily_close) >/dev/null 2>&1
check "a full disk is reported" 1 "$?"
check "and changes neither file" same "$(cmp -s "$DONE" "$TEST_ROOT/done" && cmp -s "$NOW" "$TEST_ROOT/now" && echo same)"

# ── What the command shows ───────────────────────────────────
printf '*|2026-01-05|10|100\ncarol|2026-01-05|10|90\ngone|2026-01-05|1|2\n' > "$DONE"
printf '*|%s|1024|1048576\ncarol|%s|1024|1048576\n' "$TODAY" "$TODAY" > "$NOW"
out=$(cli_main traffic daily 2>&1)
check "the table: exit code" 0 "$?"
check "shows today" 1 "$(printf '%s\n' "$out" | grep -c "$TODAY")"
if command -v python3 >/dev/null 2>&1; then
    json() { local j="$1"; shift; cli_main traffic daily --json "$@" 2>/dev/null | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print(eval(sys.argv[1], {"d": d}))' "$j"; }
    check "JSON for today" "(1048576, 1024)" "$(json 'd["download"],d["upload"]' --days 1)"
    check "JSON for a user" "carol" "$(json 'd["user"]' carol)"
fi
for bad in "nobody" "--days 0" "--days 91" "--days x" "--days" "--what" "a b" "a|b"; do
    # shellcheck disable=SC2086
    cli_main traffic daily $bad >/dev/null 2>&1
    check "refused: traffic daily ${bad}" 1 "$?"
done
rm -f "${DONE:?}" "${NOW:?}"
cli_main traffic daily >/dev/null 2>&1
check "no numbers yet is not an error" 0 "$?"
run_traffic_daily() { echo "shown"; }
check "the end of the input cancels the menu page" 0 "$(_daily_traffic_page < /dev/null 2>/dev/null | grep -c shown)"

# ── The background service ───────────────────────────────────
quiet telegram_generate_service_script
FNS="$TEST_ROOT/daemon.sh"
sed '/^# Main loop/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh" > "$FNS"
rm -f "${RS:?}"/*traffic*
(
    TESTS_FAILED=0
    # shellcheck disable=SC1090
    source "$FNS" >/dev/null 2>&1
    set +e
    _in_free_window() { return 1; }
    load_traffic
    ENGINE=$'carol 70 700\ndave 5 50' STARTED=s0 _bucket_in=0 _bucket_out=0
    update_traffic
    check "the first count of the service goes to the total" "75 750" "$(total)"
    check "and to no day or hour" "0 0 0 0 0" "$(sum '*') $(sum carol) $_bucket_in"
    rm -f "${RS:?}"/*traffic*
    : > "$RS/server_traffic_snapshot"
    _cum_in=0 _cum_out=0 _prev_total_in=0 _prev_total_out=0
    load_traffic
    ENGINE=$'carol 10 100\ndave 1 5' STARTED=s1
    update_traffic
    check "the service counts for the user" "10 100" "$(sum carol)"
    check "and for the server" "11 105" "$(sum '*')"
    good=$(declare -f _write_file_checked)
    _write_file_checked() { return 1; }
    ENGINE=$'carol 11 101\ndave 1 5'
    update_traffic 2>/dev/null
    check "a full disk leaves the file as it was" "10 100" "$(sum carol)"
    ENGINE=$'carol 12 102\ndave 1 5'
    update_traffic 2>/dev/null
    eval "$good"
    ENGINE=$'carol 13 103\ndave 1 5'
    update_traffic
    check "and nothing is lost when there is room again" "13 103" "$(sum carol)"
    check "the days and the total agree" "$(total)" "$(sum '*')"
    ENGINE='dave 2 5'
    update_traffic
    check "a user the engine forgot does not count again" "15 108" "$(sum '*')"
    ENGINE=$'carol 20 200\ndave 2 5'
    update_traffic
    check "and counts from 0 when he is back" "35 308 33 303" "$(sum '*') $(sum carol)"
    ENGINE='dave 2 5' ANSWER=28
    update_traffic
    ENGINE=$'carol 20 200\ndave 2 5' ANSWER=0
    update_traffic
    check "half an answer changes nothing in the service" "35 308 33 303" "$(sum '*') $(sum carol)"
    ENGINE='dave 3 5'
    load_traffic
    update_traffic
    check "the service knows it again after a restart" "36 308 36 308" "$(sum '*') $(total)"
    exit $((TESTS_FAILED > 0))
) || TESTS_FAILED=$((TESTS_FAILED + 1))
TESTS_RUN=$((TESTS_RUN + 11))

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
