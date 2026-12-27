#!/bin/bash
# "mtproxymax reach": the question to check-host.net, what its answers mean, the exit codes,
# the regular check with its alerts, and the bot command. check-host.net is a stub with
# answers in the form of its real ones; nothing leaves this computer.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$CONFIG_DIR"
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
cli() { : > "$T/asked"; OUT=$(set -eo pipefail; cli_main "$@" 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g'; exit "${PIPESTATUS[0]}"); RC=$?; }

check_root() { :; }
docker() { :; }
is_proxy_running() { return 0; }
STATE=running
proxy_state() { echo "$STATE"; }
telegram_service_running() { return 0; }
get_public_ip() { echo "${ADDRESS:-203.0.113.9}"; }
# Time passes without waiting
CLOCK=1000
sleep() { :; }
_read_uptime() { CLOCK=$((CLOCK + 4)); _UPTIME=$CLOCK; }

# ── The stub. nodes: 6 in Iran, 2 in Russia, 1 in Turkey, 1 or 2 elsewhere ──
node() { printf '%s"%s.node.check-host.net":{"asn":"AS1","ip":"%s","location":["%s","%s","%s"]}' "$SEP" "$1" "$2" "$3" "$4" "$5"; SEP=,; }
{
    SEP=""
    printf '{"nodes":{'
    for i in 1 2 3 4 5 6; do node "ir$i" "185.105.238.$i" ir Iran Tehran; done
    node ru1 185.209.160.88 ru Russia Moscow
    node ru2 171.22.239.28 ru Russia 'Mos\u001b[31mcow<b>*'
    node tr1 185.23.17.21 tr Turkey Istanbul
    node de1 142.132.174.167 de Germany Nuremberg
    node nl1 141.98.234.68 nl Netherlands Amsterdam
    node nl2 141.98.234.69 nl Netherlands Meppel
    node fi1 95.85.1.1 fi Finland Helsinki
    printf '}}'
} > "$T/nodes.json"

# $T/world: "<country> <ok|timeout|refused|evil|pending|empty|mixed>" per line, * for the rest
world() { printf '%s\n' "$@" > "$T/world"; }
curl() {
    local url="${!#}" n how sep="" i=0
    printf '%s\n' "$url" >> "$T/asked"
    [ ! -s "$T/broken" ] || { read -r n how < "$T/broken"; printf '%s' "$how"; return "$n"; }
    case "$url" in
        https://check-host.net/nodes/hosts) cat "$T/nodes.json" ;;
        "https://check-host.net/check-tcp?host="*)
            printf '%s' "$url" | grep -o 'node=[^&]*' | cut -d= -f2 > "$T/chosen"
            [ ! -s "$T/refuse" ] || { cat "$T/refuse"; return 0; }
            printf '{"nodes":{'
            while read -r n; do printf '%s"%s":["%s","X","Y","1.2.3.4","AS1"]' "$sep" "$n" "${n:0:2}"; sep=,; done < "$T/chosen"
            printf '},"ok":1,"permanent_link":"https:\\/\\/check-host.net\\/check-report\\/abc123","request_id":"abc123"}'
            ;;
        https://check-host.net/check-result/abc123)
            printf '{'
            while read -r n; do
                how=$(awk -v c="${n:0:2}" '$1 == c { print $2; f = 1; exit } $1 == "*" { d = $2 } END { if (!f) print d }' "$T/world")
                i=$((i + 1))
                [ "$how" != mixed ] || { how=ok; [ $((i % 2)) = 0 ] || how=timeout; }
                case "$how" in
                    ok) how='[{"address":"203.0.113.9","time":0.0583}]' ;;
                    timeout) how='[{"error":"Connection timed out"}]' ;;
                    refused) how='[{"error":"Connection refused"}]' ;;
                    evil) how='[{"error":"\u001b[2Jno_*way*\"|$(id)"}]' ;;
                    empty) how='[null]' ;;
                    *) how=null ;;
                esac
                printf '%s"%s":%s' "$sep" "$n" "$how"; sep=,
            done < "$T/chosen"
            printf '}'
            ;;
        *) return 7 ;;
    esac
}
chosen() { cut -c1-2 "$T/chosen" | sort | uniq -c | awk '{ printf "%s%s=%s", (NR > 1 ? " " : ""), $2, $1 }'; }

