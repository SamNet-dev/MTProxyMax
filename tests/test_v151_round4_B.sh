#!/bin/bash
# Webhook warnings while Telegram is unreachable, replication with another SSH user than
# root, and a WEB endpoint that loses its last user. The engine model below refuses what
# the real one refuses: an enabled WEB part with a domain that has no user.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
mkdir -p "$INSTALL_DIR/relay_stats" "$INSTALL_DIR/backups" "$CONFIG_DIR" "$T/bin" "$T/slave"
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

check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }
K=0123456789abcdef0123456789abcdef

echo "Round 4: WEB, webhooks and replication"

# ── Webhooks while Telegram does not answer (Tremote2) ───────
quiet telegram_generate_service_script
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
soon=$(_utc_now_plus 172800 '+%Y-%m-%dT%H:%M:%SZ')
for u in ex1 ex2 ex3; do printf '%s|%s|1700000000|true|0|0|0|%s||\n' "$u" "$K" "$soon"; done > "$SECRETS_FILE"
printf "%s='%s'\n" TELEGRAM_ENABLED true TELEGRAM_BOT_TOKEN 1:x TELEGRAM_CHAT_ID 1 TELEGRAM_ALERTS_ENABLED true > "$SETTINGS_FILE"
echo "https://hook.example.org/x" > "$INSTALL_DIR/webhooks.conf"
: > "$T/hook"; : > "$T/tg"; : > "$T/down"
{
    sed '/^exec 7>/,$d' "$BOT"
    echo 'is_running() { return 0; }; curl() { return 1; }; sleep() { :; }; update_traffic() { :; }; _tg_periodic_report() { :; }'
    echo '_tg_send_pieces() { echo "$3" | grep -o "ex[0-9]" >> "$T/tg"; [ ! -e "$T/down" ]; }'
    echo 'webhook_send() { echo "$1" | grep -o "ex[0-9]" >> "$T/hook"; }'
    # Two rounds without Telegram, then two with it
    echo 'N=0; process_commands() { N=$((N + 1)); [ "$N" != 2 ] || { rm -f "$T/down"; echo back | tee -a "$T/tg" >> "$T/hook"; }; [ "$N" -lt 4 ] || exit 0; }'
    sed -n '/^exec 7>/,$p' "$BOT" | sed 's/_last_enforcement)) -ge 300 \]/_last_enforcement)) -ge 0 ]/; s/_last_traffic_update)) -ge 60 \]/_last_traffic_update)) -lt 0 ]/'
} > "$T/loop.sh"
timeout 30 bash "$T/loop.sh" >/dev/null 2>&1
check "the webhook hears of each user once, while Telegram is away" "ex1 ex2 ex3 back" "$(echo $(cat "$T/hook"))"
check "Telegram is asked once per round while it is away, and gets all users later" "ex1 ex1 back ex1 ex2 ex3" "$(echo $(cat "$T/tg"))"
rm -f "$INSTALL_DIR/webhooks.conf"

