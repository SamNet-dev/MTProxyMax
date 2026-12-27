#!/bin/bash
# Quotas, pools, expiry, free hours, resets and vouchers: who is turned off, who comes
# back, and that an admin's own "off" is never undone.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/main"
export CONFIG_DIR="$INSTALL_DIR/mtproxy"
mkdir -p "$CONFIG_DIR"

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

STATS="$INSTALL_DIR/relay_stats"
METRICS="$TEST_ROOT/metrics"
SENT="$TEST_ROOT/sent"
RELOADS=0
STARTED=t1
check_root() { :; }
docker() { case "$*" in *StartedAt*) echo "$STARTED" ;; *) return 1 ;; esac; }
curl() { case "$*" in */metrics*) cat "$METRICS" 2>/dev/null ;; *) return 1 ;; esac; }
_fetch_metrics() { [ -s "$METRICS" ] && cat "$METRICS"; }
is_proxy_running() { return 0; }
proxy_state() { echo running; }
restart_proxy_container() { RESTARTS=$((${RESTARTS:-0} + 1)); return 0; }
reload_proxy_config() { RELOADS=$((RELOADS + 1)); return 0; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
backup_autoclean() { :; }
telegram_send_message() { printf '%s\n' "$1" >> "$SENT"; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
sweep() { quiet cli_main sweep; set +e; load_secrets; }
key() { printf '%032x' "$1"; }
on() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f4; }
field() { grep "^$1|" "$SECRETS_FILE" | cut -d'|' -f"$2"; }
reason() { sed -n "s/^$1|//p" "$INSTALL_DIR/secrets_disabled.conf" 2>/dev/null; }
used() { awk -F'|' -v u="$1" '$1 == u { print $2 + $3 }' "$STATS/user_traffic"; }
# Usage: engine <label> <from client> <to client> ...
engine() {
    : > "$METRICS"
    while [ "$#" -ge 3 ]; do
        printf 'telemt_user_octets_from_client_total{user="%s"} %s\ntelemt_user_octets_to_client_total{user="%s"} %s\n' "$1" "$2" "$1" "$3" >> "$METRICS"
        shift 3
    done
}
# Usage: users <label|enabled|quota|expires> ...  A fresh installation with these users
OLD=0
users() {
    local l e q x n=0
    OLD=$((OLD + 1))
    mv "$INSTALL_DIR" "$TEST_ROOT/old$OLD"
    mkdir -p "$STATS" "$CONFIG_DIR"
    : > "$SENT"
    cat > "$SETTINGS_FILE" <<S
PROXY_PORT='443'
PROXY_DOMAIN='cover.example'
S
    echo "# header" > "$SECRETS_FILE"
    for l in "$@"; do
        IFS='|' read -r l e q x <<< "$l"
        n=$((n + 1))
        echo "${l}|$(key $n)|1700000000|${e}|0|0|${q}|${x}||" >> "$SECRETS_FILE"
    done
    engine
    load_settings
    load_secrets
    RELOADS=0 RESTARTS=0
}

echo "Quota, pool, expiry and voucher rules"

# ── The regular check enforces quotas without the bot ────────
users 'a|true|1000|0' 'b|true|0|0' 'c|true|1000|0'
engine a 600 500 b 9000 9000 c 100 100
sweep
check "sweep turns off a user over the quota, without Telegram" "false quota" "$(on a) $(reason a)"
check "a user within the quota stays on" "true" "$(on c)"
check "a user without a quota stays on" "true" "$(on b)"
check "one reload for the whole check" "1" "$RELOADS"
sweep
check "nothing changes, so no reload" "1" "$RELOADS"

quiet secret_toggle a enable
sweep
check "a user over the quota who is turned on again is turned off again" "false" "$(on a)"

quiet secret_set_limits a "" "" 2000
check "a higher quota turns the user on again" "true" "$(on a)"
engine a 1100 1000 c 100 100
sweep
check "the higher quota is enforced as well" "false" "$(on a)"

# ── Turned off by an admin ───────────────────────────────────
users 'x|true|1000|2020-01-31T23:59:59Z' 'bad|true|1000|2099-01-31T23:59:59Z' 'z|true|0|0'
engine bad 10 10
quiet secret_toggle bad disable
check "an admin's off is stored" "admin" "$(reason bad)"
quiet secret_extend bad 30
check "extend does not turn on a user an admin turned off" "false" "$(on bad)"
quiet secret_bulk_extend 30
check "bulk-extend does not either" "false" "$(on bad)"
quiet secret_reset_traffic bad
quiet secret_set_limits bad "" "" 5G
check "nor do a traffic reset and a higher quota" "false" "$(on bad)"

users 'x|true|1000|2020-01-31T23:59:59Z' 'z|true|0|0'
sweep
check "sweep turns off an expired user" "false expiry" "$(on x) $(reason x)"
quiet secret_extend x 30
check "extend turns the expired user on again" "true" "$(on x)"
check "the reason is forgotten" "" "$(reason x)"

# Over the quota first, then an admin says no
users 'q|true|1000|0' 'z|true|0|0'
engine q 2000 0
sweep
quiet secret_toggle q disable
quiet secret_reset_traffic q
check "an admin can make a quota stop final" "false admin" "$(on q) $(reason q)"

# ── State of older versions ──────────────────────────────────
users 'hit|false|1000|0' 'hand|false|1000|0' 'old|false|0|2020-01-31T23:59:59Z' 'low|false|1000|0' 'z|true|0|0'
printf 'hit|900|200\nhand|900|200\nlow|1|1\n' > "$STATS/user_traffic"
cp "$STATS/user_traffic" "$STATS/user_traffic_snapshot"
echo 'hit|100' > "$STATS/.quota_alerts_sent"
engine hit 900 200 hand 900 200 low 1 1
sweep
check "an update turns nobody on" "false false false false" "$(on hit) $(on hand) $(on old) $(on low)"
check "the reasons are derived from the old state" "quota admin expiry admin" "$(reason hit) $(reason hand) $(reason old) $(reason low)"
quiet secret_reset_traffic all
check "a reset of all users brings back only the quota stop" "true false false" "$(on hit) $(on hand) $(on low)"

# ── Monthly reset ────────────────────────────────────────────
users 'mon|true|1000|0' 'off|true|1000|0' 'z|true|0|0'
engine mon 2000 0 off 2000 0
sweep
quiet secret_toggle off disable
printf 'mon|1\noff|1\n' > "$_QUOTA_RESET_FILE"
sweep
check "the monthly reset turns the user on again" "true" "$(on mon)"
check "but not the one an admin turned off" "false" "$(on off)"
check "the usage starts at 0" "0" "$(($(used mon) + 0))"
engine mon 2500 0 off 2000 0
sweep
check "the reset happens once a month" "500 true" "$(used mon) $(on mon)"

users 'past|true|0|0' 'z|true|0|0'
engine past 100 200
quiet flush_traffic_to_disk
DAY=27
date() { case "$*" in +%d) echo "$DAY" ;; +%m) echo 12 ;; +%Y-%m) echo 2026-12 ;; +%Y) echo 2026 ;; *) command date "$@" ;; esac; }
out=$(secret_set_quota_reset_day past 5 2>&1)
sweep
check "a reset day that is over this month does not reset now" "300" "$(used past)"
check "the message names the first reset" 1 "$(grep -c '2027-01-05' <<< "$out")"
quiet secret_set_quota_reset_day past 28
DAY=28
sweep
check "a day later this month resets this month" "0" "$(($(used past) + 0))"
unset -f date

