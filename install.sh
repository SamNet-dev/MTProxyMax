#!/bin/bash
# MTProxyMax Quick Installer — SamNet Technologies
# Usage: curl -sL https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/install.sh | sudo bash
set -e
SCRIPT_URL="https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/mtproxymax.sh"
if [ "$(id -u)" -ne 0 ]; then echo "Run as root: curl -sL $SCRIPT_URL | sudo bash" >&2; exit 1; fi
tmp=$(mktemp /tmp/mtproxymax-install.XXXXXX) || exit 1
trap 'rm -f "$tmp"' EXIT
chmod 600 "$tmp"
curl -fsSL "$SCRIPT_URL" -o "$tmp" && bash "$tmp" install