PROXY_PORT=443
save_settings >/dev/null
printf 'ann|0123456789abcdef0123456789abcdef|1700000000|true|0|0|0|0||\n' > "$SECRETS_FILE"

echo "reach: who can open the port"

# ── Reading JSON ──
check "values with their path" $'a|0|1\na|1|null\na|2|b|c/d e' "$(printf '{"a":[1, null,{"b":"c\\/d\\te"}],\n"z":{}}' | _json_values | tr '\t' '|')"
for bad in '' '{' '{"a":1' '{"a":1}}' '{"a":[1}' '{"a":"x' '<html>no</html>]'; do
    printf '%s' "$bad" | _json_values >/dev/null
    check "not complete JSON: ${bad:-nothing}" 1 "$?"
done

# ── Nothing is sent without a yes ──
world '* ok'
cli reach
check "without a yes nothing was checked" 2 "$RC"
has "it says who would get the address" "check-host.net" "$OUT"
check "and nothing was sent" "" "$(cat "$T/asked")"
cli reach --json
has "the same as JSON" '{"ok":false,"error":"This sends 203.0.113.9' "$OUT"
check "exit code with --json" 2 "$RC"
_REACH_HOST=203.0.113.9 _REACH_PORT=443
(_IN_MENU=true; _reach_consent false <<< "" >/dev/null 2>&1); check "Enter means no" 1 "$?"
(_IN_MENU=true; _reach_consent false < /dev/null >/dev/null 2>&1); check "end of input means no" 1 "$?"
check "a no is not stored as a yes" "REACH_CONSENT='false'" "$(grep REACH_CONSENT "$SETTINGS_FILE")"
(_IN_MENU=true; _reach_consent false <<< y >/dev/null 2>&1); check "y means yes" 0 "$?"
check "the yes is stored" "REACH_CONSENT='true'" "$(grep REACH_CONSENT "$SETTINGS_FILE")"

# ── The question ──
cli reach
check "reachable everywhere: exit code 0" 0 "$RC"
check "5 nodes per country and one in each of 2 other countries" "de=1 ir=5 nl=1 ru=2" "$(chosen)"
check "address and port in the question" 1 "$(grep -c 'check-tcp?host=203.0.113.9:443&node=ir1.node.check-host.net&' "$T/asked")"
has "result" "Iran                   reachable: 5 of 5 nodes connected" "$OUT"
has "time of a node" "connected in 58 ms" "$OUT"
has "an open port proves little" "no proof that Telegram works" "$OUT"
hasnt "outside text cannot colour the terminal" $'\x1b' "$OUT"
cli reach TR,de nl
check "country codes in any form; the control is elsewhere" "de=1 fi=1 nl=2 tr=1" "$(chosen)"
has "one node is weak evidence" "Weak evidence for Turkey, Germany" "$OUT"
cli reach all
check "all countries, no control" "de=1 fi=1 ir=5 nl=2 ru=2 tr=1" "$(chosen)"
cli reach --port 8443 ir
check "another port" 1 "$(grep -c 'host=203.0.113.9:8443&' "$T/asked")"
has "nobody listens there" "Nothing on this server listens on port 8443" "$OUT"
for bad in "xyz" "1r" "--port" "--port 0" "--port=99999" "--port x" "--frob" "ir;id" ","; do
    # shellcheck disable=SC2086
    cli reach $bad
    check "refused: reach ${bad}" "2 " "$RC $(cat "$T/asked")"
done
cli reach ""
check "refused: an empty country" "2 " "$RC $(cat "$T/asked")"

