#!/bin/bash
# User commands: creating with limits, import, archive, purge, menus, directions and
# honest answers for wrong input.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/main"
export CONFIG_DIR="$INSTALL_DIR/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"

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

METRICS="$TEST_ROOT/metrics"
RESTARTS=0
RELOADS=0
check_root() { :; }
docker() { return 1; }
curl() { case "$*" in */metrics*) cat "$METRICS" 2>/dev/null ;; *) return 1 ;; esac; }
_fetch_metrics() { [ -s "$METRICS" ] && cat "$METRICS"; }
is_proxy_running() { return 0; }
proxy_state() { echo running; }
restart_proxy_container() { RESTARTS=$((RESTARTS + 1)); return 0; }
reload_proxy_config() { RELOADS=$((RELOADS + 1)); return 0; }
get_public_ip() { echo 203.0.113.1; }
get_proxy_uptime() { echo 60; }
clear_screen() { :; }
press_any_key() { :; }
qrencode() { return 1; }
# The real one drops input that is already there
read_choice() { local c; read -r c; echo "${c:-${2:-}}"; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
cli() { cli_main "$@" </dev/null 2>&1; local rc=$?; set +e; load_secrets; return "$rc"; }
key() { printf '%032x' "$1"; }
names() { grep -v '^#' "$SECRETS_FILE" | cut -d'|' -f1 | tr '\n' ' '; }
field() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f"$2"; }
users() {
    local l n=0
    echo "# header" > "$SECRETS_FILE"
    for l in "$@"; do n=$((n + 1)); echo "${l}|$(key $n)|1700000000|true|0|0|0|0||" >> "$SECRETS_FILE"; done
    load_secrets
}
printf "PROXY_PORT='443'\nPROXY_DOMAIN='cover.example'\n" > "$SETTINGS_FILE"
load_settings

echo "User commands"

# ── A user is created with its limits, or not at all ─────────
users a
quiet template_save gold 50 5 10G 30
quiet cli secret add t1 --template gold
check "a template with days gives the user an expiry" "50 5 10737418240 $(_utc_now_plus $((30 * 86400)) +%Y-%m-%d)" "$(field t1 5) $(field t1 6) $(field t1 7) $(field t1 8 | cut -dT -f1)"
quiet cli secret add t2 --template nothere; rc=$?
check "a missing template creates no user" "1 a t1 " "$rc $(names)"
quiet run_guest g1 99999999d; rc=$?
check "an impossible guest duration creates no user" "1 a t1 " "$rc $(names)"
quiet run_guest g1 08h; rc=$?
check "a guest for 08h works" "0 a t1 g1 " "$rc $(names)"
run_onboard_wizard o1 >/dev/null 2>&1 <<< $'2\n5X\n30'; rc=$?
load_secrets
check "onboarding with a wrong quota creates no user" "1 a t1 g1 " "$rc $(names)"
run_onboard_wizard o1 >/dev/null 2>&1 <<< $'1\n5G\n30'; rc=$?
check "onboarding sets the limits" "0 9 5368709120" "$rc $(field o1 5) $(field o1 7)"
quiet voucher_create 1 1G 30
sed -i 's/|30|15|/|99999999|15|/' "$VOUCHERS_FILE"
code=$(cut -d'|' -f1 "$VOUCHERS_FILE")
quiet voucher_redeem "$code" v1; rc=$?
check "a voucher that cannot work creates no user" "1 a t1 g1 o1 ACTIVE" "$rc $(names)$(cut -d'|' -f7 "$VOUCHERS_FILE")"

# ── Labels and wrong input ───────────────────────────────────
users a b
quiet cli secret add --no-such-option; rc=$?
check "an option is not a user name" "1 a b " "$rc $(names)"
quiet cli secret add --help; rc=$?
check "asking for help creates no user" "0 a b " "$rc $(names)"
quiet cli secret rename a -x; rc=$?
check "nor a new name" "1 a b " "$rc $(names)"
quiet cli secret sort bogus; rc1=$?
quiet cli secret untag nobody; rc2=$?
quiet cli template delete nothere; rc3=$?
quiet cli export-report pdf "$TEST_ROOT/r.pdf"; rc4=$?
check "sort, untag, template delete and export-report report errors" "1 1 1 1" "$rc1 $rc2 $rc3 $rc4"
check "no file with a wrong name" "no" "$([ -e "$TEST_ROOT/r.pdf" ] && echo yes || echo no)"
out=$(cli secret tags a)
check "secret tags shows no escape codes as text" 0 "$(grep -c '033' <<< "$out")"
SECRETS_NOTES[0]=$'bell\a and esc\e'
save_secrets
check "a control character in a note keeps the JSON valid" 0 "$(secret_export_json | tr -d '\n' | grep -c '[[:cntrl:]]')"

