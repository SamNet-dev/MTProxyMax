#!/bin/bash
# Snapshots keep the reset days and pools, a save with auto-rotate on a new server, new cloud
# backup settings after a failure, and what the cover site commands say.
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

echo "Snapshots, auto-rotate from a save, cloud backup settings, cover site"

base() {
    printf '%s\n' "PROXY_PORT='443'" "PROXY_DOMAIN='cloudflare.com'" "$@" > "$SETTINGS_FILE"
    echo "u1|$KEY|1700000000|true|0|0|1000000000|0||" > "$SECRETS_FILE"
    load_settings; load_secrets
}
Q="$INSTALL_DIR/secrets_quota_reset.conf" P="$INSTALL_DIR/pools.conf"

# ── Snapshots (ZA1) ──────────────────────────────────────────
base; echo "u1|15" > "$Q"; echo "fam|3221225472|u1|" > "$P"
quiet run_snapshot create s1
echo "u2|$KEY|1700000000|true|0|0|0|0||" >> "$SECRETS_FILE"; load_secrets
quiet secret_remove u1 true
check "removing a user drops the reset day" 0 "$(count '^u1|' "$Q")"
quiet run_snapshot restore s1
check "a snapshot brings the user back with reset day and pool" "1 1 1" \
    "$(count '^u1|' "$SECRETS_FILE") $(count '^u1|15$' "$Q") $(count '^fam|3221225472|u1|' "$P")"
# A snapshot from before this does not list the two files
D="$TEST_ROOT/old"; mkdir "$D"; cp "$SETTINGS_FILE" "$SECRETS_FILE" "$D/"
printf '%s\n' settings.conf secrets.conf > "$D/MANAGED_FILES"
tar -czf "$INSTALL_DIR/snapshots/old.tar.gz" -C "$D" .
quiet run_snapshot restore old
check "an older snapshot leaves them alone" "1 1" "$(count '^u1|15$' "$Q") $(count '^fam|' "$P")"

# ── Auto-rotate from a save (ZA3) ────────────────────────────
base "SECRET_AUTO_ROTATE_DAYS='90'"
quiet run_snapshot create rot; quiet profile_save rot
for how in "run_snapshot restore rot" "profile_load rot"; do
    base; rm -f "$_AUTO_ROTATE_LOG" "$_PERIODIC_SINCE_FILE"
    quiet $how
    load_settings; load_secrets; quiet secret_check_auto_rotate
    check "$how: old keys are not rotated at once" "90 yes 1" \
        "$SECRET_AUTO_ROTATE_DAYS $(there "$_PERIODIC_SINCE_FILE") $(count "^u1|$KEY|" "$SECRETS_FILE")"
    base; rm -f "$_PERIODIC_SINCE_FILE"; : > "$_AUTO_ROTATE_LOG"
    quiet $how
    check "$how: a server that already rotates goes on" no "$(there "$_PERIODIC_SINCE_FILE")"
done
base; rm -f "$_AUTO_ROTATE_LOG" "$_PERIODIC_SINCE_FILE"
quiet run_snapshot restore s1
check "a save without auto-rotate notes nothing" no "$(there "$_PERIODIC_SINCE_FILE")"
out=$(_replace_file_checked() { return 1; }; run_snapshot restore rot >/dev/null 2>&1; echo "$? $(count "SECRET_AUTO_ROTATE_DAYS='90'" "$SETTINGS_FILE")")
check "on a full disk nothing is changed" "1 0" "$out"

# ── Cloud backup (ZA2) ───────────────────────────────────────
rclone() { :; }
quiet backup_cloud_toggle rclone bad:x
echo "${now}|failed|token" > "$_CLOUD_RESULT_FILE"
quiet backup_cloud_toggle rclone good:x; _cloud_backup_state
check "a new target starts without the old failure" new "$_CLOUD_STATE"
echo "${now}|failed|token" > "$_CLOUD_RESULT_FILE"
quiet backup_cloud_toggle off; quiet backup_cloud_toggle rclone good:x; _cloud_backup_state
check "also after off and on" new "$_CLOUD_STATE"
sent=$(backup_cloud_push() { echo pushed; }; _cloud_tell() { echo "$1"; }; _backup_cloud_daily | xargs)
check "the next sweep tries it, without an alert before" "pushed ok" "$sent"
echo "${now}|ok|f" > "$_CLOUD_RESULT_FILE"
quiet backup_cloud_toggle rclone good:x; _cloud_backup_state
check "a success stays" ok "$_CLOUD_STATE"

# ── Cover site (ZB2, ZB3) ────────────────────────────────────
base "PROXY_DOMAIN='cloudflare.com,www.wikipedia.org'" "COVER_SHIELD_ENABLED='true'"
_cover_site_problem() { return 1; }
apply_engine_settings() { MESSAGE="$1"; }
engine_settings_begin() { :; }
_parse_mask_backend "" 443 && _set_mask_backend >/dev/null 2>&1
_probe_site
check "Enter for the host keeps every cover domain" "|true" "$COVER_FALLBACK_TARGET|$_PROBE_BY_NAME"
_parse_mask_backend example.com 8443 && _set_mask_backend >/dev/null 2>&1
check "a site of its own is still taken" "https://example.com:8443 Mask backend set to example.com:8443" "$COVER_FALLBACK_TARGET $MESSAGE"
_engine_restart_pending() { return 0; }
check "the probe line says that a restart is due" 1 "$(_show_probe_answer | grep -c 'mtproxymax restart')"
_engine_restart_pending() { return 1; }
check "and only then" 0 "$(_show_probe_answer | grep -c 'mtproxymax restart')"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
