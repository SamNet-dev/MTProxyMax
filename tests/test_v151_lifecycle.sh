#!/bin/bash
# Install, reinstall, uninstall, update, restore and clone: users are never lost without a
# question and a backup, and nothing is reported as done that did not happen.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
SYSTEMD_DIR="$TEST_ROOT/systemd" INITD_DIR="$TEST_ROOT/init.d"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$SYSTEMD_DIR" "$INITD_DIR"
SRC="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SRC"
_HOST_STATE_DIR="$TEST_ROOT/host" # heal notes the old kernel values there
trap 'rm -rf "$TEST_ROOT"' EXIT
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
yes_if() { "$@" >/dev/null 2>&1 && echo yes || echo no; }

LOG="$TEST_ROOT/commands.log"
RUNNING=false RESTART_RC=0
: > "$LOG"
check_root() { :; }
docker() { echo "docker $*" >> "$LOG"; case "$1" in ps) echo "${CONTAINERS:-}" ;; esac; return 0; }
systemctl() { echo "systemctl $*" >> "$LOG"; }
iptables() { return 1; }
iptables-save() { :; }
ip6tables-save() { :; }
ipset() { :; }
sysctl() { echo "sysctl $*" >> "$LOG"; [ "$1" = -n ] && echo "${CT_MAX:-}"; return 0; }
nft() { :; }
curl() { return 1; }
free() { echo "Mem: 1 1 1"; }
detect_init_system() { echo systemd; }
is_proxy_running() { [ "$RUNNING" = true ]; }
restart_proxy_container() { echo restart >> "$LOG"; return "$RESTART_RC"; }
run_proxy_container() { echo run >> "$LOG"; return "$RESTART_RC"; }
start_proxy_container() { echo start >> "$LOG"; }
generate_telemt_config() { return 0; }
flush_traffic_to_disk() { :; }
ensure_background_service() { return 0; }
telegram_service_running() { return 0; }
get_public_ip() { echo 192.0.2.1; }
logged() { grep -c -- "$1" "$LOG"; }

reset_state() {
    rm -rf "$INSTALL_DIR"
    mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"
    : > "$LOG"
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" > "$SETTINGS_FILE"
    printf 'alice|%s|1|true|0|0|0|0||\n' 0123456789abcdef0123456789abcdef > "$SECRETS_FILE"
    load_settings; load_secrets; load_upstreams
}
users() { grep -v '^#' "$SECRETS_FILE" 2>/dev/null | cut -d'|' -f1 | tr '\n' ' '; }

echo "Install, update, restore and clone"

# ── Which system is this (A23) ───────────────────────────────
os_of() (
    # The function reads a fixed path; give it another one
    eval "$(declare -f detect_os | sed "s#/etc/#${TEST_ROOT}/etc/#g")"
    mkdir -p "$TEST_ROOT/etc"
    printf '%s\n' "$1" 'VERSION="9"' > "$TEST_ROOT/etc/os-release"
    detect_os
)
check "AlmaLinux is known" rhel "$(os_of 'ID="almalinux"')"
check "Oracle Linux is known" rhel "$(os_of 'ID="ol"')"
check "Raspbian is known" debian "$(os_of 'ID=raspbian')"
check "an unknown derivative goes by ID_LIKE" debian "$(os_of $'ID=neon\nID_LIKE="ubuntu debian"')"
check "a foreign system stays unknown" unknown "$(os_of 'ID=arch')"

# ── Domain names (A30) ───────────────────────────────────────
for d in . .. -x.com x-.com 'a b.com' x..y .a.com a.com. a.com, ,a.com localhost 'a_b.com' ' '; do
    check "domain '$d' is refused" no "$(yes_if validate_domain "$d")"
done
for d in cloudflare.com www.a-b.co.uk xn--80ak6aa92e.com 'a.com, b.com' 1.2.3.4; do
    check "domain '$d' is accepted" yes "$(yes_if validate_domain "$d")"
done

# ── Heal (A17, A28) ──────────────────────────────────────────
CT_MAX=1048576; : > "$LOG"; RUNNING=true; run_heal >/dev/null 2>&1
check "heal does not lower the conntrack limit" 0 "$(logged 'conntrack_max=')"
CT_MAX=1000; : > "$LOG"; run_heal >/dev/null 2>&1
check "heal raises a small conntrack limit" 1 "$(logged 'conntrack_max=')"
RUNNING=false
if [ ! -e /tmp/.mtproxymax_stopped ]; then
    : > "$LOG"; touch /tmp/.mtproxymax_stopped; run_heal >/dev/null 2>&1; rm -f /tmp/.mtproxymax_stopped
    check "heal leaves a proxy alone that was stopped on purpose" 0 "$(logged '^start')"
