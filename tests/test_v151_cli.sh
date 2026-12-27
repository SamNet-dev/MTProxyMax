#!/bin/bash
# The command line contract: help never does anything, exit codes tell the truth, the
# help text and the completion know every command, and options reach the engine.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

README="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/README.md"
TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'chmod -R u+rwx "$TEST_ROOT"; rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/app" CONFIG_DIR="$TEST_ROOT/app/mtproxy" BIN_FILE="$TEST_ROOT/bin/mtproxymax"
mkdir -p "$CONFIG_DIR" "$INSTALL_DIR/relay_stats"

cp "${SCRIPT_UNDER_TEST:-$(dirname "${BASH_SOURCE[0]}")/../mtproxymax.sh}" "$INSTALL_DIR/mtproxymax"
MTPROXYMAX_SOURCE_ONLY=true source "$INSTALL_DIR/mtproxymax"
set +e
# A command that takes "--help" for a file name must not write into the repository
cd "$TEST_ROOT" || exit 1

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

# Everything that could change or reach something outside only writes a line here
LOG="$TEST_ROOT/commands.log"
: > "$LOG"
for tool in docker curl wget iptables ip6tables iptables-save ip6tables-save ipset tc sysctl systemctl \
    rc-service rc-update ssh scp rsync python3 crontab fail2ban-client apt-get apk dnf yum modprobe reboot; do
    eval "$tool() { echo \"$tool \$*\" >> \"\$LOG\"; return 1; }"
