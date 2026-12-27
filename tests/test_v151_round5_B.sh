#!/bin/bash
# Links while the cover shield masks, a closed port without a WEB endpoint, mistyped
# options, ports and limits, and a few calls that no other test would miss.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups" "$CONFIG_DIR" "$T/bin"
SCRIPT="${SCRIPT_UNDER_TEST:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/mtproxymax.sh}"
MTPROXYMAX_SOURCE_ONLY=true source "$SCRIPT"
trap 'rm -rf "${T:?}"' EXIT # the script has set one of its own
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
hasnt() { case "$3" in *"$2"*) check "$1" "without $2" "$3" ;; *) check "$1" no no ;; esac; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
cli() { OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null); RC=$?; }

check_root() { :; }
docker() { [ "$1" = info ] && [ "$2" = --format ] && echo 2; }
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
apply_firewall_rules() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
clear_screen() { :; }
clear() { :; }
press_any_key() { :; }
confirm_settings_restart() { :; }
eval "$(declare -f read_choice | sed '/read -rn 256/d')"
K=0123456789abcdef0123456789abcdef
printf 'ann|%s|1700000000|true|0|0|0|0||\noff|%s|1700000000|false|0|0|0|0||\n' "$K" "${K//0/f}" > "$SECRETS_FILE"
load_secrets
key() { _get_row "$SECRETS_FILE" ann | cut -d'|' -f2; }

echo "Round 5: links, messages, checks"

# ── Masking off, cover shield on: a state of v1.5 (Vremote2, Vjourney3) ──
state() { MASKING_ENABLED="$1" COVER_SHIELD_ENABLED="$2"; quiet save_settings; }
for s in "true false ee" "false false dd" "false true ee" "true true ee"; do
    # shellcheck disable=SC2086
    set -- $s; state "$1" "$2"
    cli secret link ann
    has "masking $1, shield $2: the link starts with $3" "secret=$3$K" "$OUT"
    quiet portal_export_data force
    if [ "$3" = ee ]; then kind="MTProto FakeTLS (EE)"; else kind="MTProto Plain (DD)"; fi
    has "and the portal says the same" "$kind" "$(cat "$PORTAL_WWW"/u/* 2>/dev/null)"
done
if python3 -I -c 'import tomllib' 2>/dev/null; then
    quiet _webui_write_server
    webui_link() {
        MTPROXYMAX_INSTALL_DIR="$INSTALL_DIR" python3 - "$INSTALL_DIR/webui_server.py" "$1" "$2" "$INSTALL_DIR" "$SECRETS_FILE" <<'PY'
import importlib.util, pathlib, sys
spec = importlib.util.spec_from_file_location("webui", sys.argv[1])
webui = importlib.util.module_from_spec(spec)
spec.loader.exec_module(webui)
base = pathlib.Path(sys.argv[4])
env = {"install_dir": base, "secrets_file": pathlib.Path(sys.argv[5]), "config_dir": base / "none"}
settings = {"MASKING_ENABLED": sys.argv[2], "COVER_SHIELD_ENABLED": sys.argv[3], "CUSTOM_IP": "203.0.113.1"}
print(webui.build_native_users(env, settings)[0]["link"].split("secret=")[1][:2])
PY
    }
    check "the Web UI follows the shield too" "ee dd ee" "$(webui_link false true) $(webui_link false false) $(webui_link true false)"
fi

# ── Masking goes on: the dd links end (Vcli2) ────────────────
state false false
cli honeypot on
has "honeypot on warns when masking was off" "start with 'dd' stop working" "$OUT"
cli honeypot on
hasnt "but not when it was on" "stop working" "$OUT"
state false true
cli honeypot on
hasnt "nor under the cover shield" "stop working" "$OUT"
menu() { OUT=$(printf "$1" | show_settings_menu 2>&1); load_settings; }
state false false; menu '5\n'
has "Settings > 5 warns as well" "start with 'dd' stop working" "$OUT"
check "and turns it on" true "$MASKING_ENABLED"
menu '5\n'
hasnt "turning it off gives no such warning" "stop working" "$OUT"
state false true; menu '5\n'
has "under the shield it cannot be switched" "The cover shield needs traffic masking" "$OUT"
check "and stays as it was" false "$MASKING_ENABLED"
state true false

