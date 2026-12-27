#!/bin/bash
# Tests for the inline-keyboard callback dispatcher.
#
# The security property under test is that a button must never grant more than
# typing the equivalent command would. _process_cmd is the reference: public
# commands run before any role check, an unauthenticated chatter is ignored
# SILENTLY, a recognised-but-underprivileged role is refused loudly, and an
# unrecognised role string (admins.conf is hand-editable) fails closed.
#
# The dispatcher must reproduce all four behaviours, because callback_data is
# entirely attacker-controlled — a user can send any payload they like.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_TMPDIR=$(mktemp -d)
INSTALL_DIR="$TEST_TMPDIR/install"
mkdir -p "$INSTALL_DIR/relay_stats"
OFFSET_FILE="$INSTALL_DIR/relay_stats/tg_offset"
ADMINS_FILE="$INSTALL_DIR/admins.conf"
AUDIT_LOG="$INSTALL_DIR/audit.log"
SECRETS_FILE="$INSTALL_DIR/secrets.conf"

printf 'alice|%s|1700000000|true|0|0|0|0||\n' "$(printf 'a%.0s' $(seq 1 32))" > "$SECRETS_FILE"
printf 'bob|%s|1700000000|false|0|0|0|0||\n' "$(printf 'b%.0s' $(seq 1 32))" >> "$SECRETS_FILE"

MTPROXYMAX_SOURCE_ONLY=true source "$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh"
set +e
trap 'rm -rf "$TEST_TMPDIR"' EXIT

TESTS_RUN=0
TESTS_FAILED=0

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
    if printf '%s' "$haystack" | grep -qF -- "$needle"; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (missing %q in %q)\n' "$name" "$needle" "$haystack"
    fi
}
assert_not_contains() {
    local name="$1" needle="$2" haystack="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if printf '%s' "$haystack" | grep -qF -- "$needle"; then
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (unexpected %q in %q)\n' "$name" "$needle" "$haystack"
    else
        printf '  PASS  %s\n' "$name"
    fi
}

# ── Extract the shipped dispatcher ───────────────────────────────────────────
telegram_generate_service_script
DAEMON="$INSTALL_DIR/mtproxymax-telegram.sh"
FNS="$TEST_TMPDIR/daemon-fns.sh"
: > "$FNS"
# NOTE: _check_tg_role is deliberately NOT extracted. Role resolution is
# exercised elsewhere; here it is stubbed, and extracting the real one would
# silently clobber that stub and make every role resolve to "none".
for _fn in _tg_security_log _cb_label_ok _cb_enc _cb_dec; do
    awk "/^${_fn}\\(\\)/,/^}\$/" "$DAEMON" >> "$FNS"
done
awk '/^_esc\(\)/' "$DAEMON" >> "$FNS"
# The menu block is delimited by markers so the test exercises exactly what
# ships rather than a copy that can silently drift.
awk '/^# >>> TG_MENU_BEGIN$/,/^# <<< TG_MENU_END$/' "$DAEMON" >> "$FNS"
awk '/^# >>> TG_PENDING_BEGIN$/,/^# <<< TG_PENDING_END$/' "$DAEMON" >> "$FNS"
assert_eq "dispatcher extraction is valid bash" 0 \
    "$(bash -n "$FNS" 2>/dev/null; echo $?)"
assert_eq "menu block was found in the daemon" 1 \
    "$(grep -c '^# >>> TG_MENU_BEGIN$' "$FNS")"

# ── Stubs ────────────────────────────────────────────────────────────────────
ANSWERS="$TEST_TMPDIR/answers.log"
EDITS="$TEST_TMPDIR/edits.log"
SENDS="$TEST_TMPDIR/sends.log"
CALLS="$TEST_TMPDIR/calls.log"
ROLE_TO_RETURN="superadmin"