# ── Shared pools ─────────────────────────────────────────────
users 'p1|true|0|0' 'p2|true|0|0' 'z|true|0|0'
quiet run_pool create fam 1000
quiet run_pool add fam p1,p2
engine p1 400 100 p2 500 100 z 5000 5000
sweep
check "a used-up pool turns off its members" "false pool false pool true" "$(on p1) $(reason p1) $(on p2) $(reason p2) $(on z)"
quiet run_pool create fam 5000
check "a new limit keeps the members" "fam|5000|p1,p2|" "$(cat "$INSTALL_DIR/pools.conf")"
check "and lets them back in" "true true" "$(on p1) $(on p2)"
quiet run_pool remove fam p1
check "pool remove takes out one member" "fam|5000|p2|" "$(cat "$INSTALL_DIR/pools.conf")"
quiet run_pool add fam nobody; rc1=$?
quiet run_pool delete nopool; rc2=$?
check "unknown users and pools are errors" "1 1" "$rc1 $rc2"
quiet run_pool delete fam
check "pool delete deletes it" "" "$(cat "$INSTALL_DIR/pools.conf")"

# ── Free hours ───────────────────────────────────────────────
users 'h|true|1000|0' 'z|true|0|0'
engine h 100 100
sweep
date() { case "$*" in +%H) echo 12 ;; +%M) echo 30 ;; *) command date "$@" ;; esac; }
HAPPY_HOURS_WINDOW="12:00-13:00"
save_settings
engine h 3000 3000
sweep
check "traffic in happy hours does not count" "200 true" "$(used h) $(on h)"
HAPPY_HOURS_WINDOW=""
save_settings
sweep
check "nor afterwards" "200 true" "$(used h) $(on h)"