# ── Limits in Settings > 4 (Vcli3) ───────────────────────────
limits() { echo "${PROXY_CPUS:-none} ${PROXY_MEMORY:-none}"; }
menu '4\n99\n1g\n'
has "more CPUs than there are: refused" "only 2 CPU(s)" "$OUT"
check "and not saved" "none none" "$(limits)"
menu '4\n1\n1m\n'; check "too little memory neither" "none none" "$(limits)"
menu '4\n1.5\n512\n'; check "good values are saved" "1.5 512m" "$(limits)"
menu '4\n\n1g\n'; check "Enter keeps the CPUs" "1.5 1g" "$(limits)"
menu '4\n\n\n'; check "Enter twice changes nothing" "1.5 1g" "$(limits)"
menu '4\n1\n'; check "the end of input cancels" "1.5 1g" "$(limits)"
menu '4\nreset\nnone\n'; check "reset and none clear them" "none none" "$(limits)"

# ── secret rotate (Vcli1) ────────────────────────────────────
for o in --dryrun --bogus --dry-run bob; do
    cli secret rotate ann "$o"
    check "secret rotate ann $o changes nothing" "1 $K" "$RC $(key)"
done
cli secret rotate ann --no-restart
check "without an unknown option it works" "0 no" "$RC $([ "$(key)" = "$K" ] && echo yes || echo no)"

# ── Ports of the portal and the Web UI (Vcli4) ───────────────
(
    PORT_POOL_PORTS=8444 PORT_HOP_RANGES=9000:9010; quiet save_settings
    _web_bind_check() { [ "$3" != 22 ] || { log_error "Port 22 is already in use by another program."; return 1; }; }
    for p in 22 8444 9005; do
        cli portal port "$p"
        printf '%s\n' "$RC $(load_settings; echo "$PORTAL_PORT")"
    done
    cli portal port 8085; printf '%s\n' "$RC $(load_settings; echo "$PORTAL_PORT")"
    printf '3\n22\n' | show_webui_menu >/dev/null 2>&1; (load_settings; echo "webui $WEBUI_PORT")
    printf '3\n8447\n' | show_webui_menu >/dev/null 2>&1; (load_settings; echo "webui $WEBUI_PORT")
) > "$T/ports"
check "a stopped portal takes no port that it cannot use" "1 8080 1 8080 1 8080" "$(echo $(head -n 3 "$T/ports"))"
check "but a free one" "0 8085" "$(sed -n 4p "$T/ports")"
check "the port of a stopped Web UI is checked too" "webui 8440 webui 8447" "$(echo $(tail -n 2 "$T/ports"))"
PORT_POOL_PORTS="" PORT_HOP_RANGES=""; quiet save_settings

# ── replication test (Vremote3) ──────────────────────────────
load_replication() { REPL_HOSTS=(192.0.2.1 192.0.2.2 192.0.2.3) REPL_PORTS=(22 22 22) REPL_LABELS=(good dead nosudo); }
ssh() {
    case "$*" in
        *192.0.2.1*) echo "Up 2 days"; echo ssh_ok ;;
        *192.0.2.3*) echo "sudo: a password is required"; return 1 ;;
        *) echo "Connection refused"; return 255 ;;
    esac
}
cli replication test good; check "a slave that works" 0 "$RC"
cli replication test dead; check "a slave that does not answer" 1 "$RC"
cli replication test nosudo; check "a slave without sudo" 1 "$RC"
cli replication test; check "one of three works" 1 "$RC"
has "all of them are tested" "nosudo" "$OUT"
cli replication test nosuch; check "a slave that does not exist" 1 "$RC"
has "is named" "No slave named 'nosuch'" "$OUT"
unset -f ssh

