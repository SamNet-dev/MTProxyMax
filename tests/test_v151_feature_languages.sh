#!/bin/bash
# Languages for customers: one table with every text in English, Persian and Russian, the
# choice of the language in the bot, and the portal page that is written from the table.
set -o pipefail

if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
    echo "SKIP: bash 4+ required (got ${BASH_VERSION:-unknown})" >&2
    exit 0
fi

T=$(mktemp -d) || { echo "SKIP: cannot create temp dir" >&2; exit 0; }
trap 'rm -rf "$T"' EXIT
export INSTALL_DIR="$T/app" CONFIG_DIR="$T/app/mtproxy" T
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
has() { case "$3" in *"$2"*) check "$1" yes yes ;; *) check "$1" "contains $2" "$3" ;; esac; }
quiet() { "$@" </dev/null >/dev/null 2>&1; }

# Telegram refuses text with an open *, _, ` or [. It has no escapes inside of them.
md_ok() {
    printf '%s' "$1" | LC_ALL=C awk '
        { s = s $0 "\n" }
        END { n = length(s); i = 1
            while (i <= n) { c = substr(s, i, 1)
                if (c == "\\" && index("_*`[", substr(s, i + 1, 1))) { i += 2; continue }
                if (!index("_*`[", c)) { i++; continue }
                e = (c == "[") ? "]" : c
                p = index(substr(s, i + 1), e); if (!p) exit 1
                if (c != "[" && index(substr(s, i + 1, p - 1), "\\")) exit 1
                i += p + length(e)
            } }'
}

echo "Languages for customers"

# ── The table ────────────────────────────────────────────────
KEYS=$(declare -f _customer_table | sed -n 's/^ *(*\([a-z][a-z_]*\))$/\1/p')
check "the table has its keys" yes "$([ "$(wc -l <<< "$KEYS")" -ge 50 ] && echo yes)"
holes() { grep -o '{[^}]*}' <<< "$1" | grep -v '^{/*[lr]t[rl]}$' | sort -u | tr '\n' ' '; }
missing="" differ="" open="" isolates="" spaces="" latin="" turned=""
# Lines with Persian words whose first letter outside of {ltr}...{/ltr} is a Latin one. The
# whole line would run left to right.
turned_lines() {
    printf '%b\n' "${1//\\_/_}" | sed 's/{ltr}[^{]*\({[a-z]*}[^{]*\)*{\/ltr}//g; s/{[a-z]*}//g' |
        LC_ALL=C grep $'[\xd8-\xdb]' | LC_ALL=C grep -c $'^[^A-Za-z\xd8-\xdb]*[A-Za-z]'
}
for k in $KEYS; do
    en="" fa="" ru=""
    _customer_table "$k"
    { [ -n "$en" ] && [ -n "$fa" ] && [ -n "$ru" ]; } || { missing+="$k "; continue; }
    [ "$(holes "$en")" = "$(holes "$fa")" ] && [ "$(holes "$en")" = "$(holes "$ru")" ] || differ+="$k "
    case "$k" in p_* | cmd_*) ;; *)
        for x in "$en" "$fa" "$ru"; do
            md_ok "$(printf '%b' "${x//\\_/\\\\_}")" || open+="$k "
        done ;;
    esac
    [ "$(grep -o '{ltr}' <<< "$fa" | wc -l)" = "$(grep -o '{/ltr}' <<< "$fa" | wc -l)" ] || isolates+="$k "
    case "$en$ru" in *'{ltr}'* | *'{rtl}'*) isolates+="$k " ;; esac
    [ "$(turned_lines "$fa")" = 0 ] || turned+="$k "
    # The usual prefixes and endings are joined with a half-space, never with a space
    case " $fa " in *' می '* | *' نمی '* | *' ها '* | *' های '* | *'ي'* | *'ك'*) spaces+="$k " ;; esac
    [ "$k" = p_ips_count ] || LC_ALL=C grep -c $'[\xd0\xd1]' <<< "$ru" >/dev/null || latin+="$k "