_check_tg_role() { echo "$ROLE_TO_RETURN"; }
tg_answer_cb() { printf '%s|%s|%s\n' "$1" "$2" "$3" >> "$ANSWERS"; }
# $4 is the keyboard markup — the assertions about which buttons a view offers
# read it, so it must be captured alongside the body.
tg_edit() { printf 'edit|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" >> "$EDITS"; }
tg_edit_markup() { printf 'markup|%s|%s|%s\n' "$1" "$2" "$3" >> "$EDITS"; }
tg_send_to() { printf '%s|%s\n' "$1" "$2" >> "$SENDS"; }
tg_send_to_kb() { printf '%s|%s|%s\n' "$1" "$2" "$3" >> "$SENDS"; }
tg_send() { printf 'admin|%s\n' "$*" >> "$SENDS"; }
_tg_post_method() { printf '%s\n' "$*" >> "$SENDS"; printf '{"ok": true}\n'; }
load_tg_settings() { :; }
is_running() { return 1; }
log_warn() { :; }
get_cached_ip() { echo "203.0.113.9"; }
domain_to_hex() { echo "636c6f7564666c6172652e636f6d"; }
_proxy_link() { printf 'https://t.me/proxy?server=%s&port=%s&secret=%s' "$1" "$2" "$3"; }
send_proxy_qr_to() { printf '%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" "$5" >> "$SENDS"; }
_send_link_qr_photo() { printf 'QR|%s|%s\n' "$1" "$2" >> "$SENDS"; }
_tg_metrics_raw() { printf ''; }

cat > "$INSTALL_DIR/mtproxymax" <<'EOS'
#!/bin/sh
printf '%s\n' "$*" >> "$MTPX_CALLS"
case "$*" in
    'web users') printf 'web-test|enabled\n' ;;
    'web info web-test') printf 'web-test||0|true|0|3|5368709120|2032-05-01T23:59:59Z||\n' ;;
    'web link web-test') printf 'tg://webproxy?server=example.com\n' ;;
    'web disable web-test') [ "${MTPX_WEB_FAIL:-false}" = false ] || exit 1 ;;
esac
exit 0
EOS
chmod +x "$INSTALL_DIR/mtproxymax"
export MTPX_CALLS="$CALLS"

source "$FNS"

run_cb() {   # run_cb <role> <chat> <payload>
    : > "$ANSWERS"; : > "$EDITS"; : > "$SENDS"; : > "$CALLS"
    ROLE_TO_RETURN="$1"
    _process_callback "$2" 77 "cb-1" "$3" 2>/dev/null
}
audit_now() { cat "$AUDIT_LOG" 2>/dev/null || printf ''; }
reset_audit() { : > "$AUDIT_LOG"; }

echo "Telegram callback dispatcher tests"

# Exercise the button through the real capability gate, not just its helper.
PROXY_PORT=443
PROXY_DOMAIN="cloudflare.com"
MASKING_ENABLED=true
for _role in superadmin; do
    run_cb "$_role" 111 "u:k:alice"
    assert_contains "$_role Links button sends a QR" "111|203.0.113.9|443|" "$(cat "$SENDS")"
    assert_contains "$_role Links button includes the connection URL" "https://t.me/proxy?server=203.0.113.9&port=443&secret=ee" "$(cat "$SENDS")"
    assert_contains "$_role Links button confirms delivery" "Link sent" "$(cat "$ANSWERS")"
done
run_cb reseller 333 "u:k:alice"
assert_eq "reseller cannot retrieve another user's link" "" "$(cat "$SENDS")"
assert_contains "reseller link request is denied" "Permission denied" "$(cat "$ANSWERS")"
run_cb admin 444 "u:k:alice"
assert_eq "unknown admin role cannot retrieve a link" "" "$(cat "$SENDS")"
assert_contains "unknown admin role is denied" "Permission denied" "$(cat "$ANSWERS")"
run_cb none 999 "u:k:alice"
assert_eq "unauthenticated user cannot retrieve a link" "" "$(cat "$SENDS")"

