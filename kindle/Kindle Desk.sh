#!/bin/sh
# Name: Kindle Desk
# Author: Kindle Desk
# DontUseFBInk

# Manual refresh prototype. No background jobs or system-service changes.
BASE=/mnt/us/kindle-desk
mkdir -p "$BASE" || exit 1
exec >> "$BASE/dashboard.log" 2>&1
echo "Refresh: $(date)"
[ -f "$BASE/server-url.txt" ] || { echo 'Missing server-url.txt'; exit 1; }
URL=$(head -n 1 "$BASE/server-url.txt" | tr -d '\r\n')
case "$URL" in
    http://*|https://*) ;;
    *) echo 'Expected an HTTP(S) URL'; exit 1 ;;
esac
FBINK=
for candidate in /mnt/us/libkh/bin/fbink /var/local/kmc/bin/fbink; do
    if [ -x "$candidate" ]; then FBINK=$candidate; break; fi
done
if [ -z "$FBINK" ]; then FBINK=$(command -v fbink 2>/dev/null); fi
[ -n "$FBINK" ] || { echo 'FBInk not found'; exit 1; }
mkdir "$BASE/refresh.lock" 2>/dev/null || exit 0
trap 'rm -f "$BASE/dashboard.tmp.png"; rmdir "$BASE/refresh.lock"' EXIT
trap 'exit 1' INT TERM HUP
TMP="$BASE/dashboard.tmp.png"
if command -v curl >/dev/null 2>&1; then
    curl -f --connect-timeout 10 --max-time 30 --max-filesize 4000000 -o "$TMP" "$URL" || exit 1
elif command -v wget >/dev/null 2>&1; then
    wget -T 30 -O "$TMP" "$URL" || exit 1
else
    echo 'Neither curl nor wget is available.'
    exit 1
fi
[ -s "$TMP" ] || exit 1
"$FBINK" -g "file=$TMP" || exit 1
mv "$TMP" "$BASE/dashboard.png"
