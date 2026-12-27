#!/bin/bash
# Restore on a WEB server, maintenance mode in the overviews, Ctrl-D in the menus, wrong
# arguments, and guards that no other test looked at.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "${T:?}"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups" "$CONFIG_DIR"
SCRIPT="${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}"
cp "$SCRIPT" "$INSTALL_DIR/mtproxymax"
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
trap 'rm -rf "${T:?}"' EXIT
set +e
BACKUP_DIR="$T/app/backups"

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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$3" ;; *) check "$1" no no ;; esac; }

STATE=running
check_root() { :; }
is_proxy_running() { [ "$STATE" != stopped ]; }
proxy_state() { echo "$STATE"; }
docker() { return 1; }
curl() { return 1; }
get_public_ip() { echo 203.0.113.1; }
get_proxy_uptime() { echo 60; }
reload_proxy_config() { :; }
clear_screen() { :; }
press_any_key() { :; }
backup_cloud_push() { :; }
telegram_service_running() { return 0; }
_firewall_rule_live() { return 0; }
sleep() { :; }
K=0123456789abcdef0123456789abcdef
users() {
    local l
    : > "$SECRETS_FILE"
    for l in "$@"; do printf '%s|%s|1700000000|true|0|0|0|0||\n' "$l" "$K" >> "$SECRETS_FILE"; done
    load_secrets
}
row() { grep "^$1|" "$SECRETS_FILE"; }
names() { cut -d'|' -f1 "$SECRETS_FILE" | grep -v '^#' | tr '\n' ' '; }
settings() { printf "PROXY_PORT='443'\nPROXY_DOMAIN='cover.example'\nCUSTOM_IP=''\nBLOCKLIST_COUNTRIES=''\nREPLICATION_ROLE='standalone'\n" > "$SETTINGS_FILE"; load_settings; }
saved_ip() { sed -n "s/^CUSTOM_IP='\(.*\)'/\1/p" "$SETTINGS_FILE"; }
empty_backups() { find "${T:?}/app/backups" -mindepth 1 -delete; }
# A command as the CLI runs it: with errexit and without input. Output in $OUT, status in $RC
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null); RC=$?; }
no() { cli "${@:2}"; check "$1" 1 "$RC"; }

echo "Round 3: restore, maintenance, menus, arguments"
settings

# ── A restore on a server with a WEB endpoint keeps the old state ──
extract_real=$(declare -f _extract_verified_web_archive)
_extract_verified_web_archive() { tar xzf "$1" -C "$2"; }
_telemt_web_config() { [ "$1" != check-native ] || ! grep -c broken "$3" >/dev/null; }
restart_proxy_container() { :; }
_engine_config_in_sync() { :; }
web_archive() { # with user ann only
    mkdir -p "$T/a/web_state"
    echo '{}' > "$T/a/web_state/.web-import.json"
    echo 'x = 1' > "$T/a/web_state/config.toml"
    users ann
    cp "$SECRETS_FILE" "$SETTINGS_FILE" "$T/a/"
    tar -czf "$T/web.tgz" -C "$T/a" .
}
now_with_web() { users ann precious; echo "${1:-ok}" > "$CONFIG_DIR/.web-import.json"; echo 'y = 2' > "$CONFIG_DIR/config.toml"; }
saved_users() { tar xzOf "$1" ./secrets.conf 2>/dev/null | grep -c '^precious|'; }
if command -v flock >/dev/null 2>&1; then
    web_archive
    for how in restore migrate; do
        empty_backups; now_with_web
        if [ "$how" = restore ]; then OUT=$(restore_backup "$T/web.tgz" 2>&1 <<< y); RC=$?
        else OUT=$(migrate_import "$T/web.tgz" 2>&1 </dev/null); RC=$?; fi
        check "$how: works" "0 ann " "$RC $(names)"
        file=$(ls "$BACKUP_DIR"/mtproxymax-before-"$how"-*.tar.gz 2>/dev/null)
        check "$how: the replaced users are in a backup" 1 "$(saved_users "$file")"
        gone=""
        for p in $(printf '%s\n' "$OUT" | grep -oE "$BACKUP_DIR/[^ ]*"); do [ -e "$p" ] || gone+="$p "; done
        check "$how: names no file that is gone" "" "$gone"
    done
    empty_backups; now_with_web broken
    restore_backup "$T/web.tgz" >/dev/null 2>&1 <<< y
    check "a damaged WEB state can be replaced" "0 ann " "$? $(names)"
    check "and the users before it are kept too" 1 "$(saved_users "$BACKUP_DIR"/mtproxymax-before-restore-*)"
    check "readable only for root" 600 "$(stat -c %a "$BACKUP_DIR"/mtproxymax-before-restore-*)"

    empty_backups; rmdir "$BACKUP_DIR"; : > "$BACKUP_DIR" # unusable, also for root
    now_with_web
    restore_backup "$T/web.tgz" >/dev/null 2>&1 <<< y
    check "without a backup nothing changes" "1 ann precious " "$? $(names)"
    OUT=$(restore_backup "$T/web.tgz" --force 2>&1 <<< y); RC=$?
    check "--force goes on without one" "0 ann " "$RC $(names)"
    has "and says so" "because of --force" "$OUT"
    check "and leaves no copy behind" "" "$(find "$INSTALL_DIR" -name '.web-restore*')"
    now_with_web
    migrate_import "$T/web.tgz" --force >/dev/null 2>&1 </dev/null
    check "migrate import --force too" "0 ann " "$? $(names)"
    rm -f "$T/app/backups"; mkdir "$BACKUP_DIR"