# ── What the answers mean ──
world 'ir timeout' '* ok'
cli reach
check "blocked in one country: exit code 1" 1 "$RC"
has "blocked there" "Iran                   NOT reachable: 0 of 5" "$OUT"
has "said in words" "Probably blocked in: Iran." "$OUT"
world '* refused'
cli reach
check "closed for everybody: exit code 1" 1 "$RC"
has "that is no block" "The port is closed for everybody" "$OUT"
hasnt "and is not called one" "Probably blocked" "$OUT"
cli reach --json
has "in JSON too" '"result":"closed","closed_for_everybody":true' "$OUT"
world 'de empty' 'nl pending' '* timeout'
cli reach
has "without a control result the reason is open" "this can be a block, or a port that is closed" "$OUT"
hasnt "so it is not called a block" "Probably blocked" "$OUT"
world 'ir mixed' '* ok'
cli reach
check "partly reachable: exit code 1" 1 "$RC"
has "partly" "Iran                   partly reachable" "$OUT"
world 'ru pending' '* ok'
cli reach
check "a country without a result: exit code 2" 2 "$RC"
has "no result" "Russia                 no result" "$OUT"
world '* pending'
cli reach
check "no result at all: exit code 2" 2 "$RC"
has "said" "gave no result in time" "$OUT"
world '* ok'
cli reach cn ir
check "a country without a node: exit code 2" 2 "$RC"
has "said" "check-host.net has no test server there" "$OUT"
world 'ru evil' '* ok'
cli reach
has "outside text is cut down to plain characters" "no way  (id)" "$(printf '%s' "$OUT" | tr -c '\n -~' '?' | sed 's/noway/no way/; s/  *id/  (id)/')"
hasnt "no Markdown from outside" "*" "$OUT"

# ── When check-host.net does not play along ──
for c in "22|refused the question" "28|did not answer" "7|did not answer" "0 <html>hi</html>|does not understand" "0 {\"nodes\":{}}|empty list"; do
    printf '%s\n' "${c%%|*}" > "$T/broken"
    cli reach
    has "answer ${c%%|*}: ${c#*|}" "${c#*|}" "$OUT"
    check "exit code 2" 2 "$RC"
done
rm -f "$T/broken"
echo '{"error":"limit_exceeded <b>"}' > "$T/refuse"
cli reach
has "its reason is shown" "did not accept the check: limit_exceeded b." "$OUT"
check "exit code 2" 2 "$RC"
echo '{"ok":1,"request_id":"../../x"}' > "$T/refuse"
cli reach
check "a request id with a path is refused" "2 0" "$RC $(grep -c 'check-result' "$T/asked")"
rm -f "$T/refuse"

# ── Checks that make no sense are not made ──
STATE=stopped; cli reach; check "stopped proxy" "2 " "$RC $(cat "$T/asked")"; STATE=running
echo 443 > "$MAINTENANCE_FILE"; cli reach; check "maintenance mode" "2 " "$RC $(cat "$T/asked")"
has "says why" "Maintenance mode is on" "$OUT"; rm -f "$MAINTENANCE_FILE"
for ADDRESS in 10.0.0.1 192.168.1.4 172.20.0.1 100.64.0.9 127.0.0.1 2001:db8::1; do
    cli reach; check "address ${ADDRESS} is not sent" "2 " "$RC $(cat "$T/asked")"
done
ADDRESS=10.example.org; cli reach; check "a domain that starts like a private address" 1 "$(grep -c 'host=10.example.org:443' "$T/asked")"
ADDRESS=172.15.0.1; cli reach; check "a public address next to a private range" 1 "$(grep -c 'host=172.15.0.1:443' "$T/asked")"
unset ADDRESS

