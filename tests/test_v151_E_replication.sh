#!/bin/bash
# Replication: a slave gets the users of its master and applies them without a restart. Its
# own files, and the users of a promoted server, stay untouched.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_ROOT=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$TEST_ROOT"' EXIT
export INSTALL_DIR="$TEST_ROOT/server" CONFIG_DIR="$TEST_ROOT/server/mtproxy"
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
has() { if grep -c -- "$1" "$2" >/dev/null 2>&1; then echo yes; else echo no; fi; }
there() { if [ -e "$1" ]; then echo yes; else echo no; fi; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }
key() { printf '%032x' "$1"; }

check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
proxy_state() { echo stopped; }
restart_proxy_container() { return 0; }
flush_traffic_to_disk() { :; }
speed_limit_apply() { :; }
get_public_ip() { echo 203.0.113.1; }
sync_domain_cert_len() { :; }

echo "Replication"

# ── The generated sync script, with a fake ssh and rsync ─────
SLAVE="$TEST_ROOT/slave"
BIN="$TEST_ROOT/bin"
mkdir -p "$SLAVE/portal" "$BIN"
export SLAVE MASTER="$INSTALL_DIR" CALLS="$TEST_ROOT/calls"
cat > "$BIN/ssh" <<'FAKE'
#!/bin/bash
cmd="${*: -1}"
cmd="${cmd//$MASTER/$SLAVE}"
cmd="${cmd//\/usr\/local\/bin\/mtproxymax/false}"
cmd="${cmd//docker inspect/container_state}"
cmd="${cmd//docker/false}"
exec bash -c "$cmd"
FAKE
cat > "$BIN/rsync" <<'FAKE'
#!/bin/bash
# Copies what the filters let through: the first match decides, like the real one
filters=()
for a in "$@"; do
    case "$a" in --include=* | --exclude=*) filters+=("$a") ;; --delete*) echo "rsync --delete" >> "$CALLS" ;; esac