run_cb superadmin 111 'w:l:0'
assert_contains 'WEB list shows the configured user' 'web-test · enabled' "$(cat "$EDITS")"
assert_contains 'WEB user opens its detail card' 'w:s:web-test:0' "$(cat "$EDITS")"
assert_contains 'WEB list offers user creation' 'w:a' "$(cat "$EDITS")"
run_cb superadmin 111 'u:l:0'
assert_contains 'shared Users menu offers WEB' 'w:l:0' "$(cat "$EDITS")"
run_cb superadmin 111 'w:k:web-test'
assert_contains 'WEB link goes to the requesting chat' 'chat_id=111' "$(cat "$SENDS")"
assert_contains 'WEB link is sent as a copyable URI' 'tg://webproxy?server=example.com' "$(cat "$SENDS")"
assert_contains 'WEB QR encodes the same URI and is sent only to the requesting chat' 'QR|111|tg://webproxy?server=example.com' "$(cat "$SENDS")"
run_cb superadmin 111 'w:ask-rotate:web-test:0'
assert_contains 'WEB rotation has a confirmation step' 'w:rotate:web-test:0' "$(cat "$EDITS")"
assert_eq 'opening rotation confirmation does not change the key' '' "$(cat "$CALLS")"
run_cb superadmin 111 'w:rotate:web-test:0'
assert_contains 'confirmed rotation calls the WEB manager' 'web rotate web-test' "$(cat "$CALLS")"
assert_contains 'rotation delivers a new link' 'web link web-test' "$(cat "$CALLS")"
run_cb superadmin 111 'w:ask-remove:web-test:0'
assert_contains 'WEB removal has a confirmation step' 'w:remove:web-test:0' "$(cat "$EDITS")"
run_cb superadmin 111 'w:remove:web-test:0'
assert_contains 'confirmed removal calls the WEB manager' 'web remove web-test' "$(cat "$CALLS")"
run_cb reseller 333 'w:remove:web-test:0'
assert_eq 'a reseller cannot delete WEB profiles' '' "$(cat "$CALLS")"
run_cb reseller 333 'w:k:web-test'
assert_eq 'resellers cannot read WEB links' '' "$(cat "$SENDS")"
run_cb superadmin 111 'w:a'
assert_contains 'adding a WEB user prompts for its username' 'Enter a username' "$(cat "$SENDS")"
_tg_pending_try 111 'web-test example.com'
assert_contains 'the prompt passes the username and domain to the manager' 'web add web-test example.com' "$(cat "$CALLS")"
assert_contains 'the bot issues the link after creating the user' 'tg://webproxy?server=example.com' "$(cat "$SENDS")"
run_cb superadmin 111 'w:s:web-test:0'
assert_contains 'WEB card offers traffic history' 'w:t:web-test:0' "$(cat "$EDITS")"
assert_contains 'WEB card shows configured IP limit' 'Max IPs: 3' "$(cat "$EDITS")"
assert_contains 'WEB card offers disable confirmation' 'w:ask-disable:web-test:0' "$(cat "$EDITS")"
run_cb superadmin 111 'w:m:web-test:0'
assert_contains 'WEB manage card offers expiry' 'w:x:web-test:0' "$(cat "$EDITS")"
run_cb superadmin 111 'w:q:web-test:0'
assert_contains 'WEB quota picker offers native-style presets' 'w:setq:web-test:5G' "$(cat "$EDITS")"
run_cb superadmin 111 'w:setq:web-test:5G'
assert_contains 'WEB quota is routed through the WEB manager' 'web setlimit web-test quota 5G' "$(cat "$CALLS")"
run_cb reseller 333 'w:seti:web-test:3'
assert_eq 'resellers cannot change WEB limits' '' "$(cat "$CALLS")"
_tg_pending_set 111 web-ips web-test
ROLE_TO_RETURN=reseller
_tg_pending_try 111 3
assert_eq 'a pending WEB limit rechecks privileges before applying' '' "$(cat "$CALLS")"
run_cb superadmin 111 'w:ask-disable:web-test:0'
assert_contains 'confirmation targets the selected WEB user' 'w:disable:web-test:0' "$(cat "$EDITS")"
assert_eq 'opening confirmation never mutates access' '' "$(cat "$CALLS")"
run_cb superadmin 111 'w:disable:web-test:0'
assert_contains 'a private superadmin can revoke WEB access' 'web disable web-test' "$(cat "$CALLS")"
assert_contains 'the bot reports a requested reload' 'Telemt reload requested' "$(cat "$ANSWERS")"
run_cb superadmin 111 'w:enable:web-test:0'
assert_contains 'a private superadmin can restore WEB access' 'web enable web-test' "$(cat "$CALLS")"