# ── Rules of this server ──
printf '185.209.160.0/24\n171.22.239.28\n2001:db8::/32\n142.132.174.166\n' > "$BANLIST_FILE"
cli reach
has "banned test servers cannot be asked" "Russia                 not checked: this server refuses the test servers there (ban list)" "$OUT"
check "they are not asked" "de=1 ir=5 nl=1" "$(chosen)"
check "that says nothing about the people there: exit code 2" 2 "$RC"
rm -f "$BANLIST_FILE"
_firewall_rule_live() { return 0; }
# The country sets of this stub have the addresses of the nodes by their first two numbers.
# As in the real lists, the address of ru1 does not count to Russia.
ipset() { [ "$1" = test ] || return 0; case "$2 $3" in "mtpmax_ir 185.105."* | "mtpmax_de 142.132."* | "mtpmax_ru 171.22."*) ;; *) return 1 ;; esac; }
BLOCKLIST_COUNTRIES=ir; save_settings
cli reach
has "geo-blocking is named" "Iran                   refused by this server itself (geo-blocking)" "$OUT"
check "the others are asked" "de=1 nl=1 ru=2" "$(chosen)"
check "people there cannot connect: exit code 1" 1 "$RC"
BLOCKLIST_COUNTRIES=ru; save_settings
cli reach
has "also when a test server there would get through" "Russia                 refused by this server itself (geo-blocking)" "$OUT"
check "such a server is not asked" "de=1 ir=5 nl=1" "$(chosen)"
GEOBLOCK_MODE=whitelist BLOCKLIST_COUNTRIES=ir,de; save_settings
cli reach
has "whitelist is named" "Russia                 refused by this server itself (geo-blocking, only IR,DE may connect)" "$OUT"
check "only control nodes that may connect" "de=1 ir=5" "$(chosen)"
GEOBLOCK_MODE=whitelist BLOCKLIST_COUNTRIES=ir,tr; save_settings
cli reach tr
has "an allowed country whose test servers count to another one" "Turkey                 not checked: this server refuses the test servers there (geo-blocking counts" "$OUT"
check "exit code 2" 2 "$RC"
cli reach --port 9999
check "the country filter does not hold for other ports" "de=1 ir=5 nl=1 ru=2" "$(chosen)"
GEOBLOCK_MODE=blacklist BLOCKLIST_COUNTRIES=""; save_settings

# ── JSON ──
world 'ir timeout' '* ok'
cli reach --json
check "exit code with --json" 1 "$RC"
printf '%s' "$OUT" | _json_values > "$T/j"
check "it is complete JSON" 0 "$?"
check "only JSON" 1 "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"
has "verdict" $'countries\t0\tverdict\tblocked' "$(cat "$T/j")"

# ── The regular check ──
echo "reach watch"
ALERTS="$T/alerts"; : > "$ALERTS"
TG_WORKS=true
telegram_send_message() { [ "$TG_WORKS" = true ] || return 1; printf 'tg %s\n' "$1" >> "$ALERTS"; }
webhook_send() { printf 'wh %s\n' "$1" | tr '\n' ' ' >> "$ALERTS"; echo >> "$ALERTS"; }
for bad in 0 25 1.5 x -3; do cli reach watch on "$bad"; check "refused: watch on ${bad}" "1 0" "$RC $(sed -n "s/^REACH_WATCH_HOURS='\(.*\)'/\1/p" "$SETTINGS_FILE")"; done
cli reach watch frob; check "unknown word" 1 "$RC"
cli reach watch on
check "default: every 6 hours" "0 6" "$RC $(sed -n "s/^REACH_WATCH_HOURS='\(.*\)'/\1/p" "$SETTINGS_FILE")"
has "without a way for alerts it says so" "Nobody gets an alert" "$OUT"
cli reach watch on 08; check "a leading zero" 8 "$(sed -n "s/^REACH_WATCH_HOURS='\(.*\)'/\1/p" "$SETTINGS_FILE")"
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=5; load_settings
TELEGRAM_ENABLED=true TELEGRAM_BOT_TOKEN=1:x TELEGRAM_CHAT_ID=5 save_settings

# One check, as if its time had come
due() { sed -i.bak 's/^checked|[0-9]*/checked|1000/' "$_REACH_STATE" 2>/dev/null; }
round() { due; : > "$T/asked"; (set -eo pipefail; cli_main reach watch run) >/dev/null 2>&1 </dev/null; }
kind() { sed -n 's/^checked|[0-9]*|\([a-z]*\)|.*/\1/p' "$_REACH_STATE"; }
alerts() { grep -c "^$1 " "$ALERTS"; }
state() { sed -n "s/^c|$1|[^|]*|\([a-z]*\)|.*/\1/p" "$_REACH_STATE"; }