fi

# ── Uninstall on a default install (A6) ──────────────────────
check "geo-block cleanup without any geo-block works in the CLI" yes \
    "$( (set -eo pipefail; geoblock_remove_all >/dev/null 2>&1; echo yes) )"

# ── Profiles and snapshots (A12, A13) ────────────────────────
reset_state; RUNNING=true
profile_save p1 >/dev/null; run_snapshot create s1 >/dev/null
echo '198.51.100.2' > "$BANLIST_FILE"; echo 's5|socks5|127.0.0.1:1080||10||true' > "$UPSTREAMS_FILE"
echo 'MTP-1|0' > "$VOUCHERS_FILE"
profile_load p1 >/dev/null 2>&1
check "profile load succeeds" 0 "$?"
check "profile load removes a later upstream" no "$(yes_if [ -e "$UPSTREAMS_FILE" ])"
check "profile load removes later bans" no "$(yes_if [ -e "$BANLIST_FILE" ])"
check "profile load keeps vouchers" yes "$(yes_if [ -e "$VOUCHERS_FILE" ])"
check "profile load made a backup" 1 "$(ls "$BACKUP_DIR" | grep -c before-profile)"
echo '198.51.100.2' > "$BANLIST_FILE"; : > "$LOG"
run_snapshot restore s1 >/dev/null 2>&1
check "snapshot restore removes later bans" no "$(yes_if [ -e "$BANLIST_FILE" ])"
check "snapshot restore restarts a running proxy" 1 "$(logged '^restart')"
RESTART_RC=1; out=$(run_snapshot restore s1 2>&1); rc=$?; RESTART_RC=0
check "snapshot restore reports a proxy that does not start" "1 0" "$rc $(printf '%s' "$out" | grep -c "restored")"
rm -f "$PROFILES_DIR/p1/MANAGED_FILES"; echo '198.51.100.2' > "$BANLIST_FILE"
profile_load p1 >/dev/null 2>&1
check "a profile of an old version leaves unknown files alone" yes "$(yes_if [ -e "$BANLIST_FILE" ])"
CONTAINERS=$'mtproxymax\nmtproxymax-9443'; : > "$LOG"; profile_load p1 >/dev/null 2>&1; CONTAINERS=""
check "an instance that the profile does not have is removed" 1 "$(logged 'docker rm -f mtproxymax-9443')"

# ── Import and restore (A18, A19) ────────────────────────────
reset_state; RUNNING=false
migrate_export "$TEST_ROOT/plain.tgz" >/dev/null
mkdir "$TEST_ROOT/m"; tar xzf "$TEST_ROOT/plain.tgz" -C "$TEST_ROOT/m"
printf '%s\n' "REPLICATION_ENABLED='true'" "REPLICATION_ROLE='master'" >> "$TEST_ROOT/m/settings.conf"
tar czf "$TEST_ROOT/master.tgz" -C "$TEST_ROOT/m" .
printf '%s\n' "REPLICATION_ENABLED='false'" "REPLICATION_ROLE='slave'" >> "$SETTINGS_FILE"
echo '198.51.100.2' > "$BANLIST_FILE"
migrate_import "$TEST_ROOT/master.tgz" >/dev/null 2>&1
check "import works" 0 "$?"
check "import keeps the replication role of this server" "false slave" \
    "$(. "$SETTINGS_FILE"; echo "$REPLICATION_ENABLED $REPLICATION_ROLE")"