fi
rm -f "$T/app/mtproxy/.web-import.json" "$T/app/mtproxy/config.toml"
eval "$extract_real"

# ── Maintenance mode is visible ──────────────────────────────
settings; users ann
echo 443 > "$MAINTENANCE_FILE"
for c in status health doctor verify digest; do
    cli "$c"
    has "$c shows maintenance mode" "new connections are rejected" "$OUT"
done
cli doctor
hasnt "doctor does not call it healthy" "All checks passed" "$OUT"
cli status --json
has "status --json has a field for it" '"maintenance": true' "$OUT"
cli _internal-port-note
has "the bot gets a note" "Maintenance mode is on" "$OUT"
OUT=$(show_main_menu 2>&1 </dev/null)
has "the main menu shows it" "MAINTENANCE: new connections are rejected" "$OUT"
if [ "$(id -u)" -eq 0 ]; then
    _firewall_rule_live() { return 1; }
    cli status
    has "a missing firewall rule is not called active" "its firewall rule is missing" "$OUT"
    _firewall_rule_live() { return 0; }
fi
rm -f "$T/app/.maintenance"
for c in status health doctor verify digest _internal-port-note; do
    cli "$c"
    hasnt "$c is quiet without it" "aintenance" "$OUT"
done
cli status --json
has "status --json: off" '"maintenance": false' "$OUT"

# ── End of input is no answer ────────────────────────────────
OUT=$(read_choice Choice 1 2>/dev/null </dev/null); RC=$?
check "Ctrl-D does not choose the default" "1 " "$RC $OUT"
OUT=$(read_choice Choice 0 2>/dev/null </dev/null); RC=$?
check "but goes back in a menu" "0 0" "$RC $OUT"
check "every prompt in the menus handles the end of the input" "" "$(awk '
    /^show_stealth_menu\(\)/ { on = 1 } /^# .* Section 19/ { on = 0 }
    on && /[^a-z_]read -r/ && !/\|\|/ && !/<<</ && !/while / { print NR ": " $0 }' "$INSTALL_DIR/mtproxymax")"

# The real one drops input that is already there
eval "$(declare -f read_choice | sed '/read -rn 256/d')"
menu() { OUT=$(printf "$2" | "$1" 2>&1); }
called() { if [ -e "$T/called" ]; then echo yes; rm -f "$T/called"; else echo no; fi; }
voucher_create() { : > "$T/called"; }
change_web_access() { : > "$T/called"; }
apply_web_config() { : > "$T/called"; }
speed_limit_set() { : > "$T/called"; }
disable_expired_real=$(declare -f secret_disable_expired)
secret_disable_expired() { : > "$T/called"; }

