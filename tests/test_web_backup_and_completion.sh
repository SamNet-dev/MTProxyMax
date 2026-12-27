#!/bin/bash
# Regression tests for WEB state preservation in backup/migrate and web bash completion.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ] || \
   { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]:-0}" -lt 2 ]; }; then
    echo "SKIP: bash 4.2+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

TEST_TMPDIR=$(mktemp -d)
INSTALL_DIR="$TEST_TMPDIR/install"
mkdir -p "$INSTALL_DIR"

MTPROXYMAX_SOURCE_ONLY=true source "$(dirname "$0")/../mtproxymax.sh"
set +e
trap 'rm -rf "$TEST_TMPDIR"' EXIT

# Redirect all mutable state paths into the temp harness.
INSTALL_DIR="$TEST_TMPDIR/install"
CONFIG_DIR="$TEST_TMPDIR/custom_config"
SETTINGS_FILE="${INSTALL_DIR}/settings.conf"
SECRETS_FILE="${INSTALL_DIR}/secrets.conf"
STATS_DIR="${INSTALL_DIR}/relay_stats"
BACKUP_DIR="${INSTALL_DIR}/backups"
SSL_DIR="${INSTALL_DIR}/ssl"
FLEET_DATA_DIR="${INSTALL_DIR}/fleet_data"
MIGRATION_FILES=("$SETTINGS_FILE" "$SECRETS_FILE")

mkdir -p "$INSTALL_DIR" "$CONFIG_DIR" "$BACKUP_DIR"

# Stub host/runtime dependencies.
check_root() { :; }
load_settings() { :; }
load_secrets() { :; }
is_proxy_running() { return 1; }
reload_proxy_config() { :; }
restart_proxy_container() { :; }
backup_cloud_push() { :; }
log_info() { :; }
log_success() { :; }

TESTS_RUN=0
TESTS_FAILED=0

assert_ok() {
    local name="$1" rc="$2"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$rc" -eq 0 ]; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (rc=%s)\n' "$name" "$rc"
    fi
}

assert_eq() {
    local name="$1" want="$2" got="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$want" = "$got" ]; then
        printf '  PASS  %s\n' "$name"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL  %s (want=%q got=%q)\n' "$name" "$want" "$got"
    fi
}

assert_contains() {
    local name="$1" haystack="$2" needle="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    case " $haystack " in
        *" $needle "*)
            printf '  PASS  %s\n' "$name"
            ;;
        *)
            TESTS_FAILED=$((TESTS_FAILED + 1))
            printf '  FAIL  %s (missing %q in %q)\n' "$name" "$needle" "$haystack"
            ;;
    esac
}

echo "WEB backup, migration, and completion tests"

printf 'PORT=443\nDOMAIN="example.com"\n' > "$SETTINGS_FILE"
printf 'alice|0123456789abcdef0123456789abcdef|0|true|\n' > "$SECRETS_FILE"

# ── Test 1: Native-only backup omits web_state ──
native_backup=$(create_backup | tail -n 1)
assert_ok "native create_backup succeeds" "$([ -f "$native_backup" ] && echo 0 || echo 1)"
native_tar_list=$(tar tzf "$native_backup" 2>/dev/null)
case "$native_tar_list" in
    *web_state*) native_has_web=1 ;;
    *) native_has_web=0 ;;
esac
assert_ok "native backup omits web_state directory" "$native_has_web"

native_export="$TEST_TMPDIR/native.tar.gz"
migrate_export "$native_export" >/dev/null
assert_ok "native export succeeds" "$?"
native_export_list=$(tar tzf "$native_export")
[[ "$native_export_list" != *web_state* ]]
assert_ok "native export omits WEB files" "$?"

cp "$SETTINGS_FILE" "$TEST_TMPDIR/native-settings.conf"
printf '# modified\n' > "$SETTINGS_FILE"
printf 'y\n' | restore_backup "$native_backup" >/dev/null &&
    cmp -s "$SETTINGS_FILE" "$TEST_TMPDIR/native-settings.conf"
assert_ok "native restore still restores an ordinary archive" "$?"
printf '# modified again\n' > "$SETTINGS_FILE"
migrate_import "$native_export" >/dev/null &&
    cmp -s "$SETTINGS_FILE" "$TEST_TMPDIR/native-settings.conf"
assert_ok "native import still restores an ordinary archive" "$?"