check "import removes bans that the archive does not have" no "$(yes_if [ -e "$BANLIST_FILE" ])"
# A backup folder that cannot be written (also for root): a file is in its place
rm -rf "$BACKUP_DIR"; : > "$BACKUP_DIR"
secret_row="bob|fedcba9876543210fedcba9876543210|1|true|0|0|0|0||"
echo "$secret_row" >> "$SECRETS_FILE"
out=$(migrate_import "$TEST_ROOT/plain.tgz" 2>&1); rc=$?
check "import stops without a backup" "1 alice bob " "$rc $(users)"
check "import does not claim a backup" 0 "$(printf '%s' "$out" | grep -c 'backed up to')"
echo y | restore_backup "$TEST_ROOT/plain.tgz" >/dev/null 2>&1
check "restore stops without a backup" "1 alice bob " "$? $(users)"
echo y | restore_backup "$TEST_ROOT/plain.tgz" --force >/dev/null 2>&1
check "restore --force goes on" "0 alice " "$? $(users)"
echo "$secret_row" >> "$SECRETS_FILE"
migrate_import "$TEST_ROOT/plain.tgz" --force >/dev/null 2>&1
check "import --force goes on" "0 alice " "$? $(users)"
rm -f "$BACKUP_DIR"

# ── Clone line (A8, A9, A24) ─────────────────────────────────
reset_state
cat >> "$SETTINGS_FILE" <<'CONF'
TELEGRAM_BOT_TOKEN='1:BOTTOKEN'
DDNS_CF_TOKEN='CFTOKEN'
CUSTOM_IP='203.0.113.9'
CLIENT_MSS='tspu'
CONF
sed -i.bak "s/^PROXY_PORT=.*/PROXY_PORT='8443'/" "$SETTINGS_FILE"
printf '%s\n' 'direct|direct||||10||true' 'sx|socks5|127.0.0.1:1080|user|SOCKSPASS|10||true' > "$UPSTREAMS_FILE"
bundle_of() { sed -n 's/.* bootstrap \([A-Za-z0-9+/=]\{40,\}\).*/\1/p'; }
line=$(run_clone_link 2>&1); bundle=$(printf '%s\n' "$line" | sed 's/\x1b\[[0-9;]*m//g' | bundle_of)
content=$(printf '%s' "$bundle" | base64 -d | tar xzOf -)
check "the bundle has the settings" 1 "$(printf '%s' "$content" | grep -c "PROXY_PORT='8443'")"
check "the bundle has no token, password or own address" 0 \
    "$(printf '%s' "$content" | grep -cE 'BOTTOKEN|CFTOKEN|SOCKSPASS|203\.0\.113')"
check "the line downloads the script" 1 "$(printf '%s' "$line" | grep -c 'curl .*mtproxymax.sh.* bash .* bootstrap ')"
line=$(run_clone_link --with-passwords 2>&1)
content=$(printf '%s\n' "$line" | sed 's/\x1b\[[0-9;]*m//g' | bundle_of | base64 -d | tar xzOf -)
check "--with-passwords includes them" 3 "$(printf '%s' "$content" | grep -cE 'BOTTOKEN|CFTOKEN|SOCKSPASS')"
check "--with-passwords warns" 1 "$(printf '%s' "$line" | grep -c 'CONTAINS YOUR PASSWORDS')"

install_docker() { :; }
wait_for_docker() { :; }
check_dependencies() { :; }
_check_proxy_port() { [ "$1" != "${BUSY:-}" ] || { log_error "Port $1 is already in use"; return 1; }; }
show_install_summary() { echo SUMMARY; }
_install_program_files() { echo program >> "$LOG"; }
rm -rf "$INSTALL_DIR"; : > "$LOG"; PROXY_PORT=443 CUSTOM_IP="" CLIENT_MSS="" TELEGRAM_BOT_TOKEN="" DDNS_CF_TOKEN=""
BUSY=8443 run_bootstrap "$bundle" >/dev/null 2>&1
check "bootstrap with a busy port changes nothing" "1 no" "$? $(yes_if [ -e "$INSTALL_DIR" ])"
PROXY_PORT=443
run_bootstrap "$bundle" >/dev/null 2>&1
check "bootstrap installs a fresh server" "0 1 1" "$? $(logged '^program') $(logged '^run')"
check "bootstrap takes the settings" "8443 tspu" "$(. "$SETTINGS_FILE"; echo "$PROXY_PORT $CLIENT_MSS")"
reset_state; RUNNING=true; touch "$INSTALL_DIR/mtproxymax"
echo "CUSTOM_IP='192.0.2.7'" >> "$SETTINGS_FILE"
run_bootstrap "$bundle" >/dev/null 2>&1
check "bootstrap on a running proxy restarts it" "0 1" "$? $(logged '^restart')"
check "bootstrap keeps users and the own address" "8443 192.0.2.7 alice " \
    "$(. "$SETTINGS_FILE"; echo "$PROXY_PORT $CUSTOM_IP $(users)")"