world '* ok'; round
check "the first check is noted" "normal ok ok" "$(kind) $(sed -n 's/^c|ir|Iran|\([a-z]*\)|\([a-z]*\)|.*/\1 \2/p' "$_REACH_STATE")"
check "without an alert" 0 "$(alerts tg)"
: > "$T/asked"; (cli_main reach watch run) >/dev/null 2>&1
check "not again before its time" "" "$(cat "$T/asked")"
world 'ir timeout' '* ok'; round
check "a change is checked again soon" "confirm 0" "$(kind) $(alerts tg)"
world '* ok'; round
check "it was a hiccup: no alert" "normal 0" "$(kind) $(alerts tg)"
world 'ir timeout' '* ok'; round; round
check "seen twice: one alert each" "normal 1 1" "$(kind) $(alerts tg) $(alerts wh)"
has "it says where" "🔴 *Iran* cannot open the port any more" "$(cat "$ALERTS")"
round; round
check "no second alert" "1 1" "$(alerts tg) $(alerts wh)"
echo 28 > "$T/broken"; round; round; rm -f "$T/broken"
check "a check that did not work is no news" "failed 1" "$(kind) $(alerts tg)"
world '* timeout'; round; round
check "closed for everybody is no news about a country" 1 "$(alerts tg)"
has "but the status says it" "closed for everybody" "$(_reach_watch status)"
world 'ir pending' '* ok'; round; round
check "no result is no news" 1 "$(alerts tg)"
world '* ok'; round; round
check "free again: an alert" "2 2" "$(alerts tg) $(alerts wh)"
has "it says so" "🟢 *Iran* can open the port again" "$(cat "$ALERTS")"

# Telegram is away: the webhooks get it once, Telegram later, without a new check
world 'ru refused' '* ok'; TG_WORKS=false; round; round
check "Telegram was away" "2 3" "$(alerts tg) $(alerts wh)"
: > "$T/asked"; (cli_main reach watch run) >/dev/null 2>&1
check "tried again without another check" "2 3 " "$(alerts tg) $(alerts wh) $(cat "$T/asked")"
TG_WORKS=true; (cli_main reach watch run) >/dev/null 2>&1; (cli_main reach watch run) >/dev/null 2>&1
check "sent once when it is back" "3 3" "$(alerts tg) $(alerts wh)"

# Only Iran may connect, so there is no other country to compare with
geo() { load_settings; GEOBLOCK_MODE="$1" BLOCKLIST_COUNTRIES="$2"; save_settings; }
world '* ok'; round; round; geo whitelist ir; round; : > "$ALERTS"
check "only Iran may connect: it is reachable" ok "$(state ir)"
world 'ir timeout' '* ok'; round
check "one failure is no news yet" "confirm 0" "$(kind) $(alerts tg)"
round; round
check "two are: one alert each" "noaccess normal 1 1" "$(state ir) $(kind) $(alerts tg) $(alerts wh)"
has "it does not claim a block" "either it is blocked there, or the port is closed for everybody" "$(cat "$ALERTS")"
hasnt "nor that other countries can connect" "Other countries can" "$(cat "$ALERTS")"
cli reach watch status
has "status: the last check" "Result:      Iran: NOT reachable" "$OUT"
has "status: the same below" "Iran:        NOT reachable (blocked there, or closed for everybody) since" "$OUT"
has "status names the limit" "lets in none of the countries to compare with" "$OUT"
has "and the country that is not checked" "Russia is not checked, because this server refuses it itself" "$OUT"
cli doctor
has "doctor has a warning" "!  Reach watch: Iran: NOT reachable" "$OUT"
geo blacklist ""; round; round
check "with a comparison it is a block, which is no second alert" "blocked 1" "$(state ir) $(alerts tg)"
geo whitelist ir; world '* ok'; round; round
check "free again: an alert" "ok 2 2" "$(state ir) $(alerts tg) $(alerts wh)"
world 'ir timeout' '* ok'; round; geo blacklist ""; round
check "the two checks may see it in different ways" "blocked 3" "$(state ir) $(alerts tg)"
world '* ok'; round; round
cli reach watch on; hasnt "no word about it without a country filter" "geo-blocking" "$OUT"
geo whitelist ir; cli reach watch on
has "watch on names the limit" "lets in none of the countries to compare with" "$OUT"
geo whitelist ir,de; cli reach watch on
hasnt "Germany is enough to compare with" "to compare with" "$OUT"
geo blacklist ir,ru; cli reach watch on
has "nothing left to check" "no alert can come" "$OUT"
round; cli doctor; has "doctor does not call that fine" "!  Reach watch: Iran: refused by this server" "$OUT"
geo blacklist ""; world '* ok'; round; round
cli doctor; has "doctor is green when all is well" "Reach watch on (last check: Iran: reachable, Russia: reachable)" "$OUT"
echo 28 > "$T/broken"; round; rm -f "$T/broken"
cli doctor; has "but not after a check that did not work" "!  Reach watch: check-host.net did not answer" "$OUT"