quiet telegram_generate_service_script
daemon=$(awk '/^(validate_happy_hours_win|check_in_happy_hours|_in_free_window) \(\)/,/^}/' "$INSTALL_DIR/mtproxymax-telegram.sh"
    awk '/^(apply_pending_traffic_resets|load_traffic|update_traffic|_save_traffic_locked)\(\) \{/,/^}/' "$INSTALL_DIR/mtproxymax-telegram.sh")
in_daemon() {
    (
        unset -f _in_free_window check_in_happy_hours validate_happy_hours_win
        eval "$daemon"
        TRAFFIC_FILE="$STATS/cumulative_traffic" USER_TRAFFIC_FILE="$STATS/user_traffic"
        declare -A _prev_user_in=() _prev_user_out=() _cum_user_in=() _cum_user_out=() _bucket_user_in=() _bucket_user_out=() _seen_user_in=() _seen_user_out=()
        _tg_refresh_web_users() { :; }
        _web_users_cache=""
        load_traffic
        eval "$1"
    ) >/dev/null 2>&1
}
engine h 4000 3000
in_daemon 'HAPPY_HOURS_WINDOW="12:00-13:00"; update_traffic'
check "the background service honours happy hours" "200" "$(used h)"
engine h 4100 3000
in_daemon 'HAPPY_HOURS_WINDOW="14:00-15:00"; update_traffic'
check "and counts again outside them" "300" "$(used h)"
date() { case "$*" in +%u) echo 7 ;; +%m-%d) echo 12-25 ;; *) command date "$@" ;; esac; }
quiet run_calendar weekend-pass on
engine h 5100 3000
in_daemon update_traffic
check "the weekend pass works in the background service" "300" "$(used h)"
quiet run_calendar weekend-pass off
quiet run_calendar holiday-bonus on
engine h 6100 3000
in_daemon update_traffic
check "so do the holidays" "300" "$(used h)"
unset -f date
check "no +5GB bonus is promised" 0 "$(run_calendar status | grep -c 5GB)"

# ── Counters ─────────────────────────────────────────────────
users 'm|true|0|0' 'z|true|0|0'
engine m 500 500
quiet flush_traffic_to_disk
: > "$METRICS"
quiet flush_traffic_to_disk
engine m 510 500
quiet flush_traffic_to_disk
check "an engine that did not answer once is not counted twice" "1010" "$(used m)"
in_daemon '_cum_user_in[gone]=5; _cum_user_out[gone]=5; echo flush > "$STATS/.traffic_reset_pending"; apply_pending_traffic_resets; _save_traffic_locked'
check "a removed label does not come back from the service's memory" "" "$(used gone)"