# WEB backup uses the real TOML/JSON validator; native and completion tests need no Python.
if command -v flock >/dev/null 2>&1 &&
   python3 -I -c 'import importlib.util as u; assert u.find_spec("tomllib") or u.find_spec("tomli")' >/dev/null 2>&1; then
# ── Test 2: WEB backup captures and restores .web-import.json + config.toml ──
python3 -I - "$CONFIG_DIR" <<'PY'
import json
import sys
from pathlib import Path

directory = Path(sys.argv[1])
baseline = """[access.users]
alice = "0123456789abcdef0123456789abcdef"
"""
imported = baseline + """webuser = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

[[server.listeners]]
ip = "127.0.0.1"
port = 18080
transport = "web"

[web]
enabled = true
carrier = "https"

[[web.vhosts]]
host = "proxy.example.com"
base_path = "telegram/web"

[[web.vhosts.profiles]]
user = "webuser"
secret_mode = "dd"
"""
(directory / ".web-import.json").write_text(json.dumps({
    "version": 1,
    "config": imported,
    "baseline": baseline,
}), encoding="utf-8")
(directory / "config.toml").write_text(
    imported.replace("a" * 32, "b" * 32) + "\n[access.user_enabled]\nwebuser = false\n",
    encoding="utf-8",
)
PY
chmod 600 "${CONFIG_DIR}/.web-import.json"
chmod 640 "${CONFIG_DIR}/config.toml"

orig_import_json=$(cat "${CONFIG_DIR}/.web-import.json")
orig_config_toml=$(cat "${CONFIG_DIR}/config.toml")
orig_inode=$(stat -c '%i' "${CONFIG_DIR}/config.toml" 2>/dev/null || echo "")

web_backup=$(create_backup | tail -n 1)
assert_ok "web create_backup creates unique archive without overwriting native backup" "$([ -f "$web_backup" ] && [ "$web_backup" != "$native_backup" ] && echo 0 || echo 1)"
assert_ok "web_state staging dir cleaned up after backup" "$([ ! -e "${INSTALL_DIR}/web_state" ] && echo 0 || echo 1)"

web_tar_list=$(tar tzf "$web_backup" 2>/dev/null)
case "$web_tar_list" in
    *"web_state/.web-import.json"*) has_meta=0 ;;
    *) has_meta=1 ;;
esac
case "$web_tar_list" in
    *"web_state/config.toml"*) has_toml=0 ;;
    *) has_toml=1 ;;
esac
assert_ok "web backup archives .web-import.json" "$has_meta"
assert_ok "web backup archives config.toml" "$has_toml"

printf '{"corrupted":true}\n' > "${CONFIG_DIR}/.web-import.json"
printf '# overwritten\n' > "${CONFIG_DIR}/config.toml"

printf 'y\n' | restore_backup "$web_backup" >/dev/null
assert_ok "restore_backup cleans up web_state staging dir" "$([ ! -e "${INSTALL_DIR}/web_state" ] && echo 0 || echo 1)"
assert_eq "restore_backup restores .web-import.json" "$orig_import_json" "$(cat "${CONFIG_DIR}/.web-import.json")"
assert_eq "restore_backup restores config.toml" "$orig_config_toml" "$(cat "${CONFIG_DIR}/config.toml")"

if [ -n "$orig_inode" ]; then
    restored_inode=$(stat -c '%i' "${CONFIG_DIR}/config.toml" 2>/dev/null || echo "")
    assert_eq "restore_backup preserves existing config.toml inode" "$orig_inode" "$restored_inode"
fi

case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *)
        import_mode=$(stat -c '%a' "${CONFIG_DIR}/.web-import.json" 2>/dev/null || echo "")
        assert_eq "restore_backup enforces 0600 on .web-import.json" "600" "$import_mode"
        ;;
esac

# ── Test 3: migrate_export and migrate_import preserve WEB state ──
migrate_archive="${TEST_TMPDIR}/migrate-web.tar.gz"
# The regular reach check of the old server; the new one has not said yes to it
printf "REACH_CONSENT='true'\nREACH_WATCH_HOURS='3'\n" >> "$SETTINGS_FILE"
mkdir -p "$STATS_DIR" && echo old > "$STATS_DIR/.reach_state"
migrate_export "$migrate_archive" >/dev/null
assert_ok "migrate_export succeeds" "$([ -f "$migrate_archive" ] && echo 0 || echo 1)"