done
check "every text is there in three languages" "" "$missing"
check "with the same values in each" "" "$differ"
check "every bot text is Markdown that Telegram accepts" "" "$open"
check "parts in their own direction are closed, and only in Persian" "" "$isolates"
check "no Persian line starts with a Latin letter" "" "$turned"
check "and such a line would be found" "1 0" "$(turned_lines 'QR کد') $(turned_lines '{ltr}QR {x}{/ltr} کد')"
check "Persian has half-spaces and Persian letters" "" "$spaces"
check "Russian texts are Russian" "" "$latin"

used=$(grep -oE '(^|[^a-z_])_ct [a-z][a-z_]+' "$SCRIPT" | sed 's/.*_ct //' | sort -u)
check "every text that the script asks for exists" "" "$(grep -vxF "$KEYS" <<< "$used" | grep -v '^cmd_$\|^rem_$')"
check "the portal uses only its own list" "" \
    "$(sed -n '/^portal_generate()/,/^}/p' "$SCRIPT" | grep -oE "(t\('|data-t(-[a-z]+)?=\")p_[a-z_]+|[^a-z_]t\('[a-z_]+" | sed "s/.*['\"]//" | sort -u | grep -vxF "$(printf '%s\n' "${_PORTAL_TEXTS[@]}")")"

_CUST_LANG=fa; _ct redeem_bad code '{label} $(id) \_x'
has "a value is never read as text with braces" '{label} $(id) \_x' "$_CT"
_CUST_LANG=ru; _ct nonsense; check "an unknown key does not break an answer" nonsense "$_CT"
_customer_size "1.25 GB"; check "Russian size" "1,25 ГБ" "$_CV"
_CUST_LANG=fa; _customer_size "1.25 GB"; check "Persian size" "1.25 گیگابایت" "$_CV"
_CUST_LANG=en; _customer_date 2027-01-30T23:59:59Z; check "a date without T and Z" "2027-01-30 23:59 UTC" "$_CV"
_customer_date 0; check "no end" Never "$_CV"
for x in fa=fa fa-IR=fa RU=ru en_US=en de= farsi= '=' 'ru|x='; do
    _customer_language_code "${x%=*}"; check "language code '${x%=*}'" "${x##*=}" "$_CV"
done

# ── The setting ──────────────────────────────────────────────
check_root() { :; }
docker() { return 1; }
curl() { return 1; }
is_proxy_running() { return 1; }
get_public_ip() { echo 203.0.113.1; }
telegram_sync_commands() { :; }
restart_proxy_container() { return 0; }
quiet save_settings
check "English is the default" en "$CUSTOMER_LANGUAGE"
quiet cli_main language fa; check "a new default is saved" "0 CUSTOMER_LANGUAGE='fa'" "$? $(grep ^CUSTOMER_LANGUAGE "$SETTINGS_FILE")"
quiet cli_main language de; check "an unknown language is refused" "1 CUSTOMER_LANGUAGE='fa'" "$? $(grep ^CUSTOMER_LANGUAGE "$SETTINGS_FILE")"
quiet cli_main language fa ru; check "and two languages" 1 "$?"
has "the setting is shown" "fa" "$(cli_main language 2>&1)"
sed -i "s/^CUSTOMER_LANGUAGE=.*/CUSTOMER_LANGUAGE='xx'/" "$SETTINGS_FILE"
load_settings; check "an unknown language in the file becomes the default" en "$CUSTOMER_LANGUAGE"
for m in "" "x"; do ( load_settings; _ask_customer_language ) <<< "$m" >/dev/null 2>&1; done
check "nothing or nonsense at the prompt changes nothing" 0 "$(grep -c "^CUSTOMER_LANGUAGE='[fr]" "$SETTINGS_FILE")"
quiet cli_main language en

# ── The bot ──────────────────────────────────────────────────
telegram_generate_service_script
BOT="$INSTALL_DIR/mtproxymax-telegram.sh"
check "the bot has the same table" "$(declare -f _customer_table _ct _customer_language)" \
    "$(bash -c 'source <(sed "/^exec 7>/,\$d" "$1") >/dev/null 2>&1; declare -f _customer_table _ct _customer_language' x "$BOT")"

cat > "$T/bot.sh" <<'EOF_B'
source <(sed '/^exec 7>/,$d' "$INSTALL_DIR/mtproxymax-telegram.sh")
printf '%s\n' '#!/usr/bin/env bash' 'echo "$*" >> "$T/cli"' 'cat "$T/redeem.out"; exit "$(cat "$T/redeem.rc")"' > "$INSTALL_DIR/mtproxymax"
chmod +x "$INSTALL_DIR/mtproxymax"
: > "$T/redeem.out"; echo 1 > "$T/redeem.rc"
# One request per file: "<method> <chat>", the text, the buttons
curl() {
    local a prev="" url="" text="" chat="" kb=""
    for a in "$@"; do
        case "$prev" in -K) url=$(sed -n 's/^url = "\(.*\)"$/\1/p' "$a") ;; esac
        case "$a" in http*) url="$a" ;; text=*) text="${a#text=}" ;; caption=*) text="${a#caption=}" ;; chat_id=*) chat="${a#chat_id=}" ;; reply_markup=*) kb="${a#reply_markup=}" ;; esac
        prev="$a"
    done
    case "$url" in *api.telegram.org*) ;; *) echo 203.0.113.7; return 0 ;; esac
    printf '%s %s\n%s\n%s\n' "${url##*/}" "$chat" "$text" "$kb" >> "$T/sent"
    case "$url" in *getMe) echo '{"ok":true,"result":{"id":1,"username":"my_test_bot"}}' ;; *) echo '{"ok":true,"result":{"message_id":7}}' ;; esac
}
sleep() { :; }
docker() { return 1; }
UID_N=100
# say <chat> <language of the app> <text>; tap <chat> <language> <button>
say() {
    UID_N=$((UID_N + 1)); : > "$T/sent"
    local type=private; case "$1" in -*) type=supergroup ;; esac
    _consume_updates "{\"ok\":true,\"result\":[{\"update_id\":$UID_N,\"message\":{\"message_id\":5,\"from\":{\"id\":${1#-},\"first_name\":\"x\"${2:+,\"language_code\":\"$2\"}},\"chat\":{\"id\":$1,\"type\":\"$type\"},\"text\":\"$3\"}}]}" >/dev/null 2>&1
    wait; cat "$T/sent"
}
tap() {
    UID_N=$((UID_N + 1)); : > "$T/sent"
    _consume_updates "{\"ok\":true,\"result\":[{\"update_id\":$UID_N,\"callback_query\":{\"id\":\"q\",\"from\":{\"id\":${1#-}${2:+,\"language_code\":\"$2\"}},\"message\":{\"message_id\":5,\"chat\":{\"id\":$1,\"type\":\"private\"}},\"data\":\"$3\"}}]}" >/dev/null 2>&1
    wait; cat "$T/sent"
}
printf "%s='%s'\n" TELEGRAM_ENABLED true TELEGRAM_BOT_TOKEN 1:x TELEGRAM_CHAT_ID 111 PROXY_PORT 443 \
    PROXY_DOMAIN example.com CUSTOMER_LANGUAGE "${DEFAULT:-en}" > "$SETTINGS_FILE"