# A server that cannot be checked at all
cli reach watch off
for ADDRESS in 2001:db8::1 10.0.0.1; do
    cli reach watch on
    check "watch on is refused with the address ${ADDRESS}" "1 0" "$RC $(sed -n "s/^REACH_WATCH_HOURS='\(.*\)'/\1/p" "$SETTINGS_FILE")"
    has "it says why" "address" "$OUT"; hasnt "without a success" "Reach watch is on" "$OUT"
done
unset ADDRESS
STATE=stopped; cli reach watch on 6; STATE=running
has "a stopped proxy can be started later: only a warning" "0 " "$RC $OUT"
has "with the reason" "At the moment nothing can be checked: The proxy is not running" "$OUT"
rm -f "$_REACH_STATE"; round

# Full disk: no question and no alert
real=$(declare -f _replace_file_checked)
_replace_file_checked() { return 1; }
world '* ok'; round
check "nothing is sent when the result cannot be saved" "" "$(cat "$T/asked")"
eval "$real"

# The sweep only starts it when its time has come
printf '#!/bin/bash\necho "$*" >> "%s"\n' "$T/started" > "$INSTALL_DIR/mtproxymax"; chmod +x "$INSTALL_DIR/mtproxymax"
due; _reach_watch_if_due; wait; check "due: started" "reach watch run" "$(cat "$T/started")"
round; rm -f "$T/started"; _reach_watch_if_due; wait; check "not due: not started" "" "$(cat "$T/started" 2>/dev/null)"
sed -i.bak "s/^checked|[0-9]*/checked|$(($(date +%s) + 90000))/" "$_REACH_STATE"
_reach_watch_if_due; wait; check "a time in the future does not stop it" "reach watch run" "$(cat "$T/started")"
cli reach watch off
check "off" "0 0" "$RC $(sed -n "s/^REACH_WATCH_HOURS='\(.*\)'/\1/p" "$SETTINGS_FILE")"
check "the old result is gone" no "$([ -e "$_REACH_STATE" ] && echo yes || echo no)"
round; check "off: nothing is sent" "" "$(cat "$T/asked")"
check "the sweep looks at the setting first" 1 "$(sed -n '/^        sweep)/,/;;/p' "$SCRIPT" | grep -c 'REACH_WATCH_HOURS:-0}" = 0 \] || _reach_watch_if_due')"

# ── Settings ──
sed -i.bak "s/^REACH_WATCH_HOURS=.*/REACH_WATCH_HOURS='99; id'/; s/^REACH_CONSENT=.*/REACH_CONSENT='maybe'/" "$SETTINGS_FILE"
load_settings; check "bad values count as off" "0 false" "$REACH_WATCH_HOURS $REACH_CONSENT"
sed -i.bak "/^REACH_/d" "$SETTINGS_FILE"
REACH_WATCH_HOURS=0 REACH_CONSENT=false; load_settings; check "settings of v1.5-LTS: off" "0 false" "$REACH_WATCH_HOURS $REACH_CONSENT"
has "a cloned server asks for itself" " REACH_CONSENT REACH_WATCH_HOURS " "$_CLONE_SKIP_KEYS"

# ── Saves from another server ──
echo "reach and saves"
restart_proxy_container() { :; }
_engine_config_in_sync() { :; }
apply_firewall_rules() { :; }
_host_tuning() { :; }
get_export_dir() { echo "$T"; }
reach_is() { REACH_CONSENT="$1" REACH_WATCH_HOURS="$2"; save_settings >/dev/null 2>&1; }
now() { sed -n "s/^REACH_[A-Z_]*='\(.*\)'/\1/p" "$SETTINGS_FILE" | tr '\n' ' '; }
reach_is true 3; printf 'checked|1000|normal|old server\n' > "$_REACH_STATE"
migrate_export "$T/m.tgz" >/dev/null 2>&1; profile_save p >/dev/null 2>&1; run_snapshot create s >/dev/null 2>&1
cp "$INSTALL_DIR/profiles/p/settings.conf" "$T/p.before"
rm -f "$_REACH_STATE"
for how in "migrate_import $T/m.tgz" "restore_backup $T/m.tgz" "profile_load p" "run_snapshot restore s"; do
    reach_is false 0; rm -f "$_REACH_STATE"
    OUT=$($how <<< y 2>&1); RC=$?
    check "${how%% *}: no yes and no regular check from another server" "0 false 0 " "$RC $(now)"
    check "${how%% *}: says once how to turn it on" 1 "$(grep -c 'mtproxymax reach watch on 3' <<< "$OUT")"