check "bootstrap refuses other files" 1 \
    "$(mkdir -p "$TEST_ROOT/evil"; : > "$TEST_ROOT/evil/mtproxymax"
       run_bootstrap "$(tar czf - -C "$TEST_ROOT/evil" . | base64 | tr -d '\n')" >/dev/null 2>&1; echo $?)"

# ── Installer (A3, A22) ──────────────────────────────────────
show_banner() { :; }
show_main_menu() { echo MENU; }
sync_domain_cert_len() { :; }
build_telemt_image() { :; }
remove_replication_service() { :; }
read_choice() { local a; read -r a <&3; echo "${a:-${2:-}}"; }
installer() (
    # $1: answers for the menus, $2: answers for the other questions
    exec 3< <(printf '%s' "$1")
    printf '%s' "$2" | { run_installer; exit $?; } 2>&1
)
reset_state; RUNNING=false; touch "$INSTALL_DIR/mtproxymax"
echo "$secret_row" >> "$SECRETS_FILE"
installer $'2\n\n' $'\n' > "$TEST_ROOT/out"
check "reinstall keeps users by default" "0 alice bob " "$? $(users)"
check "reinstall makes a backup" 1 "$(ls "$BACKUP_DIR" | grep -c before-reinstall)"
installer $'2\n2\n' $'yes\n' > "$TEST_ROOT/out"
check "a clean reinstall needs the typed word" "alice bob " "$(users)"
rm -rf "$BACKUP_DIR"; : > "$BACKUP_DIR"
installer $'2\n2\n' $'delete\n' > "$TEST_ROOT/out"
check "a clean reinstall stops without a backup" "1 alice bob " "$? $(users)"
rm -f "$BACKUP_DIR"
installer $'2\n2\n1\n' $'delete\n8000\n\n\n\n\n\nneu\nn\n' > "$TEST_ROOT/out"
check "a confirmed clean reinstall starts from scratch" "0 neu " "$? $(users)"
rm -f "$SETTINGS_FILE" "$SECRETS_FILE" "$INSTALL_DIR/mtproxymax"
BUSY=443; installer $'1\n' $'443\n8000\n\n\n\n\n\nneu\nn\n' > "$TEST_ROOT/out"
check "a busy port is asked again" "0 8000" "$? $(. "$SETTINGS_FILE"; echo "$PROXY_PORT")"
rm -f "$SETTINGS_FILE" "$SECRETS_FILE"
BUSY="" RESTART_RC=1; installer $'1\n' $'\n\n\n\n\n\nneu\nn\n' > "$TEST_ROOT/out"
check "an install whose proxy does not start fails, without links" "1 0" "$? $(grep -c 'SUMMARY\|MENU' "$TEST_ROOT/out")"
RESTART_RC=0
main_choice() { run_installer() { echo INSTALLER; }; check_update_sha_bg() { :; }; cli_main "" 2>/dev/null; }
check "settings without a program open the installer" INSTALLER "$(main_choice | head -n 1)"

# ── Autostart after Docker was stopped (A16) ─────────────────
setup_autostart >/dev/null 2>&1
check "the unit is started together with Docker" 1 "$(grep -c '^WantedBy=.*docker.service' "$SYSTEMD_DIR/mtproxymax.service")"