# ── Replication with another SSH user (Tremote3) ─────────────
# The slave: its folder is open to root only. "sudo" makes this user root.
export SLAVE="$T/slave" MASTER="$INSTALL_DIR"
cat > "$T/bin/ssh" <<'FAKE'
#!/bin/bash
cmd="${*: -1}"
cmd="${cmd//$MASTER/$SLAVE}"
export PATH="$T/bin:$PATH"
exec sh -c "$cmd"
FAKE
cat > "$T/bin/id" <<'FAKE'
#!/bin/bash
echo "${AS_ROOT:-1000}"
FAKE
# A test can run as root, for whom every folder is writable
cat > "$T/bin/sudo" <<'FAKE'
#!/bin/bash
[ -e "$T/may_sudo" ] || { echo "sudo: a password is required" >&2; exit 1; }
shift
echo "sudo $1" >> "$T/calls"
AS_ROOT=0 exec "$@"
FAKE
cat > "$T/bin/rsync" <<'FAKE'
#!/bin/bash
path=rsync
for a in "$@"; do case "$a" in --rsync-path=*) path="${a#*=}" ;; esac; done
echo "remote: $path" >> "$T/calls"
FAKE
printf '#!/bin/bash\nexit 0\n' > "$T/bin/flock"
printf '#!/bin/bash\n[ "$1" != ps ] || [ ! -e "$T/docker_denied" ] || exit 1\n[ "$1" != ps ] || echo "Up 1 minute"\n[ "$1" != inspect ] || echo true\n' > "$T/bin/docker"
chmod +x "$T"/bin/*
REPLICATION_ENABLED=true REPLICATION_ROLE=master REPLICATION_LOG="$T/sync.log" REPLICATION_SSH_USER=repl
quiet save_settings
echo "10.9.9.9|22|one|true|0|unknown" > "$REPLICATION_FILE"
printf "REPLICATION_ROLE='slave'\n" > "$SLAVE/settings.conf"
printf '#!/bin/bash\nreplication_apply() {\n:\n}\necho "apply as $(id -u)" >> "$T/calls"\n' > "$SLAVE/mtproxymax"; chmod +x "$SLAVE/mtproxymax"
quiet replication_generate_sync_script
sync_now() { : > "$T/calls"; : > "$T/sync.log"; PATH="$T/bin:$PATH" timeout 60 bash "$INSTALL_DIR/mtproxymax-sync.sh" >/dev/null 2>&1; }
repl_test() { PATH="$T/bin:$PATH" replication_test 2>&1; }
# The remote folder in these commands is $SLAVE; for "root only" it must not be writable
if [ "$(command id -u)" != 0 ]; then
    chmod 500 "$SLAVE"
    sync_now; rc=$?
    check "without sudo the sync fails" 1 "$rc"
    has "and tells what the SSH user needs" "the SSH user repl needs sudo without a password" "$(cat "$T/sync.log")"
    has "replication test finds it too" "a sync cannot work" "$(repl_test)"
    : > "$T/may_sudo"; echo 'x' > "$INSTALL_DIR/secrets_tags.conf"
    # The first sync saves the files of the slave, which needs a real folder
    chmod 700 "$SLAVE"; : > "$SLAVE/.replicated_files"; chmod 500 "$SLAVE"
    echo "10.9.9.9|22|one|true|0|error" > "$REPLICATION_FILE"
    sync_now; rc=$?
    check "with sudo it works" 0 "$rc"
    has "the slave reads its files with sudo" "sudo sh" "$(cat "$T/calls")"
    has "rsync gets sudo as well" 'echo sudo -n) rsync' "$(cat "$T/calls")"
    has "and the slave applies as root" "apply as 0" "$(cat "$T/calls")"
    has "replication test is content" "docker: Up 1 minute" "$(repl_test)"
    chmod 700 "$SLAVE"
    echo "10.9.9.9|22|one|true|0|unknown" > "$REPLICATION_FILE"
    sync_now; rc=$?
    check "in a folder given to that user only the apply step needs sudo, as before" "0 0" "$rc $(grep -c '^sudo sh' "$T/calls")"
    : > "$T/docker_denied"
    has "replication test does not stop when docker says nothing" "SSH OK" "$(set -eo pipefail; repl_test)"
    rm -f "$T/docker_denied"
fi
REPLICATION_SSH_USER=root; quiet save_settings; sync_now
check "for root nothing changes" "remote: rsync" "$(grep remote "$T/calls")"
check "a command for a slave keeps its quotes" "it's \$HOME" "$(REPLICATION_SSH_USER=repl INSTALL_DIR="$T"; sh -c "$(_slave_command "printf %s 'it'\\''s \$HOME'")")"
REPLICATION_ENABLED=false REPLICATION_ROLE=standalone; quiet save_settings; rm -f "$REPLICATION_FILE"

# ── The last WEB user (Tremote1, Tcli1) ──────────────────────
finish() {
    echo ""
    echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
    [ "$TESTS_FAILED" -eq 0 ]
    exit
}
if ! python3 -I -c 'import importlib.util; import tomli_w; assert importlib.util.find_spec("tomllib") or importlib.util.find_spec("tomli")' >/dev/null 2>&1; then
    echo "  (WEB part left out: Python with a TOML reader and tomli-w is required)"
    finish
fi

config="$CONFIG_DIR/config.toml" state="$CONFIG_DIR/.web-import.json"
ENGINE=up
is_proxy_running() { [ "$ENGINE" != stopped ]; }
proxy_state() { case "$ENGINE" in up) echo running ;; loop) echo restarting ;; *) echo stopped ;; esac; }
_engine_config_in_sync() { [ "$ENGINE" = up ]; }
get_docker_image() { echo engine:1; }
cat > "$T/engine.py" <<'PY'
import sys
from pathlib import Path
try:
    import tomllib
except ImportError:
    import tomli as tomllib
web = tomllib.loads(Path(sys.argv[1]).read_text(encoding="utf-8")).get("web", {})
if web.get("enabled") and not all(vhost.get("profiles") for vhost in web["vhosts"]):
    sys.exit("[telemt] healthcheck failed: config load failed: Config error: profiles must be non-empty")
if web.get("carrier") == "bogus":
    sys.exit("[telemt] healthcheck failed: config load failed: Config error: unknown carrier")
PY
docker() {
    local _a _file=""
    for _a in "$@"; do case "$_a" in /etc/telemt/*) _file="${CONFIG_DIR}/${_a##*/}" ;; esac; done
    case "$1" in
        exec) [ "$ENGINE" = up ] || { echo "Error response from daemon: container is not running" >&2; return 1; }
              python3 -I "$T/engine.py" "$_file" ;;
        run) echo "run" >> "$T/docker"; python3 -I "$T/engine.py" "$_file" ;;
        image) return 0 ;;
        kill) echo "reload" >> "$T/docker" ;;
        *) return 1 ;;
    esac
}
accepts() { if python3 -I "$T/engine.py" "$config" 2>/dev/null; then echo yes; else echo no; fi; }
edit() { # edit <python statements on c>
    python3 -I - "$config" "$1" <<'PY'
import sys
from pathlib import Path
import tomli_w
try:
    import tomllib
except ImportError:
    import tomli as tomllib
path = Path(sys.argv[1])
c = tomllib.loads(path.read_text(encoding="utf-8"))
exec(sys.argv[2])
path.write_text(tomli_w.dumps(c), encoding="utf-8")
PY
}
web() { OUT=$(set -eo pipefail; cli_main web "$@" 2>&1); RC=$?; }