done
check_root() { echo check_root >> "$LOG"; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
rc() { ( cli_main "$@" ) </dev/null >/dev/null 2>&1; echo $?; }
plain() { sed 's/\x1b\[[0-9;]*m//g'; }
quiet save_settings
quiet secret_add alice 0123456789abcdef0123456789abcdef

echo "Command line"

# ── Help ─────────────────────────────────────────────────────
# Every label of the command table, taken from the function itself. post-update is a step
# that only the script runs.
LABELS=$(declare -f cli_main | grep -E '^        [a-z][a-z0-9 |-]*\)$' | tr -d ' )' | tr '|' '\n' |
    grep -v '^-\|^post-update$' | sort -u)
check "the command table was found" yes "$([ "$(echo "$LABELS" | wc -l)" -gt 100 ] && echo yes)"
# Also no file commands, so that a command that does run cannot do harm
help_rc() {
    (
        for tool in rm mv cp ln mkdir tee tar chmod kill; do
            eval "$tool() { echo \"$tool \$*\" >> \"\$LOG\"; return 1; }"
        done
        cli_main "$@"
    ) </dev/null >/dev/null 2>&1
    echo $?
}
snapshot() { ls -lR "$TEST_ROOT/app"; cat "$INSTALL_DIR"/*.conf "$CONFIG_DIR/config.toml"; }
BEFORE=$(snapshot)
: > "$LOG"
bad_rc="" acted=""
for label in $LABELS; do
    [ "$(help_rc "$label" --help)" = 0 ] || bad_rc+=" $label"
    [ "$(help_rc "$label" zzz -h)" = 0 ] || bad_rc+=" $label+arg"
    [ ! -s "$LOG" ] || { acted+=" $label"; : > "$LOG"; }
done
check "--help works for every command" "" "$bad_rc"
check "--help calls no tool and needs no root" "" "$acted"
check "--help changes no file" "$BEFORE" "$(snapshot)"
check "help for one command shows only that command" 0 "$(cli_main ban --help | plain | grep -c 'mtproxymax.*speedtest\|uninstall')"
check "help of an unknown command is an error" 1 "$(rc zzz-bad --help)"
check "the word help in a message is a message" "" \
    "$(_wants_help broadcast help && echo help; _wants_help notify help && echo help; _wants_help secret add help && echo help)"

# ── Help text and completion know every command ──────────────
eval "$(emit_completion)"
COMP_WORDS=(mtproxymax "") COMP_CWORD=1; _mtproxymax_completion
missing=""
for label in $LABELS; do
    case "$label" in
        # Other names of a command
        kernel-shield|ecomode|chaos|migrate-server|tune-net|anti-dpi|dpi-shield|fallback|dev-snapshot|note-tag|\
        upload-check|burner|shared-pool|promo|geo-fence|decoy-web|dc-ping|reputation|webhooks|auto-failover|\
        admins|threat-shield) continue ;;
    esac
    [[ " ${COMPREPLY[*]} " == *" $label "* ]] || missing+=" $label"
done
check "completion knows every command" "" "$missing"
unknown=""
for word in "${COMPREPLY[@]}"; do
    [[ $'\n'"$LABELS"$'\n' == *$'\n'"$word"$'\n'* ]] || unknown+=" $word"
done
check "completion offers no command that does not exist" "" "$unknown"
no_help=""
for label in $LABELS; do
    quiet show_command_help "$label" || no_help+=" $label"
done
check "the help text has every command" "" "$no_help"
unknown=""
for word in $(grep -oE '(^|`|sudo )mtproxymax [a-z][a-z0-9-]*' "$README" | sed 's/.*mtproxymax //' | sort -u); do
    [[ $'\n'"$LABELS"$'\n' == *$'\n'"$word"$'\n'* ]] || unknown+=" $word"
done
check "the README has no command that does not exist" "" "$unknown"

# ── Exit codes ───────────────────────────────────────────────
wrong=""
for args in zzz-bad "secret zzz-bad" "upstream zzz-bad" "engine zzz-bad" "tune zzz-bad" "geoblock zzz-bad" \
    "geoblock add zz9" "port 70000" "domain bad_domain!" "traffic zzz-bad" "export-lb zzz-bad" \
    "export-report zzz-bad" "export-client zzz-bad" "unban 192.0.2.9" "ban zzz-bad" "pool zzz-bad" \
    "profile load zzz-bad" "restore zzz-bad" "secret add --zzz" "secret rename alice --zzz" "template zzz-bad" \
    "failover zzz-bad" "ip-score zzz-bad" "mask-backend !!" "tune set zzz-bad 1"; do
    # shellcheck disable=SC2086
    [ "$(rc $args)" != 0 ] || wrong+="; $args"
done
check "a wrong command is an error" "" "$wrong"
wrong=""
for args in help "help ban" version --version completion "secret list" "tune list" bans "replication status" \
    "export-lb nginx" port domain "syn-shield status" traffic; do
    # shellcheck disable=SC2086
    [ "$(rc $args)" = 0 ] || wrong+="; $args"
done
check "a good command is no error" "" "$wrong"

# ── Engine options ───────────────────────────────────────────
wrong=""
for args in "client_handshake 0" "tg_connect 0" "listen_backlog 0" "listen_backlog 2147483648" \
    "max_connections 4294967296" "accept_permit_timeout_ms 60001" "fake_cert_len 100" \
    "direct_relay_buffer_budget_max_bytes 4096" "direct_relay_buffer_budget_max_bytes 16777217" \
    "syn_limit 5" "conntrack_control true" "conntrack_control false"; do
    # shellcheck disable=SC2086
    [ "$(rc tune set $args)" != 0 ] || wrong+="; $args"
done
check "values that the engine refuses or ignores are refused" "" "$wrong"
section_of() { awk -v k="$1" '/^\[/ { s = $0 } $1 == k { print s, $0 }' "$CONFIG_DIR/config.toml"; }
printf 'conntrack_control|false\ntg_connect|7\nclient_handshake|0\n' > "$_TUNE_FILE"
load_settings; quiet generate_telemt_config
check "a stored conntrack control, which the engine cannot use, stays out of the config" "" \
    "$(section_of conntrack_control)$(section_of inline_conntrack_control)"
check "tg_connect is in the section that the engine reads" "[general] tg_connect = 7" "$(section_of tg_connect)"
check "a bad stored value does not reach the engine" 0 "$(grep -c '^client_handshake = 0$' "$CONFIG_DIR/config.toml")"
rm -f "$_TUNE_FILE"

trusted() { section_of proxy_protocol_trusted_cidrs | sed 's/.* = //'; }
PROXY_PROTOCOL=true PROXY_PROTOCOL_TRUSTED_CIDRS="10.0.0.1, 192.0.2.0/24"
quiet save_settings; quiet generate_telemt_config
check "the trusted load balancers reach the engine" '["10.0.0.1", "192.0.2.0/24"]' "$(trusted)"
PROXY_PROTOCOL_TRUSTED_CIDRS=none; quiet save_settings; quiet generate_telemt_config
check "no trusted address means nobody" "[]" "$(trusted)"
PROXY_PROTOCOL_TRUSTED_CIDRS=""; quiet save_settings; quiet generate_telemt_config
check "an old empty setting is written out as everybody" '["0.0.0.0/0", "::/0"]' "$(trusted)"
PROXY_PROTOCOL=false; quiet save_settings; quiet generate_telemt_config
check "the config names its STUN servers" 1 "$(section_of stun_servers | grep -c '^\[network\]')"

# ── The cover domain is never empty ──────────────────────────
PROXY_DOMAIN=""
check "a link without a domain setting gets the default domain" \
    "ee0123456789abcdef0123456789abcdef636c6f7564666c6172652e636f6d" \
    "$(build_faketls_secret 0123456789abcdef0123456789abcdef)"
PROXY_DOMAIN=example.com; quiet save_settings
quiet cli_main domain clear
load_settings
check "domain clear goes back to the default domain" cloudflare.com "$PROXY_DOMAIN"

# ── Reports do not guess ─────────────────────────────────────
DNS=""
host() { case "$*:$DNS" in *:down) ;; *2.0.0.127*:*) echo "x has address 127.0.0.2" ;;
    *:listed) echo "x has address 127.0.0.4" ;; *) echo "not found" ;; esac; }
get_public_ip() { echo 192.0.2.7; }
score() { DNS="$1"; run_ip_score check 2>&1 | plain | sed -n 's/.*Reputation Score: *//p'; }
check "an address that is not listed" "100 / 100" "$(score clean)"
check "an address that is listed" "60 / 100" "$(score listed)"
check "no DNS answer is no score" "none, because the blocklist was not checked" "$(score down)"

CERT=""
openssl() { [ "$1" != x509 ] || printf '%s' "$CERT"; }
timeout() { shift; "$@"; }
curl() { printf 000; return 7; }
out=$(run_cert_check nothing.example 2>&1); code=$?
check "a domain without a certificate is an error" 1 "$code"
check "no answer is shown as 000 once" 1 "$(echo "$out" | grep -c ' 000 ')"
CERT=$'notAfter=Jan  1 00:00:00 2030 GMT\nissuer=CN = Test CA\n'
check "a domain with a certificate is no error" 0 "$(run_cert_check good.example >/dev/null 2>&1; echo $?)"

echo "5000|7000" > "$INSTALL_DIR/relay_stats/cumulative_traffic"
echo "100|100" > "$INSTALL_DIR/relay_stats/global_traffic_snapshot"
_fetch_metrics() { return 1; }
get_proxy_stats() { echo "999999 999999 3"; }
check "without metrics only saved traffic is shown" "5000 7000 3" "$(get_cumulative_proxy_stats)"
_fetch_metrics() { printf 'telemt_user_octets_from_client_total{user="u"} 150\ntelemt_user_octets_to_client_total{user="u"} 120\n'; }
get_proxy_stats() { echo "150 120 3"; }
check "with metrics the new traffic is added" "5050 7020 3" "$(get_cumulative_proxy_stats)"

# ── The command for users without root rights ────────────────
mkdir -p "$TEST_ROOT/bin"
quiet _install_command
check "the command is a file of its own" no "$([ -L "$BIN_FILE" ] && echo yes || echo no)"
check "everybody can run it" -rwxr-xr-x "$(ls -l "$BIN_FILE" | cut -c1-10)"
printf '#!/bin/bash\necho "installed $*"\n' > "$INSTALL_DIR/mtproxymax"
check "it hands over to the installed version" "installed status --json" \
    "$(INSTALL_DIR="$INSTALL_DIR" BIN_FILE="$BIN_FILE" "$BASH" "$BIN_FILE" status --json 2>&1)"
if [ "$(id -u)" -ne 0 ]; then
    chmod 000 "$INSTALL_DIR"
    run_it() { INSTALL_DIR="$INSTALL_DIR" BIN_FILE="$BIN_FILE" "$BASH" "$BIN_FILE" "$@" 2>&1; }
    check "a user without root rights can ask for the version" 1 "$(run_it version | grep -c "$VERSION")"
    check "and gets help" 1 "$(run_it status --help | grep -c 'mtproxymax status')"
    check "other commands say that they need root" 1 "$(run_it status | grep -ci 'root')"
    chmod 700 "$INSTALL_DIR"
fi

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