export MTPX_WEB_FAIL=true
run_cb superadmin 111 'w:disable:web-test:0'
assert_contains 'WEB command failure is shown' 'WEB access change failed' "$(cat "$ANSWERS")"
unset MTPX_WEB_FAIL
run_cb superadmin -111 'w:disable:web-test:0'
assert_contains 'WEB access requires a private chat' 'private chat' "$(cat "$ANSWERS")"
assert_eq 'a group can never change WEB access' '' "$(cat "$CALLS")"
run_cb reseller 333 'w:disable:web-test:0'
assert_contains 'resellers cannot manage WEB access' 'Permission denied' "$(cat "$ANSWERS")"
assert_eq 'a reseller can never change WEB access' '' "$(cat "$CALLS")"
run_cb none 999 'w:l:0'
assert_eq 'unauthenticated chats cannot enumerate WEB users' '' "$(cat "$CALLS")"

# ── Every path answers the callback exactly once ─────────────────────────────
# Without this the client spins forever, so it must hold on denial, error and
# stale-menu paths too — not just the happy path.
for _case in "superadmin:111:m" "reseller:333:m" "none:999:m" \
             "operator:444:m" "superadmin:111:a:disable:alice" \
             "reseller:333:a:disable:alice" "superadmin:111:u:s:ghost:0" \
             "superadmin:111:not-a-real-payload" "superadmin:111:zz"; do
    _r="${_case%%:*}"; _p="${_case#*:}"; _c="${_p%%:*}"; _data="${_p#*:}"
    run_cb "$_r" "$_c" "$_data"
    assert_eq "answers exactly once (role=$_r data=$_data)" 1 "$(wc -l < "$ANSWERS" | tr -d ' ')"
done

# ── A reseller cannot drive the control plane from a button ──────────────────
reset_audit
run_cb reseller 333 "a:disable:alice"
assert_eq "reseller button cannot disable a secret" "" "$(cat "$CALLS")"
assert_contains "reseller button denial is toasted" "Permission denied" "$(cat "$ANSWERS")"
assert_contains "reseller button denial is logged" "SECURITY" "$(audit_now)"
assert_contains "log records the offending chat" "333" "$(audit_now)"
assert_contains "log records the payload" "a:disable:alice" "$(audit_now)"
assert_eq "reseller button denial does not edit the message" "" "$(cat "$EDITS")"

reset_audit
run_cb reseller 333 "u:s:alice:0"
assert_contains "reseller cannot open a user detail card" "Permission denied" "$(cat "$ANSWERS")"
assert_contains "user-list denial is logged" "SECURITY" "$(audit_now)"
assert_eq "user-list denial does not edit" "" "$(cat "$EDITS")"

reset_audit
run_cb reseller 333 "c:remove:alice"
assert_contains "reseller cannot confirm a removal" "Permission denied" "$(cat "$ANSWERS")"
assert_eq "reseller confirmed removal never runs" "" "$(cat "$CALLS")"

# ── The rendered hub must not advertise what the role cannot do ──────────────
reset_audit
run_cb reseller 333 "m"
_hub_reseller="$(cat "$EDITS")"
assert_not_contains "reseller hub hides the user list" "u:l" "$_hub_reseller"
assert_not_contains "reseller hub hides disable"     "a:disable" "$_hub_reseller"
assert_not_contains "reseller hub hides removal"     "a:remove" "$_hub_reseller"
assert_not_contains "reseller hub hides lockdown"    "lockdown" "$_hub_reseller"