# ── Rename, remove, same name again ──────────────────────────
users 'ren|true|1000|0' 'z|true|0|0'
engine ren 400 400
quiet flush_traffic_to_disk
quiet secret_tag ren vip
quiet secret_set_quota_reset_day ren 31
quiet run_pool create fam 5000
quiet run_pool add fam ren
quiet secret_rename ren neu
_load_all_cumulative_user_stats
check "rename keeps the usage" "800" "$((${_batch_cum_in[neu]:-0} + ${_batch_cum_out[neu]:-0}))"
check "rename keeps tags, reset day and pool" "vip 31 neu" "$(secret_get_tags neu) $(secret_get_quota_reset_day neu) $(cut -d'|' -f3 "$INSTALL_DIR/pools.conf")"
engine ren 400 400 neu 50 50
quiet flush_traffic_to_disk
check "and goes on counting" "900" "$(used neu)"
quiet secret_remove neu true
quiet secret_add neu
quiet flush_traffic_to_disk
check "a new user with an old name starts at 0" "0" "$(($(used neu) + 0))"
check "without the tags and the reset day of the old one" " " "$(secret_get_tags neu) $(secret_get_quota_reset_day neu)"

# ── Auto-rotate ──────────────────────────────────────────────
users 'r|true|0|0' 'z|true|0|0'
now=$(date +%s)
echo "r|$(key 1)|${now}|true|0|0|0|0||" > "$SECRETS_FILE"
load_secrets
echo "r|$((now - 31 * 86400))" > "$_AUTO_ROTATE_LOG"
SECRET_AUTO_ROTATE_DAYS=30
quiet secret_check_auto_rotate
check "a key rotated by hand today is not rotated again" "$(key 1)" "$(field r 2)"
SECRET_AUTO_ROTATE_DAYS=0

# ── Engine mode ──────────────────────────────────────────────
users 'e|true|1000|0' 'z|true|0|0'
QUOTA_ENFORCEMENT_MODE=engine
engine_limit() { _engine_quota_values; echo "${_EQ[e]}"; }
engine e 100 100
check "engine mode: quota left plus what the engine has counted" "1000" "$(engine_limit 2>/dev/null)"
quiet flush_traffic_to_disk
STARTED=t2; engine e 0 0
check "after an engine restart it gets what is left" "800" "$(engine_limit 2>/dev/null)"
engine e 50 50
quiet secret_reset_traffic e
check "after a reset the engine may count a full quota more" "1100" "$(engine_limit 2>/dev/null)"
check "and nothing was restarted" "0" "$RESTARTS"
QUOTA_ENFORCEMENT_MODE=manager

# ── Vouchers ─────────────────────────────────────────────────
voucher() { voucher_create 1 "$@" >/dev/null 2>&1; tail -n 1 "$VOUCHERS_FILE" | cut -d'|' -f1; }
vstate() { grep "^$1|" "$VOUCHERS_FILE" | cut -d'|' -f7; }
day() { _utc_now_plus "$(($1 * 86400))" +%Y-%m-%d; }
until_day() { field "$1" 8 | cut -dT -f1; }
users "tg_1|true|1000|$(day 10)T00:00:00Z" 'z|true|0|0'
quiet secret_set_limits tg_1 10 9
engine tg_1 2000 0
sweep
code=$(voucher 1000B 30 20 7)
quiet voucher_redeem "$code" tg_1
check "a voucher turns a used-up account on again" "true 0" "$(on tg_1) $(($(used tg_1) + 0))"
check "its days are added to the days left" "$(day 40)" "$(until_day tg_1)"
engine tg_1 2300 0
quiet flush_traffic_to_disk
code=$(voucher 1000B 30)
quiet voucher_redeem "$code" tg_1
check "an early renewal keeps the rest of the quota" "1700 0" "$(field tg_1 7) $(($(used tg_1) + 0))"
check "and the larger device limits" "20 9" "$(field tg_1 5) $(field tg_1 6)"
: > "$METRICS"
code=$(voucher 1000B 30)
quiet voucher_redeem "$code" tg_1
check "without live counters the quota is raised instead" "2700" "$(field tg_1 7)"
engine tg_1 2300 0
code=$(voucher 0 0)
quiet voucher_redeem "$code" tg_1
check "an unlimited voucher makes the plan unlimited" "0 0" "$(field tg_1 7) $(field tg_1 8)"
code=$(voucher 5G 30)
quiet voucher_redeem "$code" tg_1
check "a smaller voucher takes nothing away" "0 0" "$(field tg_1 7) $(field tg_1 8)"