printf 'alice|%s|1700000000|true|0|0|0|0||\n' "$K" > "$SECRETS_FILE"
load_secrets
quiet generate_telemt_config
quiet cli_main web prepare proxy.example.com 1.1.1.1 127.0.0.1 127.0.0.1 http://127.0.0.1:18081 webu
for d in "$CONFIG_DIR"/.web-prepare-*; do cat "$d/config.toml" > "$config"; rm -rf "$d"; done
quiet cli_main web import
cp "$config" "$T/one.toml"; cp "$state" "$T/one.json"

web remove webu
check "removing the last WEB user works" 0 "$RC"
has "and says that the endpoint is off" "the WEB endpoint is off" "$OUT"
check "the engine accepts the config" yes "$(accepts)"
check "the key is gone" 0 "$(grep -c '^webu' "$config")"
has "web status tells how to turn it on" "To turn it on: mtproxymax web add" "$(cli_main web status 2>&1)"
load_secrets; SECRETS_ENABLED[0]=false; quiet save_secrets; quiet reload_proxy_config
check "normal users can still be turned off" 0 "$(grep -c '^alice' "$config")"
SECRETS_ENABLED[0]=true; quiet save_secrets; quiet reload_proxy_config
web add webz
check "web add turns it on again" "0 enabled = true yes" "$RC $(sed -n '/^\[web\]/,/^$/p' "$config" | grep enabled) $(accepts)"