# ── Speed limit rules of v1.5 have no comment (Vcli5, Vcli6) ─
# shellcheck disable=SC2329
(
    is_proxy_running() { return 0; }
    id() { echo 0; }
    iptables() { :; }
    ip6tables-save() { :; }
    iptables-save() { cat "$T/rules"; }
    QOS_LIMIT_MBPS=40 QOS_UNIT=mbit; quiet save_settings
    : > "$T/rules"
    cli qos status; echo "none: $(echo "$OUT" | grep -oE 'ACTIVE|NOT LOADED') $(show_server_info 2>/dev/null | grep -c 'set, but not loaded')"
    echo '-A INPUT -p tcp -m tcp --dport 443 -m hashlimit --hashlimit-above 5000kb/s --hashlimit-mode srcip --hashlimit-name mtproxy_qos_in -j DROP' > "$T/rules"
    cli qos status; echo "v1.5: $(echo "$OUT" | grep -oE 'ACTIVE|NOT LOADED') $(show_server_info 2>/dev/null | grep -c 'set, but not loaded')"
    echo '-A INPUT -p tcp -m tcp --dport 443 -m hashlimit --hashlimit-above 5000kb/s --hashlimit-name mtproxy_qos_in -m comment --comment mtproxymax_qos -j DROP' > "$T/rules"
    cli qos status; echo "new: $(echo "$OUT" | grep -oE 'ACTIVE|NOT LOADED') $(show_server_info 2>/dev/null | grep -c 'set, but not loaded')"
) > "$T/qos"
check "info and qos status say when the limit is not loaded" "none: NOT LOADED 1" "$(sed -n 1p "$T/qos")"
check "the rules of v1.5 count as loaded" "v1.5: ACTIVE 0" "$(sed -n 2p "$T/qos")"
check "the new ones too" "new: ACTIVE 0" "$(sed -n 3p "$T/qos")"
QOS_LIMIT_MBPS=0; quiet save_settings

# ── The normal port is closed (Vremote1) ─────────────────────
PROXY_PORT=4430; quiet save_settings
web_config() {
    printf '%s\n' '[server]' 'port = 4430' '' '[[server.listeners]]' 'ip = "127.0.0.1"' 'port = 18080' 'transport = "web"' "$2" \
        '' '[web]' "enabled = $1" 'carrier = "https"' '' '[[web.vhosts]]' 'enabled = false' > "$CONFIG_DIR/config.toml"
}
docker() { case "$1" in info) return 0 ;; *) echo 0 ;; esac; }
health() { OUT=$(health_check 2>&1); RC=$?; }
proxy_state() { echo running; }
is_proxy_running() { return 0; }
is_port_available() { return 1; }
telegram_service_running() { return 0; }
curl() { return 0; }
web_config true; health
check "with WEB links health passes" 0 "$RC"
has "and says that they work" "WEB links do." "$OUT"
web_config false; health
check "with the endpoint off it fails" 1 "$RC"
has "and says that neither works" "WEB links do not work either" "$OUT"
hasnt "nothing else is claimed" "WEB links do." "$OUT"
has "with the way out" "web open-port" "$OUT"
web_config false $'\n[[server.listeners]]\nip = "0.0.0.0"'; health
check "with the port open nothing is wrong" "0 no" "$RC $([[ "$OUT" == *closed* ]] && echo yes || echo no)"
curl() { return 1; }

# "web remove" of the last user, with the config editor replaced
_telemt_web_config() { case "$1" in remove) printf '%s\n' '[web]' > "$6"; cat "$T/after" > "$6" ;; esac; }
_engine_rejects_config() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
: > "$CONFIG_DIR/.web-import.json"
web_config false; cp "$CONFIG_DIR/config.toml" "$T/after"
cli web remove webu
has "web remove tells that the normal port is closed as well" "Port 4430 is closed, so normal links do not work either" "$OUT"
hasnt "and not the opposite" "not affected" "$OUT"
web_config false $'\n[[server.listeners]]\nip = "0.0.0.0"'; cp "$CONFIG_DIR/config.toml" "$T/after"
cli web remove webu
has "with an open port normal links stay" "Normal links are not affected" "$OUT"
rm -f "$CONFIG_DIR/.web-import.json" "$CONFIG_DIR/config.toml"
PROXY_PORT=443; quiet save_settings

# ── Calls that no other test would miss (Vcli6) ──────────────
(
    for f in secret_check_quota_resets secret_check_auto_rotate secret_enforce_limits _publish_users_if_changed \
        _engine_quota_refresh _repair_instances daily_report_if_due backup_autoclean; do eval "$f() { :; }"; done
    _finish_voucher_use_if_cut() { : > "$T/finished"; }
    cli sweep
)
check "the sweep finishes a voucher that was cut off" yes "$([ -e "$T/finished" ] && echo yes)"
(
    echo 'MTP-AAAAAAAA-BBBBBBBB|500|30|15|5|standard|ACTIVE|2026-01-01 00:00:00 UTC|-|-' > "$VOUCHERS_FILE"
    _voucher_use() { trap -p HUP INT | grep -c "''" > "$T/traps"; exec 8>&-; }
    quiet voucher_redeem MTP-AAAAAAAA-BBBBBBBB ann
)
check "Ctrl-C and a lost connection do not cut the use of a voucher" 2 "$(cat "$T/traps" 2>/dev/null)"
OUT=$(WEBUI_TOKEN_FILE="$T/missing/token"; webui_rotate_token 2>&1); RC=$?
check "a token that cannot be written is an error" 1 "$RC"
has "with a message" "The token was not changed" "$OUT"

