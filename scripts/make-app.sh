#!/bin/bash
# Builds TellMac.app in dist/ (DECISIONS.md D-023): the release build, then the app with its icon, resources,
# the command model (D-024) and signature, then a self-test that loads the commands and the command model
# from inside the app. scripts/make-dmg.sh then makes the .dmg.
#
#   scripts/make-app.sh
#
# Signing: with the "TellMac Self-Signed" certificate in the keychain (docs/DEVELOPMENT.md), so macOS keeps
# TellMac's permissions across rebuilds; TELLMAC_SIGN_IDENTITY names another. Without one, the app is signed
# ad hoc, and every rebuild is a new app to macOS.
#
# The model: from ~/Library/Caches/TellMac/models, or the folder in TELLMAC_MODEL_SOURCE.

set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="0.1.2"
BUILD="$(git rev-list --count HEAD)"
if [ -n "${TELLMAC_SIGN_IDENTITY:-}" ]; then
  IDENTITY="$TELLMAC_SIGN_IDENTITY"
elif security find-certificate -c "TellMac Self-Signed" > /dev/null 2>&1; then
  IDENTITY="TellMac Self-Signed"
else
  IDENTITY="-"
fi
# The model's folder name comes from the code (CommandModel.defaultName), so the two can't drift apart.
MODEL="$(sed -n 's/.*static let defaultName = "\(.*\)"/\1/p' Sources/TellMacModel/CommandModel.swift)"
MODEL_SOURCE="${TELLMAC_MODEL_SOURCE:-$HOME/Library/Caches/TellMac/models/$MODEL}"
[ -f "$MODEL_SOURCE/model.safetensors" ] || { echo "The command model isn't at $MODEL_SOURCE (set TELLMAC_MODEL_SOURCE)."; exit 1; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

# Replacing the app under a running copy would break it: quit TellMac first.
if pgrep -f "dist/TellMac.app/Contents/MacOS/TellMac" > /dev/null; then
  echo "TellMac is running from dist/; quit it first (menu bar icon → Quit TellMac)."
  exit 1
fi

echo "Building (release)…"
swift build -c release --product TellMacApp
BIN="$(swift build -c release --show-bin-path)"

echo "Assembling dist/TellMac.app…"
rm -rf dist/TellMac.app
mkdir -p dist/TellMac.app/Contents/MacOS dist/TellMac.app/Contents/Resources
EXE=dist/TellMac.app/Contents/MacOS/TellMac
cp "$BIN/TellMacApp" "$EXE"
# The build also looks for Swift's libraries inside Xcode; the app needs only the ones in macOS 26 itself.
otool -l "$EXE" | awk '/cmd LC_RPATH/ { getline; getline; print $2 }' | while read -r path; do
  case "$path" in /usr/lib/swift|@loader_path) ;; *) install_name_tool -delete_rpath "$path" "$EXE" 2>/dev/null ;; esac
done
others="$(otool -L "$EXE" | tail -n +2 | awk '{ print $1 }' | grep -vE '^(/usr/lib/|/System/Library/|@rpath/libswift)' || true)"
[ -z "$others" ] || { echo "The app links libraries that aren't part of macOS: $others"; exit 1; }
# SwiftPM's resource bundles: TellMac's commands, MLX's GPU library, and the tokenizer's and crypto's files.
for bundle in TellMac_TellMacCore mlx-swift_Cmlx swift-transformers_Hub swift-crypto_Crypto; do
  cp -R "$BIN/$bundle.bundle" dist/TellMac.app/Contents/Resources/
done
# The command model comes with the app (D-024), with the notice its licence asks for (the Gemma Terms of Use).
mkdir -p dist/TellMac.app/Contents/Resources/Models
ditto "$MODEL_SOURCE" "dist/TellMac.app/Contents/Resources/Models/$MODEL"
cp app/NOTICE.txt dist/TellMac.app/Contents/Resources/NOTICE.txt
cp app/NOTICE.txt "dist/TellMac.app/Contents/Resources/Models/$MODEL/NOTICE.txt"
cp docs/brand/AppIcon.icns dist/TellMac.app/Contents/Resources/AppIcon.icns
cp docs/brand/MenuBarIconTemplate.png docs/brand/MenuBarIconTemplate@2x.png dist/TellMac.app/Contents/Resources/
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" app/Info.plist > dist/TellMac.app/Contents/Info.plist
printf 'APPL????' > dist/TellMac.app/Contents/PkgInfo

echo "Signing ($([ "$IDENTITY" = "-" ] && echo "ad hoc" || echo "$IDENTITY"))…"
codesign --force --options runtime --timestamp=none --entitlements app/TellMac.entitlements \
  --sign "$IDENTITY" dist/TellMac.app
codesign --verify --strict dist/TellMac.app

echo "Self-test…"
dist/TellMac.app/Contents/MacOS/TellMac --self-test

echo "Done: dist/TellMac.app ($VERSION, build $BUILD, $(du -sh dist/TellMac.app | cut -f1))"