migrate_list=$(tar tzf "$migrate_archive" 2>/dev/null)
case "$migrate_list" in
    *"web_state/.web-import.json"*) mig_has_meta=0 ;;
    *) mig_has_meta=1 ;;
esac
case "$migrate_list" in
    *"web_state/config.toml"*) mig_has_toml=0 ;;
    *) mig_has_toml=1 ;;
esac
assert_ok "migrate_export archives .web-import.json" "$mig_has_meta"
assert_ok "migrate_export archives config.toml" "$mig_has_toml"

printf '{"wiped":true}\n' > "${CONFIG_DIR}/.web-import.json"
printf '# wiped\n' > "${CONFIG_DIR}/config.toml"
pre_mig_inode=$(stat -c '%i' "${CONFIG_DIR}/config.toml" 2>/dev/null || echo "")

sed -i.bak "s/^REACH_CONSENT=.*/REACH_CONSENT='false'/; s/^REACH_WATCH_HOURS=.*/REACH_WATCH_HOURS='0'/" "$SETTINGS_FILE"
rm -f "$STATS_DIR/.reach_state"
log_info() { printf '%s\n' "$1"; }
printf 'y\n' | restore_backup "$migrate_archive" > "$TEST_TMPDIR/restore.out"
assert_eq "restore_backup without a yes leaves the reach check off" "REACH_CONSENT='false' REACH_WATCH_HOURS='0' " \
    "$(grep '^REACH_' "$SETTINGS_FILE" | tr '\n' ' ')"
rm -f "$STATS_DIR/.reach_state"
migrate_import "$migrate_archive" > "$TEST_TMPDIR/import.out"
log_info() { :; }
assert_eq "migrate_import does so too" "REACH_CONSENT='false' REACH_WATCH_HOURS='0' " \
    "$(grep '^REACH_' "$SETTINGS_FILE" | tr '\n' ' ')"
assert_eq "both name the command once" "1 1" \
    "$(grep -c 'reach watch on 3' "$TEST_TMPDIR/restore.out") $(grep -c 'reach watch on 3' "$TEST_TMPDIR/import.out")"
assert_eq "migrate_import leaves the reach results behind" no "$([ -e "$STATS_DIR/.reach_state" ] && echo yes || echo no)"
assert_eq "migrate_import restores .web-import.json" "$orig_import_json" "$(cat "${CONFIG_DIR}/.web-import.json")"
assert_eq "migrate_import restores config.toml" "$orig_config_toml" "$(cat "${CONFIG_DIR}/config.toml")"

if [ -n "$pre_mig_inode" ]; then
    post_mig_inode=$(stat -c '%i' "${CONFIG_DIR}/config.toml" 2>/dev/null || echo "")
    assert_eq "migrate_import preserves existing config.toml inode" "$pre_mig_inode" "$post_mig_inode"
fi

# Exercise the common snapshot path, archive integrity metadata, and failure handling.
inspect_dir="$TEST_TMPDIR/inspect"
mkdir "$inspect_dir"
tar xzf "$web_backup" -C "$inspect_dir"
assert_eq "WEB archive format version" 1 "$(cat "$inspect_dir/web_state/VERSION")"
(cd "$inspect_dir" && sha256sum -c web_state/SHA256SUMS >/dev/null)
assert_ok "WEB checksums include the captured configuration and secrets" "$?"
assert_eq "archive retains live rotated key and disabled state" "$orig_config_toml" \
    "$(cat "$inspect_dir/web_state/config.toml")"


printf '# current settings\n' > "$SETTINGS_FILE"
printf '\n# current Telemt state\n' >> "$CONFIG_DIR/config.toml"
cp "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/current.toml"
cp "$CONFIG_DIR/.web-import.json" "$TEST_TMPDIR/current.json"
cp "$SECRETS_FILE" "$TEST_TMPDIR/current-secrets.conf"
printf '\n# changed after checksum\n' >> "$inspect_dir/web_state/config.toml"
tampered="$TEST_TMPDIR/tampered.tar.gz"
tar czf "$tampered" -C "$inspect_dir" .

result=$(printf 'y\n' | restore_backup "$tampered" 2>&1)
[ "$?" -ne 0 ] && [[ "$result" == *'checksum mismatch'* ]]
assert_ok "restore rejects a tampered WEB member" "$?"
result=$(migrate_import "$tampered" 2>&1)
[ "$?" -ne 0 ] && [[ "$result" == *'checksum mismatch'* ]]
assert_ok "migration rejects a tampered WEB member" "$?"
cmp -s "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/current.toml" &&
    cmp -s "$CONFIG_DIR/.web-import.json" "$TEST_TMPDIR/current.json" &&
    [ "$(cat "$SETTINGS_FILE")" = '# current settings' ]