users ann; SECRETS_NOTES[0]="keep me"; save_secrets >/dev/null 2>&1
menu show_secrets_menu '8\nann\n'
has "Ctrl-D keeps a note" "|keep me|" "$(row ann)"
menu show_secrets_menu '8\nann\n\n'
has "Enter keeps a note" "|keep me|" "$(row ann)"
menu show_secrets_menu '8\nann\nclear\n'
hasnt "'clear' deletes it" "keep me" "$(row ann)"
menu show_voucher_menu '1\n'; check "Ctrl-D creates no voucher" no "$(called)"
menu show_voucher_menu '1\n1\n10G\n'; check "also at the last question" no "$(called)"
menu show_voucher_menu '1\n1\n10G\n30\n'; check "answers do" yes "$(called)"
menu show_web_menu '8\nwebu\n'; check "Ctrl-D disables no WEB user" no "$(called)"
menu show_web_menu '8\nwebu\n\n'; check "Enter neither" no "$(called)"
menu show_web_menu '8\nwebu\ndisable\n'; check "'disable' does" yes "$(called)"
mkdir -p "$CONFIG_DIR/.web-prepare-x"
menu show_web_menu 'a\n'; check "Ctrl-D applies no WEB endpoint" no "$(called)"
menu show_web_menu 'a\n\n'; check "Enter takes the folder that is shown" yes "$(called)"
menu show_secrets_menu 'd\n'; check "Ctrl-D disables no expired user" no "$(called)"
menu show_speed_limit_menu '1\nglobal\n8000\n'; check "Ctrl-D sets no speed limit" no "$(called)"
eval "$disable_expired_real"

left() { [ -e "$BACKUP_DIR/mtproxymax-20200101-000000.tar.gz" ] && echo yes || echo no; }
touch "$BACKUP_DIR"/mtproxymax-20260101-00000{1,2,3}.tar.gz
touch -t 202001010000 "$BACKUP_DIR/mtproxymax-20200101-000000.tar.gz"
menu show_about '9\n'; check "Ctrl-D deletes no backup" yes "$(left)"
menu show_about '9\n\n\n'; check "Enter neither" yes "$(left)"
menu show_about '9\n\ny\n'; check "a yes does" no "$(left)"

rsync() { :; }; ssh() { :; }; ssh-keygen() { : > "$T/called"; }
stop_replication_service() { :; }
role() { grep "^REPLICATION_ROLE=" "$SETTINGS_FILE" | cut -d"'" -f2; }
for r in standalone slave; do
    settings; REPLICATION_ROLE="$r"; save_settings >/dev/null 2>&1
    menu replication_setup_wizard ''
    check "Ctrl-D in the replication wizard: still $r" "$r no" "$(role) $(called)"
    menu replication_setup_wizard '\n'
    check "Enter too" "$r no" "$(role) $(called)"
done
unset -f rsync ssh ssh-keygen
settings; users ann
OUT=$(run_onboard_wizard bob 2>&1 </dev/null); RC=$?
check "Ctrl-D creates no user" "1 ann " "$RC $(names)"

# ── Right values in the overviews ────────────────────────────
get_cumulative_proxy_stats() { echo "5000000000 70000000000 0"; }
STATE=stopped
for c in status digest; do cli "$c"; has "$c shows the traffic of a stopped proxy" "65.19 GB" "$OUT"; done
OUT=$(show_main_menu 2>&1 </dev/null); has "the main menu too" "65.19 GB" "$OUT"
STATE=running
plain() { printf '%s\n' "$OUT" | sed 's/\x1b\[[0-9;]*m//g'; }
cli digest
check "no country: geo-blocking is off" off "$(plain | sed -n 's/.*Geo-Blocking: *//p')"
BLOCKLIST_COUNTRIES=ir; save_settings >/dev/null 2>&1; cli digest
check "with one it is named" "blacklist (ir)" "$(plain | sed -n 's/.*Geo-Blocking: *//p')"
settings
echo 60 > "$T/up"
get_proxy_uptime() { cat "$T/up"; }
restart_proxy_container() { echo 7200 > "$T/up"; }
OUT=$(printf '1\n3\n0\n' | show_main_menu 2>&1)
has "the main menu shows the uptime" "Uptime: $(format_duration 60) " "$(plain)"
has "and the new one after a restart" "Uptime: $(format_duration 7200) " "$(plain)"
menu show_replication_menu ''; hasnt "a standalone server receives nothing" "Receiving config" "$OUT"
REPLICATION_ROLE=slave; save_settings >/dev/null 2>&1
menu show_replication_menu ''; has "a slave does" "Receiving config" "$OUT"