done
cd "$MASTER" || exit 1
for f in $(find . -type f | sed 's|^\./||'); do
    for rule in "${filters[@]}"; do
        pattern="${rule#*=}"
        case "$pattern" in
            /*) [ "$f" = "${pattern#/}" ] || continue ;;
            */*) [[ "$f" == $pattern ]] || continue ;;
            *) [[ "$f" == $pattern || "${f##*/}" == $pattern || "$f" == $pattern/* ]] || continue ;;
        esac
        case "$rule" in --exclude=*) continue 2 ;; esac
        break
    done
    cmp -s "$f" "$SLAVE/$f" && continue
    mkdir -p "$SLAVE/$(dirname "$f")"
    cp "$f" "$SLAVE/$f" && echo "<fcsT...... $f"
done
FAKE
printf '#!/bin/bash\nexit 0\n' > "$BIN/flock"
printf '#!/bin/bash\nshift\nexec "$@"\n' > "$BIN/sudo"
# The proxy of the slave runs
printf '#!/bin/bash\necho true\n' > "$BIN/container_state"
# The mtproxymax command of the slave
cat > "$INSTALL_DIR/mtproxymax" <<'FAKE'
#!/bin/bash
replication_apply() {
    :
}
printf '%s\n' "$*" >> "$CALLS"
[ ! -e "$SLAVE/broken" ] || { echo "[x] engine error"; exit 1; }
echo "Applied without a restart"
FAKE
chmod +x "$BIN"/* "$INSTALL_DIR/mtproxymax"

REPLICATION_ENABLED=true
REPLICATION_ROLE=master
REPLICATION_LOG="$TEST_ROOT/sync.log"
quiet save_settings
echo "a|$(key 1)|1|true|0|0|0|0||" > "$INSTALL_DIR/secrets.conf"
echo "tag" > "$INSTALL_DIR/secrets_tags.conf"
echo "master log" > "$INSTALL_DIR/audit.log"
echo "master admins" > "$INSTALL_DIR/admins.conf"
echo "{}" > "$CONFIG_DIR/.web-import.json"
printf '%s\n' "10.9.9.9|22|one|true|0|unknown" > "$INSTALL_DIR/replication.conf"
printf "REPLICATION_ROLE='slave'\n" > "$SLAVE/settings.conf"
echo "slave admins" > "$SLAVE/admins.conf"
echo "slave voucher" > "$SLAVE/vouchers.conf"
echo "page" > "$SLAVE/portal/page"
quiet replication_generate_sync_script
sync_now() { : > "$CALLS"; : > "$REPLICATION_LOG"; PATH="$BIN:$PATH" timeout 60 bash "$INSTALL_DIR/mtproxymax-sync.sh" >/dev/null 2>&1; }

sync_now
check "the first sync works" 0 "$?"
check "users arrive on the slave" yes "$(has '^a|' "$SLAVE/secrets.conf")"
check "the slave applies them itself" yes "$(has '^replication apply .*secrets.conf' "$CALLS")"
check "it is not restarted" no "$(has '^restart' "$CALLS")"
check "rsync deletes nothing" no "$(has 'delete' "$CALLS")"
check "admins of the slave stay" "slave admins" "$(cat "$SLAVE/admins.conf")"
check "vouchers that only the slave has stay" yes "$(there "$SLAVE/vouchers.conf")"
check "portal pages of the slave stay" yes "$(there "$SLAVE/portal/page")"
check "the audit log is not copied" no "$(there "$SLAVE/audit.log")"
check "the WEB import record is not copied" no "$(there "$SLAVE/mtproxy/.web-import.json")"
check "the old files of the slave are saved once" 1 "$(find "$SLAVE/backups" -name 'mtproxymax-before-replication-*' | wc -l | tr -d ' ')"

echo "another line" >> "$INSTALL_DIR/audit.log"
sync_now
check "a new audit log line does not touch the slave" "" "$(cat "$CALLS")"

echo "secrets_tags.conf" > "$SLAVE/.replicated_files"
rm -f "$INSTALL_DIR/secrets_tags.conf"
sync_now
check "the slave is told about a file that is gone" yes "$(has "^replication apply .* secrets_tags.conf $" "$CALLS")"
check "but not about its own files" no "$(has 'vouchers.conf' "$CALLS")"

echo "b|$(key 2)|1|true|0|0|0|0||" >> "$INSTALL_DIR/secrets.conf"
: > "$SLAVE/broken"
sync_now
check "a slave that cannot apply the files is an error" 1 "$?"
check "and the status shows it" yes "$(has '|error$' "$INSTALL_DIR/replication.conf")"
rm -f "$SLAVE/broken"
sync_now
check "it is applied again, although nothing changed" yes "$(has '^replication apply .*secrets.conf' "$CALLS")"
check "and is fine then" yes "$(has '|ok$' "$INSTALL_DIR/replication.conf")"

# An older version on the slave knows only "restart"
REPLICATION_EXCLUDE="$REPLICATION_EXCLUDE,mtproxymax"
quiet save_settings
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "$CALLS"\n' > "$SLAVE/mtproxymax"
echo "c|$(key 3)|1|true|0|0|0|0||" >> "$INSTALL_DIR/secrets.conf"
sync_now
check "a slave with an older script is restarted" restart "$(cat "$CALLS")"

printf "REPLICATION_ROLE='master'\n" > "$SLAVE/settings.conf"
echo "own|$(key 5)|1|true|0|0|0|0||" > "$SLAVE/secrets.conf"
sync_now
check "a promoted server refuses the old master" 1 "$?"
check "and keeps its users" yes "$(has '^own|' "$SLAVE/secrets.conf")"

# ── On the slave ─────────────────────────────────────────────
REPLICATION_ROLE=slave
quiet save_settings
echo "a|$(key 1)|1|true|0|0|0|0||" > "$SECRETS_FILE"
load_secrets
quiet secret_add local "" true
check "a slave refuses a new user" 1 "$?"
check "and does not save it" no "$(has '^local|' "$SECRETS_FILE")"

done_=""
proxy_state() { echo running; }
reload_proxy_config() { done_+="reload "; generate_telemt_config; }
restart_proxy_container() { done_+="restart "; }
run_proxy_container() { done_+="start "; }
apply_host_state() { done_+="host "; }
_engine_restart_pending() { [ "$pending" = true ]; }
docker() { case "$*" in *Config.Image*) echo "$image" ;; *) return 1 ;; esac; }
image=$(get_docker_image) pending=false
apply() { done_=""; replication_apply "$@" >/dev/null 2>&1; }

echo "b|$(key 2)|1|false|0|0|0|0||" >> "$SECRETS_FILE"
apply "secrets.conf" "secrets.conf upstreams.conf" ""
check "a user change is hot reloaded" "reload " "$done_"
check "a disabled user is not in the engine config" no "$(has "$(key 2)" "$CONFIG_DIR/config.toml")"
apply "mtproxymax" "mtproxymax secrets.conf" ""
check "a new script with the same engine does not restart it" "reload host " "$done_"
image=old:1
apply "mtproxymax" "mtproxymax secrets.conf" ""
check "a new engine version restarts it" "restart " "$done_"
image=$(get_docker_image) pending=true
apply "upstreams.conf" "secrets.conf upstreams.conf" ""
check "changed upstreams restart it" "restart " "$done_"
pending=false

echo x > "$INSTALL_DIR/pools.conf"; echo x > "$INSTALL_DIR/vouchers.conf"
apply "" "secrets.conf pools.conf" ""
apply "" "secrets.conf" "pools.conf vouchers.conf settings.conf"
check "a file that the master deleted is deleted" no "$(there "$INSTALL_DIR/pools.conf")"
check "a file that never came from the master stays" yes "$(there "$INSTALL_DIR/vouchers.conf")"
check "settings of the slave stay" yes "$(there "$SETTINGS_FILE")"

echo "{}" > "$CONFIG_DIR/.web-import.json"
apply "secrets.conf" "secrets.conf" ""
check "a WEB import record of the master is put aside" no "$(there "$CONFIG_DIR/.web-import.json")"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
