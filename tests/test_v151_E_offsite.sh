#!/bin/bash
# Certificates, evacuation, dynamic DNS, off-site backups and the audit log: report what
# really happened.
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

echo "Certificate, evacuation, DDNS, cloud backup, audit log"
BIN="$TEST_ROOT/bin"
mkdir -p "$BIN"
PATH="$BIN:$PATH"
unset -f curl
printf '#!/bin/bash\nexit 1\n' > "$BIN/curl"
chmod +x "$BIN/curl"
secret_add a "$(key 1)" true >/dev/null 2>&1
secret_add b "$(key 2)" true >/dev/null 2>&1

# ── Certificate and evacuation ───────────────────────────────
if command -v openssl >/dev/null 2>&1; then
    output=$(ssl_issue proxy.example.com 2>&1)
    check "a certificate is created" 0 "$?"
    check "it is called self-signed" yes "$(printf '%s' "$output" | grep -ci 'self-signed certificate saved' | sed 's/^1$/yes/')"
    check "it names the domain" yes "$(openssl x509 -noout -text -in "$SSL_DIR/proxy.example.com.crt" | grep -c 'DNS:proxy.example.com' | sed 's/^1$/yes/')"
    check "the status does not promise HTTPS or Let's Encrypt" 0 "$(ssl_status | grep -ciE "let's encrypt|HTTPS Enabled")"
    printf '#!/bin/bash\nexit 1\n' > "$BIN/openssl"; chmod +x "$BIN/openssl"
    quiet ssl_issue proxy.example.com
    check "a failure is reported although an old certificate exists" 1 "$?"
    check "the old certificate stays" yes "$(there "$SSL_DIR/proxy.example.com.crt")"
    rm -f "$BIN/openssl"; hash -r

    echo "voucher" > "$INSTALL_DIR/vouchers.conf"
    printf '#!/bin/bash\necho "$*" >> "%s/scp"\n' "$TEST_ROOT" > "$BIN/scp"; chmod +x "$BIN/scp"
    output=$(run_evacuate bundle 2>&1)
    check "evacuate bundle makes an archive" 0 "$?"
    check "and contacts nobody" no "$(there "$TEST_ROOT/scp")"
    archive=$(find "$INSTALL_DIR/evacuation" -name '*.enc' | head -1)
    password=$(printf '%s\n' "$output" | sed -n 's/.*(shown only now):[^0-9a-f]*\(\[0m\)* *\([0-9a-f]\{32\}\).*/\2/p')
    check "no user key is readable in it" no "$(gzip -dc "$archive" 2>/dev/null | tar -xO 2>/dev/null | grep -c "$(key 1)" | sed 's/^0$/no/')"
    PW="$password" openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 -in "$archive" -out "$TEST_ROOT/plain.tgz" -pass env:PW 2>/dev/null
    check "the password opens it, vouchers are in it" yes "$(tar -tzf "$TEST_ROOT/plain.tgz" 2>/dev/null | grep -c 'vouchers.conf' | sed 's/^1$/yes/')"
    check "nothing unencrypted is left" 1 "$(find "$INSTALL_DIR/evacuation" -type f | wc -l | tr -d ' ')"
fi

# ── Dynamic DNS ──────────────────────────────────────────────
cat > "$BIN/curl" <<'FAKE'
#!/bin/bash
echo "$*" >> "$CURL_LOG"
case "$*" in
    *"-X PUT"*) echo '{"success":true}' ;;
    *) cat "$ANSWER" ;;