# ── The bot ──────────────────────────────────────────────────
quiet telegram_generate_service_script
cat > "$INSTALL_DIR/mtproxymax" <<'FAKE'
#!/bin/bash
cat "$T/answer" 2>/dev/null
FAKE
chmod +x "$INSTALL_DIR/mtproxymax"
sed '/^exec 7>/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh" > "$T/functions.sh"
printf 'ann|%s|1700000000|true|0|0|0|0||\nbob_1|%s|1700000000|true|0|0|0|0||\noff|%s|1700000000|false|0|0|0|0||\n' "$K" "${K//0/a}" "${K//0/f}" > "$SECRETS_FILE"
(
    trap - EXIT
    source "$T/functions.sh"
    curl() { return 1; }
    tg_send_to() { printf '%s\n' "$2" >> "$T/sent"; }
    tg_send_to_kb() { printf '%s\n' "$2" >> "$T/sent"; }
    send_proxy_qr_to() { echo "QR $4" >> "$T/sent"; }
    _cb_render_web_users() { :; }
    conf() {
        printf "%s='%s'\n" TELEGRAM_ENABLED true TELEGRAM_BOT_TOKEN 1:x TELEGRAM_CHAT_ID 111 PROXY_PORT 443 CUSTOM_IP 203.0.113.1 \
            PROXY_DOMAIN cloudflare.com MASKING_ENABLED "$1" COVER_SHIELD_ENABLED "$2" > "$SETTINGS_FILE"
        load_tg_settings
    }
    say() { : > "$T/sent"; _process_cmd 1 111 "$1" >/dev/null 2>&1; cat "$T/sent"; }

    conf true false
    out=$(say "/mp_link bob_1")
    has "bot: /mp_link <label> sends that link" "QR ee${K//0/a}" "$out"
    hasnt "bot: and no other" "$K" "$out"
    has "bot: /mp_link sends all" "ee${K//0/a}" "$(say /mp_link)"
    has "bot: an unknown label gets an answer" "not found" "$(say "/mp_link nobody")"
    has "bot: a disabled one too" "disabled" "$(say "/mp_link off")"
    has "bot: and something that is no label" "Usage" "$(say "/mp_link a|b")"
    for c in status secrets traffic limits upstreams help; do
        check "bot: /mp_$c with a word after it is answered" yes "$([ -n "$(say "/mp_$c ann")" ] && echo yes)"
    done
    conf false true
    has "bot: under the cover shield links are ee" "QR ee$K" "$(say "/mp_link ann")"
    has "bot: also for a new key" "secret=ee$K" "$(_tg_new_secret_link ann)"
    conf false false
    has "bot: without it they follow the setting" "QR dd$K" "$(say "/mp_link ann")"

    echo "WEB access saved for w. The proxy does not run; to start it: mtproxymax start" > "$T/answer"
    _cb_apply_web_limit quota w 5G
    check "bot: a limit for a stopped proxy" "Limit saved. The proxy does not run." "$_CB_TOAST"
    echo "WEB access saved for w. Telemt reload requested." > "$T/answer"
    _cb_apply_web_limit quota w 5G
    check "bot: and for a running one" "Limit saved. Telemt reload requested." "$_CB_TOAST"
    toast() { echo "$1" > "$T/answer"; _CB_ACT=remove _CB_TGT=w _CB_PAGE=0 _CB_ALERT=""; _cb_web_action >/dev/null 2>&1; }
    toast "No WEB user is left, so the WEB endpoint is off. Port 443 is closed, so normal links do not work either."
    has "bot: the last WEB user goes while the port is closed" "normal links do not work either" "$_CB_TOAST"
    check "bot: as an alert that Telegram accepts" "true yes" "$_CB_ALERT $([ "${#_CB_TOAST}" -le 200 ] && echo yes)"
    toast "No WEB user is left, so the WEB endpoint is off. Normal links are not affected."
    has "bot: while it is open" "Normal links are not affected" "$_CB_TOAST"
    exit "$TESTS_FAILED"
)
TESTS_FAILED=$?

echo ""
[ "$TESTS_FAILED" -eq 0 ] && echo "All checks passed" || echo "${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