# ── Import ───────────────────────────────────────────────────
users a
cat > "$TEST_ROOT/in.csv" <<CSV
c1,$(key 21),true,5,2,1G,2030-01-31,"family, 3 phones"
c2,$(key 22),true,5,2,5X,0,typo
c3|$(key 23)|true|0|0|500M|0|a, b|
CSV
out=$(secret_import "$TEST_ROOT/in.csv" 2>&1)
check "import reads sizes with a unit" "1073741824 524288000" "$(field c1 7) $(field c3 7)"
check "a quoted comma stays in the note" "family, 3 phones" "$(field c1 9)"
check "a comma in a line with | stays as well" "a, b" "$(field c3 9)"
check "a wrong quota does not become unlimited" "a c1 c3 " "$(names)"
check "and the import says so" 1 "$(grep -c '1 row(s) could not be read' <<< "$out")"

# ── Archive ──────────────────────────────────────────────────
users a t
quiet secret_archive t
quiet secret_add t "$(key 50)"
quiet secret_archive t
quiet secret_unarchive t
check "unarchive restores the latest" "$(key 50)" "$(field t 2)"
check "and keeps the older one in the archive" "$(key 2)" "$(cut -d'|' -f2 "$INSTALL_DIR/secrets_archive.conf")"

# ── Purge ────────────────────────────────────────────────────
users a b
quiet secret_toggle b disable
RESTARTS=0 RELOADS=0
quiet secret_purge_disabled
check "purge does not restart the proxy" "a 0 1" "$(names)$RESTARTS $RELOADS"

# ── Menus: a number that is also a name ──────────────────────
users q1 3 q3 q4
menu() { show_secrets_menu >/dev/null 2>&1; }
menu <<< $'8\n3\nhello\n0\n'
load_secrets
check "a user named 3 can be chosen in the menu" "hello" "$(field 3 9)"
menu <<< $'8\n4\nrow\n0\n'
load_secrets
check "other numbers are rows" "row" "$(field q4 9)"

# ── Down is what the user received ───────────────────────────
users up
printf 'telemt_user_octets_from_client_total{user="up"} 5242880\ntelemt_user_octets_to_client_total{user="up"} 1048576\ntelemt_user_connections_current{user="up"} 1\n' > "$METRICS"
view() { "$@" 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -c "$want"; }
want='1.00 MB *5.00 MB'
check "secret stats" 1 "$(view secret_stats)"
check "connections" 1 "$(view show_connections)"
want='↓ 1.00 MB *↑ 5.00 MB'
check "secret top" 1 "$(view secret_top)"
check "secret info" 1 "$(view secret_info up)"
check "uptime" 1 "$(view show_uptime_oneliner)"
check "traffic" 2 "$(view cli traffic)"
check "metrics" 1 "$(view show_metrics)"
check "status" 1 "$(view show_status)"
check "JSON fields keep their meaning" 1 "$(show_status_json 2>/dev/null | grep -A3 '"label": "up"\|"up"' | grep -c '"traffic_in": 5242880')"

# ── verify ───────────────────────────────────────────────────
users a b
sed -i 's/|true|/|false|/' "$SECRETS_FILE"
load_secrets
out=$(run_verify 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep "active secret")
check "verify does not call disabled users active" 0 "$(grep -c '✓' <<< "$out")"
users a
SECRETS_EXPIRES[0]="2020-01-31T23:59:59Z"
out=$(run_verify 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep "active secret")
check "nor expired ones" 0 "$(grep -c '✓' <<< "$out")"

# ── Helpers ──────────────────────────────────────────────────
got="" want=""
for b in 0 1 1023 1024 1536 1048575 1048576 5368709120 1099511627776 123456789012345; do
    got+="$(format_bytes "$b"),"
done
check "format_bytes" "0 B,1 B,1023 B,1.0 KB,1.5 KB,1024.0 KB,1.00 MB,5.00 GB,1.00 TB,112.28 TB," "$got"
got=""
for d in 2026-12-26T00:00:00Z 2026-12-27T00:00:01Z 2027-03-01 2028-03-01 2020-01-01 0; do
    _days_left "$d" 1798243200
    got+="${_DAYS_LEFT:-x} "
done
check "_days_left" "-1 1 65 431 -1 x " "$got"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
