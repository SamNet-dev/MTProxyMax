#!/bin/bash
# The background service must run without Telegram, an update must be finished by the new
# script, host rules must come back at start, and rules can be removed by comment.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy"
SYSTEMD_DIR="$TEST_ROOT/systemd" INITD_DIR="$TEST_ROOT/init.d" RUNLEVELS_DIR="$TEST_ROOT/runlevels"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats" "$SYSTEMD_DIR" "$INITD_DIR" "$RUNLEVELS_DIR/default"

# The migration works only for the installed script
cp "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}" "$INSTALL_DIR/mtproxymax"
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

LOG="$TEST_ROOT/commands.log"
INIT=systemd
detect_init_system() { echo "$INIT"; }
systemctl() { echo "systemctl $*" >> "$LOG"; }
rc-service() { echo "rc-service $*" >> "$LOG"; }
setsid() { "$@"; }
rc-update() { echo "rc-update $*" >> "$LOG"; ln -sf "$INITD_DIR/$2" "$RUNLEVELS_DIR/default/$2"; }
id() { echo 0; }
check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
logged() { cat "$LOG" 2>/dev/null | grep -c -- "$1"; }
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
UNIT="$SYSTEMD_DIR/mtproxymax-telegram.service"

echo "Background service, update and host rules"

# ── Telegram off ─────────────────────────────────────────────
save_settings; load_settings
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=1; save_settings
quiet setup_telegram_service
for action in disable remove; do
    : > "$LOG"
    quiet cli_main telegram "$action"
    check "telegram ${action} keeps the service" yes "$([ -f "$UNIT" ] && echo yes)"
    check "telegram ${action} does not stop the service" 0 "$(logged 'systemctl \(stop\|disable\)')"
    check "telegram ${action} turns the bot off" 1 "$(grep -c "^TELEGRAM_ENABLED='false'" "$SETTINGS_FILE")"
done
check "telegram remove forgets the token" 1 "$(grep -c "^TELEGRAM_BOT_TOKEN=''" "$SETTINGS_FILE")"
check "the generated service script is valid" yes "$(bash -n "$BOT" && echo yes)"
check "the service never calls Telegram when it is off" 0 "$(grep 'mtproxymax" telegram sync-commands' "$BOT" | grep -vc 'TELEGRAM_ENABLED')"

# ── After an update ──────────────────────────────────────────
rm -f "$UNIT" "$BOT" "$INSTALL_DIR/.migrate.lock"; : > "$LOG"
echo "old" > "$INSTALL_DIR/mtproxymax-sync.sh"
out=$(_post_update_migrate status --json 2>&1)
check "the update step prints nothing" "" "$out"
check "the update step writes the bot script" yes "$([ -s "$BOT" ] && echo yes)"
check "the update step writes the sync script" 0 "$(grep -c '^old$' "$INSTALL_DIR/mtproxymax-sync.sh")"
check "the update step enables the service" 1 "$(logged 'systemctl enable mtproxymax-telegram')"
check "the update step does not wait for the service" 1 "$(logged 'systemctl restart --no-block mtproxymax-telegram')"
: > "$LOG"; _post_update_migrate status
check "it runs once for each version of the script" 0 "$(logged .)"
echo "# changed" >> "$INSTALL_DIR/mtproxymax"
_post_update_migrate stop
check "stop does not start the update step" 0 "$(logged .)"
echo "$$" > "$INSTALL_DIR/mtproxymax-telegram.pid"
_post_update_migrate secret
check "a command of the bot does not restart the bot" 0 "$(logged .)"
( _post_update_migrate sweep; echo "went on" >> "$LOG" )
check "the sweep of an old bot does the update step" 1 "$(logged 'restart --no-block')"
check "and leaves the sweep to the new bot" 0 "$(logged 'went on')"
rm -f "$INSTALL_DIR/mtproxymax-telegram.pid"
echo "# changed again" >> "$INSTALL_DIR/mtproxymax"; : > "$LOG"
for i in 1 2 3 4 5; do _post_update_migrate status & done; wait
check "five commands at once do it once" 1 "$(logged 'restart --no-block')"
id() { echo 1000; }
echo "# changed 3" >> "$INSTALL_DIR/mtproxymax"; : > "$LOG"; _post_update_migrate status
check "a user without root rights does not try" 0 "$(logged .)"
id() { echo 0; }
INIT=openrc; _post_update_migrate status; wait
check "OpenRC: the service is enabled" 1 "$(logged 'rc-update add mtproxymax-telegram')"
check "OpenRC: the service is restarted" 1 "$(logged 'rc-service mtproxymax-telegram restart')"

# ── Host rules at start ──────────────────────────────────────
apply_host_state() { echo "host state" >> "$LOG"; }
proxy_state() { echo running; }
: > "$LOG"; quiet start_proxy_container
check "start restores the host rules of a running proxy" 1 "$(logged 'host state')"

# ── Rules by comment ─────────────────────────────────────────
RULES="$TEST_ROOT/rules"
cat > "$RULES" <<'EOF'
*mangle
:OUTPUT ACCEPT [0:0]
-A OUTPUT -p tcp -m tcp --sport 443 --tcp-flags SYN,RST SYN -m comment --comment mtproxymax_mss -j TCPMSS --set-mss 1200
COMMIT
*filter
:INPUT ACCEPT [0:0]
-A INPUT -p tcp -m tcp --dport 443 -m comment --comment mtproxymax_shield -j DROP
-A INPUT -p tcp -m tcp --dport 9443 -m comment --comment mtproxymax_shield -j DROP
-A INPUT -p tcp -m tcp --dport 22 -m comment --comment "my mtproxymax_shield $(touch /tmp/never)" -j ACCEPT
-A INPUT -p tcp -m tcp --dport 80 -m comment --comment mtproxymax_shield2 -j ACCEPT
-A INPUT -s 203.0.113.9/32 -m comment --comment "two words; $(reboot)" -j DROP
-A INPUT -p tcp -j ACCEPT
COMMIT
EOF
iptables-save() { cat "$RULES"; }
iptables-restore() {
    local line
    [ "$1" = --noflush ] || return 1
    while IFS= read -r line; do
        case "$line" in "-D "*)
            grep -Fxv -- "-A ${line#-D }" "$RULES" > "$RULES.new"; mv "$RULES.new" "$RULES" ;;
        esac
    done
}
ip6tables-save() { :; }
ip6tables-restore() { echo "called" >> "$LOG"; }
: > "$LOG"
_ipt_delete_by_comment 'mtproxymax_(shield|mss)'; rc=$?
check "rules are removed on any port and in any table" "0 0" "$rc $(grep -c 'comment mtproxymax_\(shield\|mss\) ' "$RULES")"
check "rules with another comment stay" 3 "$(grep -c -- '--comment' "$RULES")"
_ipt_delete_by_comment 'two words; .*'
check "a comment in quotes is matched" 0 "$(grep -c 'two words' "$RULES")"
_ipt_delete_by_comment 'nothing_like_this'; check "no match is not an error" 0 "$?"
check "a family without matches is left alone" 0 "$(logged called)"
iptables-restore() { return 1; }; sleep() { :; }
_ipt_delete_by_comment 'mtproxymax_shield2'; check "a rule that stays is an error" 1 "$?"

echo ""
echo "${TESTS_RUN} tests, ${TESTS_FAILED} failures"
[ "$TESTS_FAILED" -eq 0 ]