# ── Addresses for links ──────────────────────────────────────
settings
for a in 999.1.1.1 1.2.3 1.2.3.4.5 0.0.0.0 01.2.3.4 a:b ::::: :: 1:2:3 2001:db8::1::2 a..b; do
    no "ip refuses $a" ip "$a"
done
check "and saves none of them" "" "$(saved_ip)"
for a in 203.0.113.7 255.255.255.255 2001:db8::1 ::1 1:2:3:4:5:6:7:8 vpn.example.com proxy-1 1.example; do
    cli ip "$a"; check "ip takes $a" "0 $a" "$RC $(saved_ip)"
done
settings
menu show_settings_menu '2\n999.1.1.1\n'
has "the settings menu refuses a wrong one too" "Invalid IP address" "$OUT"

# ── Missing arguments ────────────────────────────────────────
users ann bob; SECRETS_AD_TAGS[0]="$K"; SECRETS_NOTES[0]=VIP; save_secrets >/dev/null 2>&1
no "secret adtag without a tag" secret adtag ann
check "keeps the tag" "VIP|$K" "$(row ann | cut -d'|' -f9-)"
cli secret adtag ann clear
check "secret adtag clear" "0 VIP|" "$RC $(row ann | cut -d'|' -f9-)"
cli tag ann clear
check "tag clear needs no terminal" "0 |" "$RC $(row ann | cut -d'|' -f9-)"
for c in weekend-pass holiday-bonus; do
    no "calendar $c without on or off" calendar "$c"
    has "shows the usage" "calendar $c <on|off>" "$OUT"
done
check "and switches nothing on" "" "$(grep true "$INSTALL_DIR/calendar.conf")"
cli calendar weekend-pass on
check "calendar weekend-pass on" "0 1" "$RC $(grep -c 'wp="true"' "$INSTALL_DIR/calendar.conf")"
no "happy-hours with equal start and end" happy-hours set 02:00-02:00
has "says what is possible" "00:00-23:59" "$OUT"
cli happy-hours set 22:00-04:00; check "over midnight is fine" 0 "$RC"

# ── Wrong arguments ──────────────────────────────────────────
_fetch_all_metrics() { :; }; _fetch_metrics() { :; }
engine_settings_begin() { :; }
apply_engine_settings() { save_settings; }
users ann bob carl
no "remove --dry-run of an unknown user" secret remove nope --dry-run
cli secret remove bob --dry-run; check "of a known one" "0 ann bob carl " "$RC $(names)"
no "a mistyped option of remove" secret remove bob --dry-runn
no "remove without a name" secret remove
no "a mistyped option of rotate --all" secret rotate --all --dryrun
no "rotate <label> --dry-run" secret rotate ann --dry-run
no "purge-disabled --dry-run" secret purge-disabled --dry-run
check "none of them changed a user" "ann bob carl 3" "$(names)$(grep -c "$K" "$SECRETS_FILE")"
cli secret remove bob; check "remove still works" "0 ann carl " "$RC $(names)"
no "generate-links bogus" secret generate-links bogus
cli secret generate-links txt "$T/links.txt"
check "generate-links txt" "0 yes" "$RC $([ -s "$T/links.txt" ] && echo yes)"
no "secret top bogus" secret top bogus
cli secret top conns; check "secret top conns" 0 "$RC"
no "secret list --tag without a tag" secret list --tag
no "speed-limit remove of an unknown port" speed-limit remove 7777
no "cover-shield target with a space" cover-shield target "x y"
no "also in the path" cover-shield target "https://x.example/a b"
no "export-client in an unknown format" export-client all bogus
no "telegram history bogus" telegram history bogus
empty_backups
no "backup lst" backup lst
no "backup --encrpyt" backup --encrpyt
check "makes no plain backup" "" "$(ls "$BACKUP_DIR")"
cli backup; check "backup" "0 1" "$RC $(ls "$BACKUP_DIR" | grep -c 'tar.gz$')"

# ── Guards that no test looked at ────────────────────────────
if command -v python3 >/dev/null 2>&1; then
    python3 -I - "$T/dots.tgz" <<'PY'