esac
FAKE
export CURL_LOG="$TEST_ROOT/curl.log" ANSWER="$TEST_ROOT/answer"
DDNS_ENABLED=true DDNS_CF_TOKEN=token DDNS_CF_ZONE_ID=zone1 DDNS_RECORD_NAME=p.example.com
quiet save_settings
echo '{"success": false, "errors": [{"code": 9109, "message": "Invalid access token"}]}' > "$ANSWER"
output=$(run_ddns run 2>&1)
check "a refused DDNS request fails" 1 "$?"
check "with the reason of Cloudflare" yes "$(printf '%s' "$output" | grep -c 'Invalid access token' | sed 's/^1$/yes/')"
check "and the status shows it" yes "$(run_ddns status | grep -c 'FAILED.*Invalid access token' | sed 's/^1$/yes/')"
echo '{"success": true, "result": [{"id": "r1", "content": "192.0.2.1"}]}' > "$ANSWER"
: > "$CURL_LOG"
quiet cli_main sweep
check "the background service updates the record" yes "$(has '-X PUT .*203.0.113.1' "$CURL_LOG")"
check "the status shows the last result" yes "$(run_ddns status | grep -c 'OK.*203.0.113.1' | sed 's/^1$/yes/')"
DDNS_ENABLED=false
quiet save_settings
: > "$CURL_LOG"
quiet cli_main sweep
check "not while it is off" no "$(has 'cloudflare' "$CURL_LOG")"

# ── Cloud backup ─────────────────────────────────────────────
cat > "$BIN/rclone" <<'FAKE'
#!/bin/bash
[ ! -e "$REMOTE.down" ] || { echo "connection refused" >&2; exit 1; }
mkdir -p "$REMOTE" && cp "$2" "$REMOTE/"
FAKE
chmod +x "$BIN/rclone"
export REMOTE="$TEST_ROOT/remote"
backups() { find "$BACKUP_DIR" -name 'mtproxymax-[0-9]*' | wc -l | tr -d ' '; }
copies() { find "$REMOTE" -type f 2>/dev/null | wc -l | tr -d ' '; }
output=$(backup_cloud_push 2>&1)
check "push while disabled is an error" 1 "$?"
quiet backup_cloud_toggle typo x
check "an unknown mode is refused" 1 "$?"
quiet backup_cloud_toggle rclone remote:x
quiet backup_cloud_push
check "push without any backup makes one" "0 1 1" "$? $(backups) $(copies)"

touch "$REMOTE.down"
rm -f "$INSTALL_DIR/.last_cloud_backup_epoch"
output=$(cli_main backup 2>&1)
check "a failed upload does not lose the backup" "0 2" "$? $(backups)"
check "but it is shown" yes "$(printf '%s' "$output" | grep -c 'connection refused' | sed 's/^1$/yes/')"
check "also in the status" yes "$(backup_cloud_status | grep -c 'FAILED' | sed 's/^1$/yes/')"
quiet cli_main sweep
check "it is not tried again at once" 2 "$(backups)"
sed -i 's/^[0-9]*/1700000000/' "$INSTALL_DIR/.cloud_backup_last"
rm -f "$REMOTE.down"
quiet cli_main sweep
check "the next hour sends the same backup" "2 2" "$(backups) $(copies)"
quiet cli_main sweep
check "one copy a day" "2 2" "$(backups) $(copies)"

# ── Audit log ────────────────────────────────────────────────
: > "$_AUDIT_LOG"
quiet cli_main secret disable a
quiet cli_main secret enable a
quiet cli_main secret setlimit a ips 3
quiet cli_main secret note a hello
quiet cli_main secret extend a 5
quiet cli_main secret rename a c
quiet cli_main voucher create 1 1G 5
for entry in 'secret disable a' 'secret enable a' 'secret limits a: .*ips=3' 'secret note a' 'secret extend a' 'secret rename a' 'voucher create: 1'; do
    check "the audit log has '${entry%%:*}'" yes "$(has "$entry" "$_AUDIT_LOG")"
done
quiet cli_main secret disable nobody
check "nothing is logged for a failed command" 7 "$(grep -c . "$_AUDIT_LOG")"

echo
echo "Ran ${TESTS_RUN} checks, ${TESTS_FAILED} failed"
[ "$TESTS_FAILED" -eq 0 ]