done
check "the profile itself is unchanged" same "$(cmp -s "$T/p.before" "$INSTALL_DIR/profiles/p/settings.conf" && echo same)"
for how in "restore_backup $T/m.tgz" "profile_load p" "run_snapshot restore s"; do
    reach_is true 0; OUT=$($how <<< y 2>&1)
    check "${how%% *}: comes back where there is a yes" "true 3 " "$(now)"
    hasnt "${how%% *}: without a word" "reach check" "$OUT"
done
reach_is true 5; printf 'checked|2000|normal|this server\n' > "$_REACH_STATE"
OUT=$(migrate_import "$T/m.tgz" 2>&1)
check "migrate import: this server keeps its own check" "true 5 " "$(now)"
check "and its own results" "checked|2000|normal|this server" "$(cat "$_REACH_STATE")"
hasnt "nothing to say then" "reach check" "$OUT"
reach_is true 0; rm -f "$_REACH_STATE"; migrate_import "$T/m.tgz" >/dev/null 2>&1
check "migrate import: the results of the other server stay behind" "true 0  no" "$(now) $([ -e "$_REACH_STATE" ] && echo yes || echo no)"
sed -i.bak '/^REACH_/d' "$INSTALL_DIR/profiles/p/settings.conf"; reach_is false 0
OUT=$(profile_load p 2>&1); check "a save of v1.5-LTS" "0 " "$? $(grep -o 'reach check' <<< "$OUT")"

# ── The bot ──
echo "reach in the bot"
telegram_generate_service_script >/dev/null 2>&1
DAEMON="$INSTALL_DIR/mtproxymax-telegram.sh"
bash -n "$DAEMON"; check "the bot script is valid" 0 "$?"
awk '/^_tg_reach_lines\(\)/,/^}$/' "$DAEMON" > "$T/fn"; . "$T/fn"
world 'ir timeout' '* ok'
REACH_CONSENT=true; save_settings
cli_main reach > "$T/out" 2>&1
LINES_TG=$(_tg_reach_lines < "$T/out")
has "a country is one line" "❌ Iran NOT reachable: 0 of 5 nodes connected" "$LINES_TG"
hasnt "without the single test servers" "Tehran" "$LINES_TG"
hasnt "without colours" $'\x1b' "$LINES_TG"
has "sentences are not broken" "The test servers are in data centres: home and mobile networks" "$LINES_TG"
has "an error is shown" "❌ check-host.net did not answer." "$(printf '  \033[0;31m[✗]\033[0m check-host.net did not answer.\n' | _tg_reach_lines)"

