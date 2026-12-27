#!/bin/bash
# What the last audit found: a container start that fails once, a setting changed during a
# restart, icons in the health answer of the bot, hints after a restore, cloud targets.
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

echo "=== a container start that fails once ==="
# The whole recovery part of the script, with a Docker that fails $1 times
launch() (
    echo "$1" > "$T/fail"; : > "$T/calls"
    sleep() { :; }
    systemctl() { echo "systemctl $*" >> "$T/calls"; }
    docker() {
        case "$1" in
            run)
                echo run >> "$T/calls"
                local _n; _n=$(cat "$T/fail")
                [ "$_n" -gt 0 ] || { touch "$T/up"; return 0; }
                echo $((_n - 1)) > "$T/fail"
                echo "docker: Error response from daemon: Message recipient disconnected from message bus" >&2
                return 125 ;;
            rm) rm -f "$T/up" ;;
        esac
    }
    is_proxy_running() { [ -f "$T/up" ]; }
    get_docker_image() { echo image; }
    _wait_proxy_healthy() { return 0; }
    apply_host_state() { :; }
    _forget_future_change() { :; }
    log_info() { :; }; log_warn() { :; }; log_success() { :; }; log_error() { :; }
    _start() {
        local _ports=443
        eval "$(awk '/^    local _docker_args=\(/ { on = 1 } on { print } on && /^        }$/ { exit }' "$SCRIPT")"
    }
    rm -f "$T/up"
    _start; echo "rc=$? up=$([ -f "$T/up" ] && echo yes)"
)
check "the second try works" "rc=0 up=yes" "$(launch 1 2>/dev/null)"
check "nothing else on the server was restarted" "run run" "$(echo $(cat "$T/calls"))"
check "the recovery is still there" "rc=0 up=yes" "$(launch 2 2>/dev/null)"
has "Docker is restarted only then" "systemctl restart docker" "$(cat "$T/calls")"
has "and SSH logins are not left waiting" "restart dbus systemctl try-restart systemd-logind" "$(echo $(cat "$T/calls"))"

echo "=== a setting changed while another command restarts ==="
(
    save_settings() { :; }
    # Running at the first look, stopped by the other restart at the next
    is_proxy_running() { local _n; _n=$(($(cat "$T/looks") + 1)); echo "$_n" > "$T/looks"; [ -f "$T/back" ] || [ "$_n" = "$1" ]; }
    _wait_for_other_restart() { echo waited >> "$T/wait"; touch "$T/back"; }
    generate_telemt_config() { echo generated >> "$T/wait"; }
    restart_proxy_container() { echo restarted >> "$T/wait"; }
    load_secrets() { :; }
    echo 0 > "$T/looks"; rm -f "$T/back"; : > "$T/wait"
    out=$(apply_engine_settings --restart done 2>&1)
    case "$out" in *"not running"*) echo late ;; *) echo ok ;; esac > "$T/res"
)
check "it waits and is applied" "ok waited generated restarted" "$(echo $(cat "$T/res" "$T/wait"))"

echo "=== bot: icons and the note about a closed port ==="
eval "$(awk '/^_tg_kv_lines\(\) \{/ { on = 1 } on { print } on && /^}/ { exit }' "$SCRIPT")"
_esc() { printf '%s' "$1"; }
out=$(printf '%s\n' "  Container:  Running" \
    "[!] Port 443 is closed and the WEB endpoint is off: normal links do not work" \
    "  To open the port, run: mtproxymax web open-port" "[✗] Config: broken" | _tg_kv_lines)
has "a good line" "✅ *Container*: Running" "$out"
has "a warning" "⚠️ *Port 443 is closed" "$out"
has "what to do about it" "⚠️ *To open the port, run*" "$out"
has "an error" "❌ *Config*" "$out"
PROXY_PORT=443
note() ( _normal_port_closed() { [ "$1" != open ]; }; _no_link_works() { return "$NOLINK"; }; load_settings() { :; }; cli_main _internal-port-note 2>/dev/null )
NOLINK=0; has "no link works" "the WEB endpoint is off, so no link works" "$(note)"
NOLINK=1; has "only WEB links work" "has only a WEB endpoint" "$(note)"

echo "=== cloud targets ==="
for t in myremote:backups "my remote:a/b=c,d" s3://bucket/path /mnt/backup remote:; do
    check "target '$t' is fine" 0 "$(_cloud_path_ok "$t"; echo $?)"
done
for t in ':sftp,ssh="touch /x":/' 'myremote,ssh="touch /x":/' "--config=/x" "-v" ""; do
    check "target '$t' is refused" 1 "$(_cloud_path_ok "$t"; echo $?)"
done
rclone() { echo "$*" >> "$T/rclone"; }
log_info() { :; }
quiet backup_cloud_toggle rclone 'x,ssh="touch /x":/'
check "refused when it is set" 1 "$?"
printf 'enabled=true\nmode=rclone\ntarget=:sftp,ssh="touch /x":/\n' > "$CLOUD_BACKUP_FILE"
load_cloud_backup_config
quiet _backup_cloud_upload "$SCRIPT"
check "refused when it came with an archive" "1 no" "$? $([ -e "$T/rclone" ] && echo yes || echo no)"
quiet backup_cloud_toggle rclone myremote:backups; load_cloud_backup_config
quiet _backup_cloud_upload "$SCRIPT"
check "a normal one is used" "0 yes" "$? $([ -e "$T/rclone" ] && echo yes || echo no)"

echo ""
[ "$TESTS_FAILED" -eq 0 ] && echo "All checks passed" || echo "${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
