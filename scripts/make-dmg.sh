#!/bin/bash
# Makes dist/TellMac-<version>.dmg from dist/TellMac.app (DECISIONS.md D-023 step 4): the app and a link to
# Applications, compressed, and signed like the app. Then it checks itself: it mounts the .dmg out of
# Finder's sight and verifies the app's signature inside.
#
#   scripts/make-app.sh && scripts/make-dmg.sh

set -euo pipefail
cd "$(dirname "$0")/.."

APP=dist/TellMac.app
[ -d "$APP" ] || { echo "There's no dist/TellMac.app: run scripts/make-app.sh first."; exit 1; }
VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
DMG="dist/TellMac-$VERSION.dmg"
IDENTITY="$(codesign -dvv "$APP" 2>&1 | sed -n 's/^Authority=//p' | head -1)"

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/tellmac-dmg.XXXXXX")"
MOUNT="$(mktemp -d "${TMPDIR:-/tmp}/tellmac-dmg-check.XXXXXX")"
cleanup() {
  hdiutil detach -quiet "$MOUNT" 2> /dev/null || true
  rm -rf "$STAGE" "$MOUNT"
}
trap cleanup EXIT

echo "Making ${DMG}…"
ditto "$APP" "$STAGE/TellMac.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "TellMac" -srcfolder "$STAGE" -format ULFO -ov "$DMG"
if [ -n "$IDENTITY" ]; then
  echo "Signing ($IDENTITY)…"
  codesign --force --timestamp=none --sign "$IDENTITY" "$DMG"
fi

echo "Checking…"
hdiutil verify -quiet "$DMG"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$MOUNT" "$DMG"
codesign --verify --strict "$MOUNT/TellMac.app"
[ -L "$MOUNT/Applications" ] || { echo "The Applications link is missing."; exit 1; }
echo "  the app's signature holds; the Applications link is there"

echo "Done: $DMG ($(du -h "$DMG" | cut -f1))"