# The engine is asked before the live config changes, also when it is stopped
sum=$(cksum < "$config")
sed 's/^carrier = .*/carrier = "bogus"/' "$config" > "$T/bogus.toml"
cat "$T/bogus.toml" > "$config"; web setlimit webz ips 3
check "a change that the engine refuses is not saved" "1 0" "$RC $(grep -c '^\[access.user_max_unique_ips\]' "$config")"
ENGINE=stopped; web setlimit webz ips 3
check "also with a stopped engine" "1 0" "$RC $(grep -c '^\[access.user_max_unique_ips\]' "$config")"
sed -i 's/^carrier = .*/carrier = "https"/' "$config"
check "nothing else was changed" "$sum" "$(cksum < "$config")"

# While the engine is down
: > "$T/docker"; web add later
check "web add works while the proxy is stopped" "0 later|enabled" "$RC $(cli_main web users | head -n 1)"
has "and says when it counts" "The proxy does not run" "$OUT"
check "without a reload" 0 "$(grep -c reload "$T/docker")"
quiet cli_main web remove later; web remove webz
check "web remove as well" "0 yes" "$RC $(accepts)"

# What v1.5 left behind
broken() { cat "$T/one.toml" > "$config"; cat "$T/one.json" > "$state"; edit 'c["web"]["vhosts"][0]["profiles"] = []; del c["access"]["users"]["webu"]'; }
broken; ENGINE=loop
check "the config of v1.5 is refused by the engine" no "$(accepts)"
quiet generate_telemt_config
check "a start repairs it" "yes 1" "$(accepts) $(grep -c '^alice' "$config")"
broken; web add rescue
check "web add works during the crash loop" "0 yes" "$RC $(accepts)"
broken; ENGINE=up; quiet _publish_users_if_changed
check "the regular check repairs it after an update" yes "$(accepts)"
: > "$T/docker"; quiet _publish_users_if_changed
check "and then leaves it alone" 0 "$(grep -c reload "$T/docker")"

# Archives
if command -v flock >/dev/null 2>&1; then
    _host_tuning() { :; }; apply_firewall_rules() { :; }
    broken; quiet migrate_export "$T/broken.tgz"
    cat "$T/one.toml" > "$config"
    quiet _restore_archived_web "$T/broken.tgz" restore true; rc=$?
    check "a broken archive of v1.5 is restored in a working form" "0 yes" "$rc $(accepts)"
    cat "$T/bogus.toml" > "$config"; quiet migrate_export "$T/bogus.tgz"
    cat "$T/one.toml" > "$config"
    out=$(_restore_archived_web "$T/bogus.tgz" restore true 2>&1); rc=$?
    check "an archive that the engine refuses changes nothing" 1 "$rc"
    has "and the reason is shown" "unknown carrier" "$out"
    check "the live config is the old one" "$(cksum < "$T/one.toml")" "$(cksum < "$config")"
    check "no temporary file is left" "" "$(find "$CONFIG_DIR" -name '.web-candidate.*')"
fi

# Two domains
cat "$T/one.toml" > "$config"; rm -f "$state"
edit 'c["web"]["vhosts"].append({**c["web"]["vhosts"][0], "host": "two.example.com", "profiles": [{"user": "second", "secret_mode": "dd"}]}); c["access"]["users"]["second"] = "ab" * 16'
quiet cli_main web import
sum=$(cksum < "$config"); web remove second
check "the last user of one of two domains stays" "1 $sum" "$RC $(cksum < "$config")"
has "with the reason" "last WEB user of two.example.com" "$OUT"
web add third two.example.com; web remove second
check "with another user there it can go" "0 yes" "$RC $(accepts)"
edit 'c["web"]["vhosts"][1]["profiles"] = []; del c["access"]["users"]["third"]'
quiet generate_telemt_config
check "a domain that v1.5 left empty does not stop the other one" "yes webu|enabled" "$(accepts) $(cli_main web users)"
web add fourth two.example.com
check "web add brings that domain back" "0 yes" "$RC $(accepts)"
has "with its settings" "server=two.example.com" "$(cli_main web link fourth)"
finish