quiet secret_toggle tg_1 disable
code=$(voucher 1000B 30)
quiet voucher_redeem "$code" tg_1; rc=$?
check "an account turned off by an admin keeps the voucher" "1 false ACTIVE" "$rc $(on tg_1) $(vstate "$code")"

users 'tg_2|true|1000|2020-01-31T23:59:59Z' 'z|true|0|0'
sweep
code=$(voucher 1000B 30)
quiet voucher_redeem "$code" tg_2
check "an expired account is renewed from today" "true $(day 30)" "$(on tg_2) $(until_day tg_2)"
out=$(voucher_revoke "$code" 2>&1); rc=$?
check "revoking a used voucher is an error that names the account" "1 1" "$rc $(grep -c 'tg_2' <<< "$out")"
quiet voucher_create 1 5X 30; rc=$?
check "a mistyped quota creates no voucher" "1" "$rc"
quiet cli_main voucher create 1 5G 30 9 3 gold; set +e
check "voucher create passes connections, IPs and tier" "9 3 gold" "$(tail -n 1 "$VOUCHERS_FILE" | cut -d'|' -f4-6 | tr '|' ' ')"

# ── Daily report ─────────────────────────────────────────────
users 'd|true|0|0'
quiet run_daily_report on 99:99; rc=$?
check "an impossible report time is rejected" "1" "$rc"
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=1
save_settings
date() { case "$*" in +%H:%M) echo "$CLOCK" ;; +%Y-%m-%d) echo "$TODAY" ;; *) command date "$@" ;; esac; }
CLOCK=07:00 TODAY=2026-05-01
quiet run_daily_report on 8:00
mkdir -p "$STATS/history"
echo "$(command date +%s)|1048576|5242880|3|" > "$STATS/history/global.tsv"
reports() { grep -c "Daily Briefing" "$SENT" 2>/dev/null; }
sweep
check "no report before its time" "0" "$(reports)"
CLOCK=08:04; sweep; sweep
check "the report is sent once after its time" "1" "$(reports)"
check "it shows the traffic of 24 hours" "1" "$(grep -c '↓ 5.00 MB  ↑ 1.00 MB' "$SENT")"
check "and no '0 Mbps' limit" "0" "$(grep -c '0 Mbps' "$SENT")"
TODAY=2026-05-02; sweep
check "and again the next day" "2" "$(reports)"
TODAY=2026-05-03
quiet run_daily_report on 06:00
sweep
check "switched on after its time it starts tomorrow" "2" "$(reports)"
unset -f date
TELEGRAM_ENABLED=false

# ── Many users ───────────────────────────────────────────────
many=() args=()
for i in $(seq 1 300); do many+=("u$i|true|1000|2099-01-01T23:59:59Z"); args+=("u$i" 1000 "$((i % 2))"); done
users "${many[@]}"
engine "${args[@]}"
SECONDS=0
sweep
check "300 users over the quota: all off, one reload" "300 1" "$(grep -c '|false|' "$SECRETS_FILE") $RELOADS"
quiet secret_reset_traffic all
check "and all back after one reset" "300 2" "$(grep -c '|true|' "$SECRETS_FILE") $RELOADS"
quiet secret_list
check "check, reset and list of 300 users take seconds" "yes" "$([ "$SECONDS" -le 30 ] && echo yes)"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