import hashlib, io, sys, tarfile
files = {"web_state/.web-import.json": b"{}", "web_state/config.toml": b"x = 1\n"}
sums = "".join("%s  %s\n" % (hashlib.sha256(data).hexdigest(), name) for name, data in files.items())
files.update({"web_state/VERSION": b"1\n", "web_state/SHA256SUMS": sums.encode(), "../outside": b"bad"})
with tarfile.open(sys.argv[1], "w:gz") as out:
    for name, data in files.items():
        info = tarfile.TarInfo(name)
        info.size = len(data)
        out.addfile(info, io.BytesIO(data))
PY
    mkdir -p "$T/stage/in"
    OUT=$(_extract_verified_web_archive "$T/dots.tgz" "$T/stage/in" secrets.conf 2>&1); RC=$?
    check "a WEB archive with ../ in a path is refused" "1 Invalid archive path." "$RC $OUT"
    check "and writes nothing outside" no "$([ -e "$T/stage/outside" ] && echo yes || echo no)"
fi

# With paths in the test folder: the real ones belong to the machine that runs this
eval "$(declare -f _lock_out_old_master | sed "s#/root/.ssh#$T/root/.ssh#g; s#/home/\*#$T/home/*#g")"
mkdir -p "$T/root/.ssh" "$T/home/adm/.ssh"
printf 'ssh-ed25519 AAAA1 admin@pc\nssh-ed25519 AAAA2 mtproxymax-replication\n' |
    tee "$T/root/.ssh/authorized_keys" > "$T/home/adm/.ssh/authorized_keys"
settings; REPLICATION_ROLE=slave; save_settings >/dev/null 2>&1
replication_promote >/dev/null 2>&1 <<< y
check "promote makes a master" master "$(role)"
for f in "$T/root/.ssh/authorized_keys" "$T/home/adm/.ssh/authorized_keys"; do
    check "and turns off only the key of the old master" "ssh-ed25519 AAAA1 admin@pc" "$(grep -v '^#' "$f")"
done

users ann
OUT=$(replication_apply secrets.conf 2>&1); RC=$?
check "a master does not take the files of another one" 1 "$RC"
has "and says why" "a master itself" "$OUT"
settings

telegram_remove_service() { : > "$T/called"; exit 9; } # the first step after the questions
for a in y YES no ''; do
    (printf '%s\nn\n' "$a" | uninstall) >/dev/null 2>&1
    check "uninstall does not start with '$a'" no "$(called)"
done
(printf 'yes\nn\n' | uninstall) >/dev/null 2>&1
check "but with 'yes'" yes "$(called)"

echo old > "$T/file"
(
    # The disk takes the text and keeps only a part of it
    dd() { local a; for a in "$@"; do case "$a" in of=*) printf 'ne' > "${a#of=}" ;; esac; done; }
    _replace_file_checked "$T/file" "new"$'\n'
)
check "a file that was not written completely is not used" "1 old" "$? $(cat "$T/file")"

users ann
printf 'old|%s|1700000000|true|0|0|0|2024-01-01T23:59:59Z||\nlater|%s|1700000000|true|0|0|0|2099-01-01T23:59:59Z||\n' "$K" "$K" >> "$SECRETS_FILE"
cli secret disable-expired
check "disable-expired switches off who has expired, and nobody else" "0 true false true" \
    "$RC $(row ann | cut -d'|' -f4) $(row old | cut -d'|' -f4) $(row later | cut -d'|' -f4)"

umask 022
settings; users ann
chmod 644 "$SECRETS_FILE" "$SETTINGS_FILE"
SECRETS_NOTES[0]=x; save_secrets >/dev/null 2>&1; save_settings >/dev/null 2>&1
check "saved users and settings are only for root" "600 600" "$(stat -c %a "$SECRETS_FILE") $(stat -c %a "$SETTINGS_FILE")"
for f in one two three; do echo old > "$T/$f"; chmod 644 "$T/$f"; done
_replace_file_checked "$T/one" "new"$'\n'
_replace_files_checked "$T/two" "new"$'\n' "$T/three" "new"$'\n'
check "and so is every other file that is replaced" "600 600 600" \
    "$(stat -c %a "$T/one") $(stat -c %a "$T/two") $(stat -c %a "$T/three")"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