run_cb superadmin 111 "m"
_hub_super="$(cat "$EDITS")"
assert_contains "superadmin hub offers the user list" "u:l" "$_hub_super"

# ── An unauthenticated chatter is answered but ignored silently ──────────────
# This mirrors _process_cmd, where role "none" returns before any reply and
# before any audit entry.
reset_audit
run_cb none 999 "a:disable:alice"
assert_eq "unauthenticated callback runs nothing" "" "$(cat "$CALLS")"
assert_eq "unauthenticated callback is not logged" "" "$(audit_now)"
assert_eq "unauthenticated callback does not edit" "" "$(cat "$EDITS")"
assert_eq "unauthenticated callback is still answered" 1 "$(wc -l < "$ANSWERS" | tr -d ' ')"

# ── Unrecognised roles fail closed ───────────────────────────────────────────
for _role in operator administrator root SUPERADMIN superadmin2; do
    reset_audit
    run_cb "$_role" 444 "a:disable:alice"
    assert_eq "role '$_role' cannot disable a secret" "" "$(cat "$CALLS")"
    assert_contains "role '$_role' is refused" "Permission denied" "$(cat "$ANSWERS")"
    assert_contains "role '$_role' refusal is logged" "SECURITY" "$(audit_now)"
done

# ── Destructive actions require an explicit confirmation ─────────────────────
# A destructive button must never be one tap away: the a: namespace only
# renders a confirmation, and only c: executes.
reset_audit
run_cb superadmin 111 "a:disable:alice"
assert_eq "action request does not mutate anything" "" "$(cat "$CALLS")"
assert_contains "action request renders a confirmation" "c:disable:alice" "$(cat "$EDITS")"
assert_contains "confirmation names the target" "alice" "$(cat "$EDITS")"

run_cb superadmin 111 "c:disable:alice"
assert_contains "confirmed action reaches the manager" "secret disable alice" "$(cat "$CALLS")"
assert_eq "confirmed action runs exactly once" 1 "$(grep -c 'secret disable' "$CALLS")"

run_cb superadmin 111 "c:enable:alice"
assert_contains "confirmed enable reaches the manager" "secret enable alice" "$(cat "$CALLS")"

run_cb superadmin 111 "c:rotate:alice"
assert_contains "confirmed rotate reaches the manager" "secret rotate alice" "$(cat "$CALLS")"

run_cb superadmin 111 "c:remove:alice"
assert_contains "confirmed remove reaches the manager" "secret remove alice" "$(cat "$CALLS")"

# ── A stale label must not reach the manager ─────────────────────────────────
# secrets.conf is editable and a menu can outlive the secret it names.
reset_audit
run_cb superadmin 111 "c:disable:ghost"
assert_eq "confirmed action on an unknown label runs nothing" "" "$(cat "$CALLS")"
assert_contains "unknown label is reported" "not found" "$(cat "$ANSWERS")"

reset_audit
run_cb superadmin 111 "u:s:ghost:0"
assert_eq "detail card for an unknown label runs nothing" "" "$(cat "$CALLS")"
assert_contains "unknown label detail card is answered with a toast" "not found" "$(cat "$ANSWERS")"

# ── An injected payload is inert ─────────────────────────────────────────────
reset_audit
run_cb superadmin 111 'a:disable:$(id)'
assert_eq "injected payload runs nothing" "" "$(cat "$CALLS")"
assert_eq "injected payload is answered" 1 "$(wc -l < "$ANSWERS" | tr -d ' ')"