assert_ok "checksum failure leaves current files untouched" "$?"

result=$(migrate_import "$native_export" 2>&1)
[ "$?" -ne 0 ] && [[ "$result" == *'no WEB state'* ]]
assert_ok "legacy native import cannot overwrite a managed WEB target" "$?"
printf 'y\n' | restore_backup "$native_backup" >/dev/null 2>&1
[ "$?" -ne 0 ] && cmp -s "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/current.toml"
assert_ok "legacy native restore preserves managed WEB target" "$?"

rm -- "$inspect_dir/web_state/SHA256SUMS"
tar czf "$TEST_TMPDIR/no-manifest.tar.gz" -C "$inspect_dir" .
result=$(migrate_import "$TEST_TMPDIR/no-manifest.tar.gz" 2>&1)
[ "$?" -ne 0 ] && [[ "$result" == *'predates checksum support'* ]]
assert_ok "WEB migration rejects a missing manifest" "$?"

(
    cat() {
        case "$1" in
            */archive/web_state/config.toml) return 1 ;;
        esac
        command cat "$@"
    }
    printf 'y\n' | restore_backup "$web_backup" >/dev/null 2>&1
    [ "$?" -ne 0 ] &&
        cmp -s "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/current.toml" &&
        cmp -s "$CONFIG_DIR/.web-import.json" "$TEST_TMPDIR/current.json" &&
        cmp -s "$SECRETS_FILE" "$TEST_TMPDIR/current-secrets.conf" &&
        [ "$(cat "$SETTINGS_FILE")" = '# current settings' ]
)
assert_ok "write failure restores previous TOML, snapshot, secrets and settings" "$?"

(
    is_proxy_running() { return 0; }
    _engine_config_in_sync() { return 0; }
    restart_proxy_container() {
        _lock_config_for_publish || return 1
        if [ ! -f "$TEST_TMPDIR/first-start" ]; then
            touch "$TEST_TMPDIR/first-start"
            return 1
        fi
        [ "${1:-}" = --keep-primary-config ] &&
            cmp -s "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/current.toml" &&
            touch "$TEST_TMPDIR/rollback-started"
    }
    migrate_import "$migrate_archive" >/dev/null 2>&1
    [ "$?" -ne 0 ] && [ -f "$TEST_TMPDIR/rollback-started" ] &&
        cmp -s "$CONFIG_DIR/.web-import.json" "$TEST_TMPDIR/current.json" &&
        [ "$(cat "$SETTINGS_FILE")" = '# current settings' ]
)
assert_ok "failed activation restores files and restarts the previous service" "$?"

(
    unset -f is_proxy_running
    is_proxy_running() { return 1; }
    CONFIG_DIR="$TEST_TMPDIR/fresh-config"
    mkdir "$CONFIG_DIR"
    reload_proxy_config() { return 1; }
    migrate_import "$migrate_archive" >/dev/null 2>&1
    [ "$?" -ne 0 ] && [ ! -e "$CONFIG_DIR/config.toml" ] &&
        [ ! -e "$CONFIG_DIR/.web-import.json" ] &&
        [ "$(cat "$SETTINGS_FILE")" = '# current settings' ]
)
assert_ok "failed migration restores originally absent WEB files" "$?"

if command -v openssl >/dev/null 2>&1; then
    openssl enc -aes-256-cbc -salt -pbkdf2 -iter 100000 \
        -in "$tampered" -out "$tampered.enc" -pass pass:archive-test-password
    result=$(printf 'archive-test-password\n' | backup_restore_encrypted "$tampered.enc" 2>&1)
    [ "$?" -ne 0 ] && [[ "$result" == *'checksum mismatch'* ]]
    assert_ok "encrypted restore propagates WEB checksum failure" "$?"
fi

(
    cp() {
        case "$1" in
            "$SECRETS_FILE"|"$CONFIG_DIR/.web-import.json"|"$CONFIG_DIR/config.toml")
                (
                    exec 9>>"$CONFIG_DIR/.config.lock" || exit 2
                    flock -n 9
                )
                [ "$?" -eq 1 ] || return 1
                ;;
        esac
        command cp "$@"
    }
    migrate_export "$TEST_TMPDIR/locked.tar.gz" >/dev/null
)
assert_ok "WEB files and native secrets are copied while holding the same lock" "$?"

