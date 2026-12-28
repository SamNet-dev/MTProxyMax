#!/bin/bash
# Restoring a backup from an older version, the menu after an update, cloud backups that fail,
# replication slaves, and the list of backups.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'command rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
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
count() { grep -c -- "$1" "$2" 2>/dev/null || [ -e "$2" ] || echo 0; }
there() { local f; for f in "$@"; do [ -e "$f" ] && echo yes || echo no; done | xargs; }
S="$INSTALL_DIR/relay_stats"
KEY=0123456789abcdef0123456789abcdef
printf -v TODAY '%(%Y-%m-%d)T' -1
MONTH="${TODAY%-*}"
now=$(date +%s)
METRICS=""
check_root() { :; }
docker() { case "$*" in *StartedAt*) echo "2026-01-01T00:00:00Z" ;; *) return 1 ;; esac; }
curl() { return 1; }
get_public_ip() { echo 203.0.113.5; }
is_proxy_running() { return 1; }
apply_firewall_rules() { :; }
_ipt_delete_by_comment() { :; }
_fetch_metrics() { [ -n "$METRICS" ] && printf '%s\n' "$METRICS"; }
metrics() { METRICS="telemt_user_octets_from_client_total{user=\"u1\"} $1
telemt_user_octets_to_client_total{user=\"u1\"} $2"; }

echo "Restore of old backups, menu after an update, cloud backups, slaves"

# ── Restore (Yupgrade1, Yupgrade3) ───────────────────────────
base() {
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "QUOTA_ENFORCEMENT_MODE='manager'" "$@" > "$SETTINGS_FILE"
    echo "u1|$KEY|1700000000|true|0|0|1000000000|0||" > "$SECRETS_FILE"
    echo "u1|1" > "$_QUOTA_RESET_FILE"
    load_settings; load_secrets
}
archive() { # $1 file, $2 folder, then the files of relay_stats as name=content
    local file="$1" d="$TEST_ROOT/$2"
    shift 2
    mkdir -p "$d/relay_stats"
    cp "$SETTINGS_FILE" "$SECRETS_FILE" "$_QUOTA_RESET_FILE" "$d/"
    while [ $# -gt 0 ]; do printf '%b' "${1#*=}" > "$d/relay_stats/${1%%=*}"; shift; done
    tar -czf "$TEST_ROOT/$file" -C "$d" .
}
ours() {
    mkdir -p "$S"
    echo "u1|${MONTH}" > "$_QUOTA_RESET_LOG"
    printf '%s\n' "u1|2026-01-02|5|6" "*|2026-01-02|5|6" > "$S/daily_traffic"
    printf '%s\n' "u1|${TODAY}|7|8" "*|${TODAY}|7|8" > "$S/daily_traffic_now"
    echo "u1|1000|2000" | tee "$S/server_traffic_snapshot" "$S/user_traffic_snapshot" "$S/user_traffic" > /dev/null
    echo "1000|2000" | tee "$S/global_traffic_snapshot" "$S/cumulative_traffic" > /dev/null
}
restore() { restore_backup "$TEST_ROOT/$1" >/dev/null 2>&1 <<< y; }
days() { cat "$S/daily_traffic" "$S/daily_traffic_now" 2>/dev/null | awk -F'|' '$1 == "u1" { i[$2] += $3; o[$2] += $4 } END { for (k in i) printf "%s=%d/%d\n", k, i[k], o[k] }' | sort | tr '\n' ' '; }
base
OLD=("user_traffic=u1|400000000|700000000\n" "user_traffic_snapshot=u1|100|200\n" "global_traffic_snapshot=100|200\n" "cumulative_traffic=400000000|700000000\n")
archive old.tar.gz old "${OLD[@]}"
archive new.tar.gz new "${OLD[@]}" ".quota_reset_log=u1|${MONTH}\n" "server_traffic_snapshot=u1|100|200\n" "daily_traffic_now=u1|2026-01-02|1|1\n*|2026-01-02|1|1\n"
mkdir "$TEST_ROOT/none"; cp "$SETTINGS_FILE" "$SECRETS_FILE" "$TEST_ROOT/none/"; tar -czf "$TEST_ROOT/none.tar.gz" -C "$TEST_ROOT/none" .
ours; restore old.tar.gz
check "a backup without a reset log: ours goes too" no "$(there "$_QUOTA_RESET_LOG")"
check "the days counted so far stay" "2026-01-02=5/6 ${TODAY}=7/8 " "$(days)"
metrics 5000 9000; quiet flush_traffic_to_disk
check "the next count goes to the totals only" "u1|400004900|700008800 2026-01-02=5/6 ${TODAY}=7/8 " "$(cat "$S/user_traffic") $(days)"
metrics 5001 9001; quiet flush_traffic_to_disk
check "after that the days count again" "2026-01-02=5/6 ${TODAY}=8/9 " "$(days)"
quiet secret_check_quota_resets; quiet secret_enforce_limits
check "the reset of this month runs again, and nobody is turned off" "0 true" "$(awk -F'|' '{ print $2 + $3 }' "$S/user_traffic") $(cut -d'|' -f4 "$SECRETS_FILE")"
METRICS=""
ours; restore new.tar.gz
check "a backup that knows the reset keeps it" "u1|${MONTH}" "$(cat "$_QUOTA_RESET_LOG")"
check "and its days replace ours, not both" "2026-01-02=1/1 " "$(days)"
ours; restore none.tar.gz
check "a backup without statistics changes none" "u1|${MONTH} 2026-01-02=5/6 ${TODAY}=7/8 " "$(cat "$_QUOTA_RESET_LOG") $(days)"
quiet profile_save p1; quiet profile_load p1
check "neither does a profile" "u1|${MONTH} yes" "$(cat "$_QUOTA_RESET_LOG") $(there "$S/server_traffic_snapshot")"
quiet run_snapshot create s1; quiet run_snapshot restore s1
check "nor a snapshot" "u1|${MONTH} yes" "$(cat "$_QUOTA_RESET_LOG") $(there "$S/server_traffic_snapshot")"
out=$(_replace_files_checked() { return 1; }; restore old.tar.gz; echo "$? $(days)")
check "a full disk is reported and loses no day" "1 2026-01-02=5/6 ${TODAY}=7/8 " "$out"
ours; quiet migrate_import "$TEST_ROOT/old.tar.gz"
check "an import takes the folder as it is" "no no no" "$(there "$_QUOTA_RESET_LOG" "$S/daily_traffic" "$S/server_traffic_snapshot")"
ours; mkdir "$TEST_ROOT/old/web_state"; echo '{}' | tee "$TEST_ROOT/old/web_state/.web-import.json" > "$TEST_ROOT/old/web_state/config.toml"
quiet _apply_web_archive "$TEST_ROOT/old" restore
check "the same for an archive with WEB" "no no" "$(there "$_QUOTA_RESET_LOG" "$S/server_traffic_snapshot")"
rm -f "$CONFIG_DIR/.web-import.json" "$CONFIG_DIR/config.toml"

# ── List of backups (Ywhole3) ────────────────────────────────
BACKUP_DIR="$TEST_ROOT/list"; mkdir "$BACKUP_DIR"
check "no backup at all" 1 "$(list_backups 2>&1 | grep -c 'No backups')"
: > "$BACKUP_DIR/mtproxymax-20260101-120000.tar.gz"
check "a plain backup" "1 0" "$(list_backups 2>&1 | grep -c '120000.tar.gz') $(list_backups 2>&1 | grep -c ncrypted)"
mv "$BACKUP_DIR/mtproxymax-20260101-120000.tar.gz" "$BACKUP_DIR/mtproxymax-20260101-120000.tar.gz.enc"
check "an encrypted one is in the list, with the command" "1 1" "$(list_backups 2>&1 | grep -c '120000.tar.gz.enc.*encrypted') $(list_backups 2>&1 | grep -c 'restore-encrypted')"

# ── Cloud backup that fails (Ywhole2) ────────────────────────
TG="$TEST_ROOT/tg" HOOKS="$TEST_ROOT/hooks" UP=1 TG_OK=0
_backup_cloud_upload() { [ "$UP" = 0 ] || _cloud_failed "token expired"; }
create_backup() { local f="$BACKUP_DIR/mtproxymax-20260101-120000.tar.gz"; echo x > "$f"; echo "$f"; }
telegram_send_message() { [ "$TG_OK" = 0 ] || return 1; printf '%s\n' "$1" >> "$TG"; }
webhook_send() { { echo "$1" | tr '\n' ' '; echo; } >> "$HOOKS"; }
sent() { echo "$(count "$1" "$TG")/$(count "$1" "$HOOKS")"; }
R="$_CLOUD_RESULT_FILE" LAST="$INSTALL_DIR/.last_cloud_backup_epoch"
hour() { sed -i "s/^[0-9]*/$((now - 4000))/" "$R"; }
day() { echo $((now - 90000)) > "$LAST"; }
state() { _cloud_backup_state; echo "$_CLOUD_STATE"; }
base "TELEGRAM_ENABLED='true'" "TELEGRAM_BOT_TOKEN='1:x'" "TELEGRAM_CHAT_ID='1'"
check "off" off "$(state)"
quiet backup_cloud_toggle rclone remote:x
check "nothing sent yet" new "$(state)"
quiet _backup_cloud_daily
check "the first failure is told, both ways" "1/1 failed" "$(sent 'backup fails') $(state)"
quiet _backup_cloud_daily; hour; quiet _backup_cloud_daily; hour; quiet _backup_cloud_daily
check "only once" 1/1 "$(sent 'backup fails')"
check "without the reason, which can hold anything" 0/0 "$(sent expired)"
UP=0; hour; quiet _backup_cloud_daily; day; quiet _backup_cloud_daily; quiet _backup_cloud_daily
check "one message when it works again" "1/1 ok" "$(sent 'backup works again') $(state)"
day; UP=1; quiet _backup_cloud_daily; UP=0; quiet backup_cloud_push; quiet _backup_cloud_daily
check "also when a backup by hand was the first that worked" "2/2 2/2" "$(sent 'backup fails') $(sent 'backup works again')"
rm -f "$TG" "$HOOKS"; day; UP=1 TG_OK=1; quiet _backup_cloud_daily; quiet _backup_cloud_daily; TG_OK=0; quiet _backup_cloud_daily; quiet _backup_cloud_daily
check "Telegram gets it later when it was away, the webhooks not twice" 1/1 "$(sent 'backup fails')"
quiet backup_cloud_toggle off
check "off forgets the failure" "no no" "$(there "$INSTALL_DIR/.cloud_alert_telegram" "$INSTALL_DIR/.cloud_alert_webhooks")"
quiet backup_cloud_toggle rclone remote:x; rm -f "$TG" "$HOOKS" "$R"; TELEGRAM_ALERTS_ENABLED=false; day; quiet _backup_cloud_daily
check "no alert when alerts are off" 0/0 "$(sent backup)"
echo "$((now - 300000))|ok|x" > "$R"; check "an old success is no success" late "$(state)"
echo "garbage" > "$R"; check "a damaged result counts as none" new "$(state)"
doctor() { run_doctor 2>&1 | grep 'Cloud Backups'; }
echo "${now}|failed|x" > "$R"; check "doctor warns" 1 "$(doctor | grep -c '!.*FAILED')"
check "info says it" 1 "$(show_server_info 2>/dev/null | grep -c 'Cloud Backup:.*FAILED')"
echo "${now}|ok|x" > "$R"; check "doctor is green when it works" "1 0" "$(doctor | grep -c "$SYM_CHECK.*last one sent") $(doctor | grep -c '!')"

# ── Slaves (Yupgrade4) ───────────────────────────────────────
v15_conf() { printf '%s\n' enabled=true mode=rclone target=remote:b > "$CLOUD_BACKUP_FILE"; rm -f "$R" "$LAST"; }
UP=0; base "REPLICATION_ROLE='slave'"
v15_conf; quiet _backup_cloud_daily
check "a slave does not send with the setting of its master" "no slave" "$(there "$R") $(state)"
check "status says so, with the command" "1 1" "$(backup_cloud_status | grep -c 'not daily on this slave') $(backup_cloud_status | grep -c 'backup-cloud rclone remote:b')"
check "so does the notice after the update" "1 0" "$(_periodic_notice 2>&1 | grep -c 'setting of its master') $(_periodic_notice 2>&1 | grep -c 'sent every day')"
check "promote says that it starts" 1 "$(_hint_cloud_from_master 2>&1 | grep -c 'from now on')"
quiet backup_cloud_push
check "a push by hand works" ok "$(cut -d'|' -f2 "$R")"
rm -f "$R" "$LAST"; quiet backup_cloud_toggle rclone remote:b; quiet _backup_cloud_daily
check "turned on there it sends" ok "$(state)"
base "REPLICATION_ROLE='master'"; v15_conf; quiet _backup_cloud_daily
check "a master with the old file goes on" ok "$(state)"
check "and has nothing to say" 0 "$(_hint_cloud_from_master 2>&1 | grep -c .)"
press_any_key() { :; }
stop_replication_service() { :; }
# The wizard wants these tools, but the choice "slave" does not use them
rsync() { :; }; ssh() { :; }; ssh-keygen() { :; }
read_choice() { echo 2; }
quiet replication_setup_wizard; load_settings
check "its own daily backup goes on when it becomes a slave" "slave ok" "$REPLICATION_ROLE $(state)"

# ── Expiry alerts of a slave (Yupgrade5), the bot ────────────
quiet telegram_generate_service_script
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
# The part of the loop between the two comments, without the "fi" of the block around it
expiry_part=$(awk '/# Secret expiry warnings/ { p = 1 } /# Process bot commands/ { exit } p { l[++n] = $0 }
    END { while (n && l[n] !~ /^    fi$/) n--; for (i = 1; i < n; i++) print l[i] }' "$BOT")
expiry() { # $1 role, $2 telegram on, $3 what came from the master; prints the number of alerts
    rm -f "$S/.expiry_alerts_sent"
    echo "u1|$KEY|1700000000|true|0|0|0|$(_utc_from_epoch $((now + 200000)) '+%Y-%m-%dT%H:%M:%SZ')||" > "$SECRETS_FILE"
    echo "$3" > "$INSTALL_DIR/.replicated_files"
    (
        tg_send() { echo alert; }
        _alerts=true _now="$now" REPLICATION_ROLE="$1" TELEGRAM_ENABLED="$2" _expiry_sent=""
        eval "$expiry_part"
    ) 2>/dev/null | grep -c alert
}
check "a standalone server sends expiry alerts" 1 "$(expiry standalone false "")"
check "a slave with the webhooks of its master does not" 0 "$(expiry slave false webhooks.conf)"
check "but notes them, for the time after a promote" 1 "$(count 'u1:3d:' "$S/.expiry_alerts_sent")"
check "with webhooks or a bot of its own it does" "1 1" "$(expiry slave false secrets.conf) $(expiry slave true webhooks.conf)"
echo "${now}|failed|x" > "$R"
head_part=$(sed '/^# Source the main script/q' "$BOT")
check "the bot knows the state of the cloud backup" failed "$(bash -c "$head_part"$'\n_cloud_backup_state; echo "$_CLOUD_STATE"' 2>&1)"
check "and the role of the server" slave "$(bash -c "$(sed '/^# Public IP address/q' "$BOT")"$'\nload_tg_settings; echo "$REPLICATION_ROLE"' 2>&1)"

# ── The menu after an update (Yupgrade2) ─────────────────────
if command -v python3 >/dev/null 2>&1; then
    cat > "$TEST_ROOT/tty.py" <<'PY'
import os, pty, sys
out = b""
pid, fd = pty.fork()
if pid == 0:
    os.execvp("bash", ["bash", "-c", sys.argv[1]])
while True:
    try:
        data = os.read(fd, 4096)
    except OSError:
        break
    if not data:
        break
    out += data
os.waitpid(pid, 0)
sys.stdout.write(out.decode(errors="replace"))
PY
    cat > "$TEST_ROOT/m.sh" <<EOF
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
set +e
_post_update_migrate() { :; }
cli_main() { echo "to-stderr" >&2; }
main "\$@"
EOF
    run() { python3 -I "$TEST_ROOT/tty.py" "bash '$TEST_ROOT/m.sh' $1" | grep -c to-stderr; }
    check "the menu gets its messages back" "1 1" "$(run "menu 2>/dev/null") $(run "2>/dev/null")"
    check "other commands stay quiet" 0 "$(run "status 2>/dev/null")"
    check "a log file stays a log file" "0 1" "$(run "menu 2>'$TEST_ROOT/err'") $(count to-stderr "$TEST_ROOT/err")"
    check "without a terminal nothing changes" 0 "$(bash "$TEST_ROOT/m.sh" menu 2>/dev/null | grep -c to-stderr)"
fi

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