load_tg_settings; load_traffic
EOF_B
KEY=0123456789abcdef0123456789abcdef
printf 'tg_5|%s|1700000000|true|0|0|2000000000|2032-05-01T23:59:59Z||\n' "$KEY" > "$SECRETS_FILE"
echo 'tg_5|700000000|900000000' > "$INSTALL_DIR/relay_stats/user_traffic"
bot() { rm -f "$T/cli"; bash -c 'source "$T/bot.sh"; eval "$1"' x "$1" 2>/dev/null; }
F="$INSTALL_DIR/bot_languages.conf"
words() { # which language is this answer in? Persian and Russian letters by their first byte
    local t; t=$(grep -v '^{.*inline_keyboard' <<< "$1")
    if LC_ALL=C grep -c $'[\xd8-\xdb]' <<< "$t" >/dev/null; then echo fa
    elif LC_ALL=C grep -c $'[\xd0\xd1]' <<< "$t" >/dev/null; then echo ru
    elif [ -n "$t" ]; then echo en; fi
}
langs() { # <commands>: the answers for apps in en, fa, ru and de
    local l o=""; for l in en fa ru de; do o+="$(words "$(bot "say 5 $l '$1'")") "; rm -f "$F"; done; echo "${o% }"
}
for c in /start /language /my_status '/my_status tg_5' '/my_status nobody' '/my_status a;b' /redeem '/redeem MTP-1' /support '/support hi'; do
    check "$c in each language" "en fa ru en" "$(langs "$c")"
