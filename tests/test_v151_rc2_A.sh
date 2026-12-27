#!/bin/bash
# The first run after an update from a version whose regular work was done only by the bot:
# old keys, old backups and DNS records are not touched at once. Also: which backups the
# clean-up may delete, leftovers of killed commands, and removed users on a slave.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'command rm -rf "${TEST_ROOT:?}"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups"
MTPROXYMAX_SOURCE_ONLY=true source "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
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
KEY=0123456789abcdef0123456789abcdef DAY=86400
STATS="$INSTALL_DIR/relay_stats" SINCE="$INSTALL_DIR/relay_stats/.periodic_since" LOCK="$INSTALL_DIR/.migrate.lock" LOG="$TEST_ROOT/log"
now=$(date +%s)
BOT=1
check_root() { :; }
curl() { return 1; }
docker() { return 1; }
telegram_service_running() { return "$BOT"; }
secret_rotate() { echo "rotated $1" >> "$LOG"; }
rotated() { : > "$LOG"; rm -f "$_AUTO_ROTATE_LOG"; quiet secret_check_auto_rotate; grep -c rotated "$LOG"; }
hint() { _periodic_hint "$@" 2>&1 | grep -c -- "$1"; }

echo "The first run after an update, backups, leftovers, slaves"

# ── The moment of the update (Xrelease1, Xrelease2) ──────────
printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "SECRET_AUTO_ROTATE_DAYS='90'" "BACKUP_RETENTION_DAYS='30'" > "$SETTINGS_FILE"
printf '%s\n' "old|$KEY|$((now - 100 * DAY))|true|0|0|0|0||" "new|$KEY|$now|true|0|0|0|0||" > "$SECRETS_FILE"
load_settings; load_secrets
: > "$LOCK"
BOT=0; quiet _note_periodic_since
check "the bot was running: nothing changes" "no 1" "$([ -e "$SINCE" ] && echo yes || echo no) $(rotated)"
BOT=1; echo "1.5.1-LTS 1 1" > "$LOCK"; quiet _note_periodic_since
check "neither for an update from a version with the service" no "$([ -e "$SINCE" ] && echo yes || echo no)"
: > "$LOCK"; quiet _note_periodic_since
check "without the bot the moment is noted" yes "$([ "$(cat "$SINCE")" -ge "$now" ] && echo yes)"
check "and no old key is rotated" 0 "$(rotated)"
echo $((now - 5 * DAY)) > "$SINCE"; quiet _note_periodic_since
check "a later update does not move it" $((now - 5 * DAY)) "$(cat "$SINCE")"
check "auto-rotate and status name the date" "1 1" "$(hint rotate 2>&1 | head -1) $(_periodic_hint 2>&1 | grep -c "$(_local_from_epoch $((now + 85 * DAY)) '+%Y-%m-%d')")"
echo $((now - 90 * DAY)) > "$SINCE"
check "after the 90 days the old key is due" "1 0" "$(rotated) $(_periodic_hint rotate 2>&1 | grep -c .)"
echo $((now + 9 * DAY)) > "$SINCE"
check "a moment in the future becomes now" "0 yes" "$(rotated) $([ "$(cat "$SINCE")" -le "$(date +%s)" ] && echo yes)"
echo "x; touch $TEST_ROOT/pwn" > "$SINCE"
check "a damaged file counts as none" "1 no" "$(rotated) $([ -e "$TEST_ROOT/pwn" ] && echo yes || echo no)"
rm -f "$SINCE"
(_write_file_checked() { return 1; }; _note_periodic_since) >/dev/null 2>&1
check "a full disk is reported, so the service does not start" 1 "$?"