cat > "$T/bot.sh" <<'BOT'
sends="$T/sends"; : > "$sends"; : > "$T/started"
awk '/^# Main loop \(single/ { exit } { print }' "$DAEMON" > "$T/daemon-fns.sh"
. "$T/daemon-fns.sh"
load_tg_settings() { :; }
_tg_header() { :; }
_tg_button_bar() { :; }
_check_tg_role() { echo "$ROLE"; }
_tg_security_log() { :; }
tg_send_to() { printf '%s\n' "$2" >> "$sends"; }
tg_send_to_kb() { printf '%s KB=%s\n' "$2" "$3" >> "$sends"; }
tg_edit() { printf '%s KB=%s\n' "$3" "$4" >> "$sends"; }
tg_answer_cb() { printf 'toast %s\n' "$2" >> "$sends"; }
_tg_metrics_raw() { :; }
ROLE=superadmin REACH_CONSENT=false
_process_cmd 1 5 "/mp_reach"; wait; echo "A $(cat "$T/started")|$(cat "$sends")"; : > "$sends"
_process_callback 5 7 1 "c:reach:ir-tr"; wait; echo "B $(cat "$T/started")"; : > "$T/started"; : > "$sends"
REACH_CONSENT=true
_process_cmd 1 5 "/mp_reach IR, tr"; wait; echo "C $(cat "$T/started")"; : > "$T/started"
_process_cmd 1 5 "/mp_reach --port 22"; _process_cmd 1 5 '/mp_reach $(id)'; wait; echo "D $(cat "$T/started")"
ROLE=reseller; _process_cmd 1 5 "/mp_reach"; ROLE=none; _process_cmd 1 5 "/mp_reach"
_process_callback 5 7 1 "c:reach:ir"; ROLE=reseller; _process_callback 5 7 1 "c:reach:ir"; wait; echo "E $(cat "$T/started")"
ROLE=superadmin; : > "$sends"; _process_callback 5 7 1 "a:reach:_"; wait; echo "F $(cat "$T/started")|$(cat "$sends")"
# A check that takes a while. A second person asks, then the bot is restarted.
printf '#!/bin/bash\necho "$*" >> "%s"\nwhile [ ! -e "%s" ]; do sleep 0.1; done\n' "$T/started" "$T/go" > "$INSTALL_DIR/mtproxymax"
rm -f "$T/go"; : > "$T/started"; _process_cmd 1 5 "/mp_reach"
for _ in $(seq 50); do [ ! -s "$T/started" ] || break; sleep 0.1; done
: > "$sends"; _process_cmd 1 7 "/mp_reach de"; _process_callback 7 7 1 "c:reach:de"; echo "G $(cat "$T/started")|$(cat "$sends")"
MARK=$(ls "$INSTALL_DIR"/relay_stats/.reach_ask.*); echo "H $(cat "$MARK")"
touch "$T/go"; wait; echo "I $(ls "$INSTALL_DIR"/relay_stats/.reach_ask.* 2>/dev/null)"
: > "$sends"; echo 5 > "$INSTALL_DIR/relay_stats/.reach_ask.999999999"
_tg_report_cut_broadcasts; _tg_report_cut_broadcasts; echo "J $(cat "$sends")"
BOT
BOT=$(export T DAEMON INSTALL_DIR; bash "$T/bot.sh" 2>&1)
part() { printf '%s\n' "$BOT" | awk -v p="$1" '/^[A-J] / { on = ($1 == p) } on'; }
has "without a yes the bot asks first" "A |🌍 *Check the reach?*" "$(part A)"
has "with a button" '"callback_data":"c:reach:ir-ru"' "$(part A)"
check "the button starts it" "B reach ir tr --yes" "$(part B)"
check "the command starts it" "C reach ir tr --yes" "$(part C)"
check "no options and no shell from the chat" "D " "$(part D)"
check "resellers and strangers cannot" "E " "$(part E)"
has "the menu button explains it first" "sends the address and port of the proxy to check-host.net" "$(part F)"
has "and only then has the button" '"callback_data":"c:reach:_"' "$(part F)"
check "a second question during a check is not started" "G reach ir ru --yes" "$(part G | head -1 | cut -d'|' -f1)"
has "and the person hears it" "this one was not started. Try again in a minute" "$(part G)"
has "the button too" "toast Another check is running" "$(part G)"
hasnt "no result is promised" "result comes" "$(part G)"
check "a running check is noted with its chat" "H 5" "$(part H)"
check "and no longer when it is done" "I " "$(part I)"
check "a check that a restart cut off is reported once" 1 "$(part J | grep -c 'no result. To check again: /mp\\_reach')"
has "it does not keep the lock of the bot" "exec 7>&-" "$(sed -n '/^_tg_reach()/,/^}/p' "$DAEMON")"
has "for superadmins in the command list" "mp_reach|" "$(telegram_print_commands superadmin)"
hasnt "not for resellers" "mp_reach" "$(telegram_print_commands reseller)"

# ── Help and completion ──
has "help" "reach watch" "$(show_command_help reach)"
eval "$(emit_completion)"
COMP_WORDS=(mtproxymax reach watch o) COMP_CWORD=3; _mtproxymax_completion
check "completion" "on off" "${COMPREPLY[*]}"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