done
for p in python awk; do
    want=$(bot "$([ $p = awk ] && echo '_tg_have_python() { return 1; };')
        say 5 fa-IR /my_status; say 5 ru-RU /my_status; say 5 '' /my_status")
    check "the language of the app is read with $p, and remembered" "1 2" \
        "$(grep -c 'وضعیت حساب شما' <<< "$want") $(grep -c 'Ваш аккаунт' <<< "$want")"
    rm -f "$F"
done
_out=$(bot "say 5 ru '/my_status tg_5'")
has "the status has the figures" "1,49 ГБ / 1,86 ГБ" "$_out"
has "and the date" "2032-05-01 23:59 UTC" "$_out"
rm -f "$F"

redeemed() { bot "echo '$2' > \"\$T/redeem.out\"; echo $3 > \"\$T/redeem.rc\"; say 5 $1 '/redeem MTP-1'"; }
has "a redeemed code in Persian, with the link" "server=203.0.113.7&port=443&secret=" "$(redeemed fa ok 0)"
rm -f "$F"

# The label of the server is in front of the caption. It may not turn a Persian one around.
caption() { bot "_qr_png() { echo x > \"\$2\"; }; echo ok > \"\$T/redeem.out\"; echo 0 > \"\$T/redeem.rc\"; say 5 $1 '/redeem MTP-1'" | sed -n '/^sendPhoto/{n;p;}'; rm -f "$F"; }
check "the caption of the QR code in Persian runs right to left" \
    $'\xe2\x80\x8f\xe2\x81\xa6[MTProxyMax]\xe2\x81\xa9 برای اتصال، این کد QR را اسکن کنید' "$(caption fa)"
check "in Russian and English it has no marks" "[MTProxyMax] Отсканируйте, чтобы подключиться|[MTProxyMax] Scan in Telegram to connect" "$(caption ru)|$(caption en)"

DEFAULT=ru; export DEFAULT
check "the default of the server counts for other languages" "ru en" "$(words "$(bot "say 5 de /start")") $(rm -f "$F"; words "$(bot "say 5 en /start")")"
rm -f "$F"
check "also when the app tells none" ru "$(words "$(bot "say 5 '' /start")")"
check "an administrator keeps English" en "$(words "$(bot "say 111 fa /my_status")")"
DEFAULT=en
rm -f "$F"

_out=$(bot "say 5 ru /language; tap 5 ru l:fa; say 5 ru /start")
has "the buttons of /language" '"callback_data":"l:fa"' "${_out//: /:}"
check "the choice is kept, with the language of the app" "5|fa|ru" "$(cat "$F")"
check "and wins over the app" fa "$(words "$(bot "say 5 ru /start")")"
check "/language en works without buttons" "en 5|en|ru" "$(words "$(bot "say 5 ru '/language en'")") $(cat "$F")"
check "a button with another value is refused" "5|en|ru" "$(bot "tap 5 ru l:de" >/dev/null; cat "$F")"
bot "say -100777 fa /language" >/dev/null
check "a group has no language of its own" 1 "$(wc -l < "$F" | tr -d ' ')"
check "the file is private" 600 "$(stat -c %a "$F")"
bot "tap 5 ru m:h" > "$T/help"
check "the help card is in the chosen language" en "$(words "$(cat "$T/help")")"
_out=$(bot "tap 6 fa m:h")
has "and lists the commands" $'\xe2\x81\xa6/redeem\xe2\x81\xa9 — ' "$_out"
has "an old button in Persian" "منو" "$(bot "tap 6 fa zz:1")"

rm -f "$F"
awk 'BEGIN { for (i = 1; i <= 5000; i++) print 1000 + i "|" (i % 2 ? "fa" : "") "|ru"; print "bad;line|x|y" }' > "$F"
bot "say 5 fa /start" >/dev/null
check "the file is bounded, and a choice stays longer" "5000 0 1 5||fa" "$(wc -l < "$F" | tr -d ' ') $(grep -c '^1002|\|bad' "$F") $(grep -c '^1001|' "$F") $(tail -n 1 "$F")"
cp "$F" "$T/before"
_out=$(bot "_write_file_checked() { return 1; }; say 5 fa '/language ru'")
check "a full disk is told, and the old file stays" "yes same" "$(case "$_out" in *'ذخیره نشد'*) echo yes ;; esac) $(cmp -s "$F" "$T/before" && echo same)"
check "nothing is left over" "" "$(ls "$INSTALL_DIR" | grep 'languages.conf.')"

# ── The portal ───────────────────────────────────────────────
quiet cli_main language en
printf 'u1|%s|1700000000|true|0|0|0|0||\n' "$KEY" > "$SECRETS_FILE"
PORTAL_ENABLED=true
quiet save_settings
quiet cli_main language fa
check "a new default writes the page again" "0 1" "$? $(grep -c '^<html lang="fa" dir="rtl">' "$PORTAL_WWW/index.html")"
check "the page has no other sources" "" "$(grep -oE '(src|href)="?https?:[^" ]*|@import|url\([^)]*\)' "$PORTAL_WWW/index.html" | sort -u)"
if command -v python3 >/dev/null 2>&1; then
    check "the page has all texts in three languages" "yes en,fa,ru" "$(python3 -I - "$PORTAL_WWW/index.html" "${#_PORTAL_TEXTS[@]}" <<'EOF_P'
import json, re, sys
page = open(sys.argv[1], encoding="utf-8").read()
texts = json.loads(re.search(r"const TEXTS = (\{.*?\});\n", page, re.S).group(1))
print("yes" if all(len(texts[x]) >= int(sys.argv[2]) and all(texts[x].values()) for x in texts) else "no", ",".join(sorted(texts)))
EOF_P
    )"
fi
# Seen in Chrome: up to about 25 characters fit into the field on a phone 320 pixels wide
_long=""
for _CUST_LANG in en fa ru; do _ct p_input; [ "$(printf '%s' "$_CT" | LC_ALL=C tr -d '\200-\277' | wc -c)" -le 22 ] || _long+="$_CUST_LANG "; done
check "the hint of the field is short, and has the whole line on a phone" " 1" \
    "$_long $(grep -A 1 '@media (max-width: 480px)' "$PORTAL_WWW/index.html" | grep -c 'search-form { flex-direction: column')"
check "a value that stands alone in a card starts with a capital letter" 2 "$(grep -c "alone('unlimited')\|alone('no_end')" "$PORTAL_WWW/index.html")"
cp "$PORTAL_WWW/index.html" "$T/page"
( _write_file_checked() { return 1; }; mv() { return 1; }; portal_generate ) >/dev/null 2>&1
check "a page that cannot be written leaves the old one" same "$(cmp -s "$PORTAL_WWW/index.html" "$T/page" && echo same)"

printf '\n%d tests, %d failures\n' "$TESTS_RUN" "$TESTS_FAILED"
[ "$TESTS_FAILED" -eq 0 ]