cp "$migrate_archive" "$TEST_TMPDIR/original.tar.gz"
backup_list=$(ls -1a "$BACKUP_DIR")
(
    tar() { printf 'partial' > "$2"; return 1; }
    create_backup >/dev/null 2>&1
    [ "$?" -ne 0 ] || exit 1
    migrate_export "$migrate_archive" >/dev/null 2>&1
    [ "$?" -ne 0 ]
)
assert_ok "failed tar is reported by backup and export" "$?"
assert_eq "failed backup leaves no partial archive" "$backup_list" "$(ls -1a "$BACKUP_DIR")"
cmp -s "$migrate_archive" "$TEST_TMPDIR/original.tar.gz"
assert_ok "failed export preserves the previous archive" "$?"

cp "$CONFIG_DIR/config.toml" "$TEST_TMPDIR/live.toml"
printf 'invalid TOML\n' > "$CONFIG_DIR/config.toml"
! migrate_export "$TEST_TMPDIR/invalid.tar.gz" >/dev/null 2>&1 &&
    [ ! -e "$TEST_TMPDIR/invalid.tar.gz" ]
assert_ok "invalid live TOML fails before publication" "$?"
rm "$CONFIG_DIR/config.toml"
! create_backup >/dev/null 2>&1 && ! migrate_export "$TEST_TMPDIR/incomplete.tar.gz" >/dev/null 2>&1 &&
    [ ! -e "$TEST_TMPDIR/incomplete.tar.gz" ]
assert_ok "backup and export refuse an incomplete WEB pair" "$?"
mv "$TEST_TMPDIR/live.toml" "$CONFIG_DIR/config.toml"

(
    _lock_fd() { return 1; }
    ! migrate_export "$TEST_TMPDIR/busy.tar.gz" >/dev/null 2>&1 &&
        [ ! -e "$TEST_TMPDIR/busy.tar.gz" ]
)
assert_ok "export fails before publication if the config lock is busy" "$?"

if command -v openssl >/dev/null 2>&1; then
    (
        date() { printf '20261210-120000\n'; }
        BACKUP_DIR="$TEST_TMPDIR/encrypted"
        mkdir "$BACKUP_DIR" || exit 1
        old_plain="$BACKUP_DIR/mtproxymax-20261210-120000.tar.gz"
        cp "$web_backup" "$old_plain" || exit 1
        printf 'archive-test-password\narchive-test-password\n' | backup_create_encrypted >/dev/null || exit 1
        cmp -s "$web_backup" "$old_plain" || exit 1
        openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
            -in "$old_plain.enc" -out "$BACKUP_DIR/decrypted.tar.gz" \
            -pass pass:archive-test-password || exit 1
        tar xzf "$BACKUP_DIR/decrypted.tar.gz" -O ./web_state/config.toml |
            cmp -s - "$CONFIG_DIR/config.toml"
    )
    assert_ok "encrypted backup captures WEB and retains an existing plain backup" "$?"
fi

python3 -I - "$CONFIG_DIR/config.toml" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8").split("[[web.vhosts.profiles]]", 1)[0]
path.write_text(text.replace('webuser = "' + ("b" * 32) + '"\n', ""), encoding="utf-8")
PY
empty_export="$TEST_TMPDIR/no-web-users.tar.gz"
migrate_export "$empty_export" >/dev/null && tar tzf "$empty_export" | grep -q 'web_state/config.toml'
assert_ok "archive retains managed WEB after removing the last WEB user" "$?"
else
    echo "  SKIP  WEB archive checks require flock and Python with a TOML reader"
fi

# ── Test 4: Bash completion includes web command and subcommands ──
comp_script=$(emit_completion)
eval "$comp_script"

COMP_WORDS=(mtproxymax w)
COMP_CWORD=1
COMPREPLY=()
_mtproxymax_completion
assert_contains "completion suggests web top-level command" "${COMPREPLY[*]}" "web"

COMP_WORDS=(mtproxymax web "")
COMP_CWORD=2
COMPREPLY=()
_mtproxymax_completion
for sub in status import prepare users add link info setlimit enable disable rotate remove; do
    assert_contains "completion suggests web subcommand '$sub'" "${COMPREPLY[*]}" "$sub"
done

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