# ── Archives ─────────────────────────────────────────────────
merge() { # $1 ours, $2 theirs, $3 has the archive a log of auto-rotate; prints what is taken over
    local d="$TEST_ROOT/stage"
    rm -rf "$d"; mkdir -p "$d/relay_stats"; cp "$SETTINGS_FILE" "$d/"
    rm -f "$SINCE"; [ -z "$1" ] || echo "$1" > "$SINCE"
    [ -z "$2" ] || echo "$2" > "$d/relay_stats/.periodic_since"
    [ -z "$3" ] || : > "$d/relay_stats/.auto_rotate_log"
    quiet _keep_archive_data "$d"
    cat "$d/relay_stats/.periodic_since" 2>/dev/null || echo none
}
check "an archive brings its moment along" 2000 "$(merge "" 2000 log)"
check "the later one counts" "3000 3000" "$(merge 3000 2000 log) $(merge 2000 3000 log)"
check "ours survives an archive without one" 2000 "$(merge 2000 "" log)"
check "none stays none" none "$(merge "" "" log)"
check "auto-rotate that never ran on the other server starts now" yes "$([ "$(merge 2000 "" "")" -ge "$now" ] && echo yes)"

# ── Which backups are deleted ────────────────────────────────
B="$BACKUP_DIR"
backups() { rm -rf "${B:?}"/* ; for f in "$@"; do echo x > "$B/$f"; touch -d "@$((now - 100 * DAY + ${#f}))" "$B/$f"; done; }
left() { (cd "$B" && ls | tr '\n' ' '); }
backups mtproxymax-20260101-120000.tar.gz before-migration.tar.gz mtproxymax-mine.tar.gz notes.txt mtproxymax.v1.5-LTS.1788000000
quiet backup_autoclean 30
check "the only backup and files with other names stay" "before-migration.tar.gz mtproxymax-20260101-120000.tar.gz mtproxymax-mine.tar.gz notes.txt " "$(left)"
backups mtproxymax-2026010{1,2,3,4,5}-120000.tar.gz mtproxymax-20260106-120000-1.tar.gz mtproxymax-before-restore-20260107-120000.tar.gz pre-migrate-1788000000.tar.gz mtproxymax-20260108-120000.tar.gz.enc
for i in 1 2 3 4 5; do touch -d "@$((now - (100 - i) * DAY))" "$B/mtproxymax-2026010${i}-120000.tar.gz"; done
quiet backup_autoclean 30
check "the 3 newest stay" "mtproxymax-20260103-120000.tar.gz mtproxymax-20260104-120000.tar.gz mtproxymax-20260105-120000.tar.gz " "$(left)"
for i in 6 7 8; do : > "$B/mtproxymax-2026010${i}-120000.tar.gz"; done
quiet backup_autoclean 30
check "old ones go when there are 3 newer ones" "mtproxymax-20260106-120000.tar.gz mtproxymax-20260107-120000.tar.gz mtproxymax-20260108-120000.tar.gz " "$(left)"
backups mtproxymax-2026010{1,2,3,4}-120000.tar.gz
echo $((now - 29 * DAY)) > "$SINCE"; quiet _backup_autoclean_if_due
check "the sweep waits after an update" 4 "$(left | wc -w | tr -d ' ')"
check "and the list of backups says so" 1 "$(list_backups 2>&1 | grep -c "will be deleted from $(_local_from_epoch $((now + DAY)) '+%Y-%m-%d')")"
echo $((now - 30 * DAY)) > "$SINCE"; quiet _backup_autoclean_if_due
check "until the time is over" 3 "$(left | wc -w | tr -d ' ')"
BACKUP_RETENTION_DAYS=0; backups mtproxymax-2026010{1,2,3,4}-120000.tar.gz; quiet _backup_autoclean_if_due
check "0 keeps all" 4 "$(left | wc -w | tr -d ' ')"
backup_autoclean abc >/dev/null 2>&1; check "bad days are refused" 1 "$?"
BACKUP_RETENTION_DAYS=30

# ── DDNS ─────────────────────────────────────────────────────
DDNS_ENABLED=true DDNS_CF_TOKEN=t DDNS_CF_ZONE_ID=z DDNS_RECORD_NAME=p.example.com
save_settings >/dev/null 2>&1
_server_ip() { echo 203.0.113.5; }
RECORD=198.51.100.7
curl() {
    case "$*" in
        *"-X PUT"*) echo PUT >> "$LOG"; echo '{"success":true}' ;;
        *) echo "{\"success\":true,\"result\":[{\"id\":\"r1\",\"content\":\"${RECORD}\"}]}" ;;
    esac
}
ddns() { : > "$LOG"; quiet run_ddns run "$@"; grep -c PUT "$LOG"; }
: > "$LOCK"; _note_ddns_hold
check "after the update the sweep leaves another address alone" "0 0" "$(ddns auto) $(ddns auto)"
check "ddns status says why" 1 "$(run_ddns status 2>&1 | grep -c "198.51.100.7.*mtproxymax ddns run")"
check "ddns run changes it, and later the sweep too" "1 1" "$(ddns) $(ddns auto)"
rm -f "$_DDNS_RESULT_FILE"; _note_ddns_hold; RECORD=203.0.113.5; quiet run_ddns run auto; RECORD=198.51.100.7
check "a record that was right is followed" 1 "$(ddns auto)"
curl() { return 1; }

# ── Leftovers (Xcore2) ───────────────────────────────────────
find() { # as if 2 days had passed: the test cannot set the time of the last change
    local a; local -a args=()
    while [ $# -gt 0 ]; do a="$1"; shift; if [ "$a" = -ctime ]; then echo "$1" >> "$LOG"; shift; else args+=("$a"); fi; done
    command find "${args[@]}"
}
: > "$LOG"
mkdir -p "$INSTALL_DIR/.rst-stage.Abc123" "$B/.web-restore.Abc123" "$INSTALL_DIR/profiles/.new.Abc123" "$INSTALL_DIR/profiles/p1"
touch "$INSTALL_DIR/.rst-stage.Abc123/secrets.conf" "$INSTALL_DIR/.mtproxymax.Abc123" "$STATS/.mtproxymax.Abc123" "$CONFIG_DIR/.mtproxymax.Abc123" "$INSTALL_DIR/.mtproxymax-sync.lock"
ln -s "$SECRETS_FILE" "$INSTALL_DIR/.mtproxymax.link12"
printf '.mtproxymax.Abc123|user_traffic\n' > "$STATS/.replace_files"
_clean_leftovers
check "only things older than a day" "+0" "$(sort -u "$LOG")"
check "temporary files and half-unpacked archives go" "" "$(ls -d "$INSTALL_DIR"/.rst-stage.* "$INSTALL_DIR/.mtproxymax.Abc123" "$CONFIG_DIR"/.mtproxymax.* "$INSTALL_DIR"/profiles/.new.* 2>/dev/null)"
check "what is still needed stays" 5 "$(ls -d "$B/.web-restore.Abc123" "$INSTALL_DIR/profiles/p1" "$SECRETS_FILE" "$INSTALL_DIR/.mtproxymax-sync.lock" "$STATS/.mtproxymax.Abc123" | grep -c .)"
unset -f find
rm -f "$STATS/.replace_files"

# ── Removed users on a slave (Xbot-1) ────────────────────────
printf -v TODAY '%(%Y-%m-%d)T' -1
days() { printf 'old|2026-01-05|1|2\nzz|2026-01-05|3|4\n*|2026-01-05|4|6\n' > "$STATS/daily_traffic"; printf 'old|%s|1|1\nzz|%s|1|1\n*|%s|2|2\n' "$TODAY" "$TODAY" "$TODAY" > "$STATS/daily_traffic_now"; }
count() { grep -c "^$1|" "$STATS/daily_traffic" "$STATS/daily_traffic_now" | cut -d: -f2 | tr '\n' ' '; }
load_secrets
days; quiet _daily_close
check "on a normal server the sweep keeps all users" "1 1 " "$(count zz)"
REPLICATION_ROLE=slave
quiet _daily_close
check "a slave drops the days of a removed user" "0 0 " "$(count zz)"
check "and keeps the others and the server" "1 1 1 1 " "$(count old)$(count '\*')"
inode=$(ls -i "$STATS/daily_traffic"); quiet _daily_close
check "nothing is written when nobody is gone" "$inode" "$(ls -i "$STATS/daily_traffic")"
SECRETS_LABELS=(); days; quiet _daily_close
check "an empty user list deletes nothing" "1 1 " "$(count zz)"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