# ── Self-update (A20, A21, A27) ──────────────────────────────
reset_state
NEW="$TEST_ROOT/new.sh"
sed 's/^VERSION=.*/VERSION="9.9-LTS"/' "$SRC" > "$NEW"
curl() {
    local out="" prev=""
    for a in "$@"; do [ "$prev" = -o ] && out="$a"; prev="$a"; done
    [ -n "$out" ] && cp "$SERVE" "$out"
}
# The installed script only notes how it is called
installed() { printf '#!/bin/bash\n[ "$1" = version ] && echo old || echo "$*" >> %q\n' "$TEST_ROOT/calls" > "$INSTALL_DIR/mtproxymax"; chmod +x "$INSTALL_DIR/mtproxymax"; }
cut_at=$(grep -n '^uninstall() {' "$NEW" | cut -d: -f1)
head -n "$((cut_at - 1))" "$NEW" > "$TEST_ROOT/cut.sh"
installed; before=$(cksum < "$INSTALL_DIR/mtproxymax")
SERVE="$TEST_ROOT/cut.sh"; self_update --yes >/dev/null 2>&1
check "an incomplete script is refused" "1 $before" "$? $(cksum < "$INSTALL_DIR/mtproxymax")"
SERVE="$TEST_ROOT/bad.sh"; sed 's/^cli_main() {/cli_main() { return 1;/' "$NEW" > "$SERVE"; self_update --yes >/dev/null 2>&1
check "a script that does not run is refused" "1 $before" "$? $(cksum < "$INSTALL_DIR/mtproxymax")"
SERVE="$NEW"; echo n | self_update >/dev/null 2>&1
check "without a yes nothing is installed" "$before" "$(cksum < "$INSTALL_DIR/mtproxymax")"
SERVE="$NEW"; self_update --check > "$TEST_ROOT/out" 2>/dev/null </dev/null
check "--check tells about an update and installs nothing" "$? yes no" "0 $(yes_if grep -q "Update found" "$TEST_ROOT/out") $(yes_if cmp -s "$NEW" "$INSTALL_DIR/mtproxymax")"

# The new script continues the update: make it note its call too
sed "s#^main() {#main() { [ \"\$1\" != post-update ] || { echo \"\$*\" >> '$TEST_ROOT/calls'; exit 0; }#" "$NEW" > "$TEST_ROOT/serve.sh"
SERVE="$TEST_ROOT/serve.sh"; echo y | self_update > "$TEST_ROOT/out" 2>&1
check "a complete script is installed" "0 yes" "$? $(yes_if cmp "$SERVE" "$INSTALL_DIR/mtproxymax")"
check "the new script finishes the update" "post-update --engine" "$(tail -n 1 "$TEST_ROOT/calls" 2>/dev/null)"
check "the previous script is kept" 1 "$(ls "$BACKUP_DIR" | grep -c '^mtproxymax\.v')"
check "messages still work after an update check" hello "$( { self_update >/dev/null 2>&1; echo hello >&2; } 2>&1 )"

# ── Engine step of the update ────────────────────────────────
echo "3.5.17-0000000" > "$INSTALL_DIR/.telemt_version"
TELEMT_MIN_VERSION=3.5.17 TELEMT_COMMIT=1111111
check "another commit of the same release is an update" yes "$(yes_if _engine_update_due)"
echo "3.5.17-1111111" > "$INSTALL_DIR/.telemt_version"
check "the pinned engine is up to date" no "$(yes_if _engine_update_due)"
echo "3.6.0-2222222" > "$INSTALL_DIR/.telemt_version"
check "a newer engine is left alone" no "$(yes_if _engine_update_due)"
echo "3.5.17-0000000" > "$INSTALL_DIR/.telemt_version"
build_telemt_image() { echo "3.5.17-1111111" > "$INSTALL_DIR/.telemt_version"; }
restart_proxy_container() { grep -c 0000000 "$INSTALL_DIR/.telemt_version" >/dev/null; }
RUNNING=true; _update_engine >/dev/null 2>&1
check "an engine that does not start is taken back" "1 3.5.17-0000000" "$? $(cat "$INSTALL_DIR/.telemt_version")"

# ── Uninstall (A15) ──────────────────────────────────────────
# Everything that would touch this machine only notes its name
last_firewall_step() (
    for _f in _host_tuning run_ssh_shield scanner_shield_off geoblock_remove_all traffic_tracking_teardown speed_limit_clear _firewall_remove_all; do
        eval "$_f() { echo $_f >> '$TEST_ROOT/steps'; }"
    done
    nft() { :; }; rm() { :; }; rmdir() { :; }
    : > "$TEST_ROOT/steps"; _remove_host_state >/dev/null 2>&1
    tail -n 1 "$TEST_ROOT/steps"
)
check "the full firewall clean-up comes last" _firewall_remove_all "$(last_firewall_step)"

# ── Update notice (A31) ──────────────────────────────────────
curl() { echo contacted >> "$LOG"; }
: > "$LOG"; AUTO_UPDATE_ENABLED=false; _UPDATE_BADGE="$TEST_ROOT/badge"; touch "$_UPDATE_BADGE"
check_update_sha_bg; wait
check "update notice off: no request and no notice" "0 no" "$(logged contacted) $(yes_if [ -e "$_UPDATE_BADGE" ])"

printf '\n%s tests, %s failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