# ── Capability parity with _process_cmd ──────────────────────────────────────
# The table both the renderer and the enforcer read must not drift from the
# gates _process_cmd applies, or a button becomes a privilege-escalation path.
cap_leaks() {
    local line key cap _ns _rest
    while IFS= read -r line; do
        [ -z "$line" ] && continue
        key="${line%%=*}"; cap="${line#*=}"
        case "$key" in
            # Destructive verbs must be superadmin because _process_cmd
            # re-checks superadmin inside /mp_remove.
            a:remove|c:remove|w)
                [ "$cap" = "superadmin" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            a:enable|a:disable|a:rotate|c:enable|c:disable|c:rotate|u:l|u:s|t|t:w|t:u|y|y:e|s)
                [ "$cap" = "admin" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            # Per-secret management. Every one of these mirrors an admin-tier
            # CLI verb (secret setlimit / extend / quota-reset / template apply),
            # and none of them is reachable by a reseller, whose only surface
            # stays the voucher commands.
            u:k|u:m|u:t|e|e:q|e:c|e:i|e:x|e:r|e:n|e:a|e:t|e:z|\
            c:setq|c:setc|c:seti|c:setx|c:setr|c:tpl)
                [ "$cap" = "admin" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            # The server console and the template section: read-mostly views
            # mirroring admin-tier CLI verbs.
            y:d|y:p|y:f|y:v|y:u|g|g:a|g:b|k|k:e|k:p|k:a|k:s|k:d|k:n|c:tplset|c:tplnew|a:tpldel|c:tpldel)
                [ "$cap" = "admin" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            # The four verbs _process_cmd re-checks superadmin for inline:
            # /mp_remove, /mp_restart, /mp_update, /mp_lockdown. And /mp_reach, which
            # sends the server address to an outside service.
            a:rotall|c:rotall|a:restart|c:restart|a:update|c:update|a:lockdown|c:lockdown|a:reach|c:reach)
                [ "$cap" = "superadmin" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            n|m|m:h|l|p|p:x)
                [ "$cap" = "public" ] || { printf '%s=%s\n' "$key" "$cap"; } ;;
            *)
                printf 'unclassified:%s\n' "$key" ;;
        esac
    done <<< "$TG_CB_CAPS"
}
assert_eq "capability table matches _process_cmd's gates" "" "$(cap_leaks)"

# Every namespace the renderers can emit must have a capability, or the
# dispatcher would fail open on an unclassified action.
assert_contains "capability table covers a:disable" "a:disable=admin" "$TG_CB_CAPS"
assert_contains "capability table covers c:remove"  "c:remove=superadmin" "$TG_CB_CAPS"

# Exercise the payload actually emitted by each global confirmation rather
# than constructing a valid c: payload by hand. Empty fields fail _cb_dec.
for _spec in restart:_ update:_ rotall:_ lockdown:on lockdown:off; do
    _verb="${_spec%%:*}"; _target="${_spec#*:}"
    run_cb superadmin 111 "a:${_spec}"
    assert_eq "global prompt ${_spec} does not execute" "" "$(cat "$CALLS")"
    _confirm=$(sed -n 's/.*"callback_data":"\(c:[^"]*\)".*/\1/p' "$EDITS")
    assert_eq "global prompt preserves target ${_spec}" "c:${_spec}" "$_confirm"
    _cb_dec "$_confirm"
    assert_eq "global confirmation ${_spec} decodes" 0 "$?"
    assert_contains "global cancel returns to tools ${_spec}" '"callback_data":"g"' "$(cat "$EDITS")"

    case "$_verb" in
        restart) _expected="restart" ;;
        update) _expected="update --yes" ;;
        rotall) _expected="secret rotate --all" ;;
        lockdown) _expected="lockdown ${_target}" ;;
    esac
    run_cb superadmin 111 "$_confirm"
    assert_eq "rendered global confirmation executes ${_spec}" "$_expected" "$(cat "$CALLS")"
    assert_eq "rendered global confirmation answered once ${_spec}" 1 "$(wc -l < "$ANSWERS" | tr -d ' ')"

    run_cb reseller 333 "$_confirm"
    assert_eq "rendered global confirmation denies reseller ${_spec}" "" "$(cat "$CALLS")"
    assert_contains "global denial is visible ${_spec}" "Permission denied" "$(cat "$ANSWERS")"

    run_cb superadmin 111 "g"
    assert_eq "global cancel does not execute ${_spec}" "" "$(cat "$CALLS")"
    assert_eq "global cancel renders tools ${_spec}" 1 "$(grep -c '^edit|' "$EDITS")"
done

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
