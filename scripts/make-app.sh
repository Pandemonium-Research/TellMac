#!/bin/bash
# Builds TellMac.app in dist/ (DECISIONS.md D-023): the release build, then the app with its icon, resources
# and signature, then a self-test that loads the commands and the command model from inside the app.
#
#   scripts/make-app.sh
#
# Signing: TELLMAC_SIGN_IDENTITY names a code-signing certificate in the keychain. Without it the app is
# signed ad hoc, and macOS asks for its permissions again after every rebuild.

set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="0.1.0"
BUILD="$(git rev-list --count HEAD)"
IDENTITY="${TELLMAC_SIGN_IDENTITY:--}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

echo "Building (release)…"
swift build -c release --product TellMacApp
BIN="$(swift build -c release --show-bin-path)"

echo "Assembling dist/TellMac.app…"
rm -rf dist/TellMac.app
mkdir -p dist/TellMac.app/Contents/MacOS dist/TellMac.app/Contents/Resources
cp "$BIN/TellMacApp" dist/TellMac.app/Contents/MacOS/TellMac
# SwiftPM's resource bundles: TellMac's commands, MLX's GPU library, and the tokenizer's and crypto's files.
for bundle in TellMac_TellMacCore mlx-swift_Cmlx swift-transformers_Hub swift-crypto_Crypto; do
  cp -R "$BIN/$bundle.bundle" dist/TellMac.app/Contents/Resources/
done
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
