#!/bin/bash
# Runs the Swift Testing unit tests (tests/TellMacCoreTests).
# TellMac needs Xcode 27.2's Metal compiler since the command model was added (D-013), so the build uses
# Xcode's tools when Xcode is installed. With only the Command Line Tools, the Swift Testing macro plugin
# sits in a folder the build doesn't search, so it is passed in.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -d /Applications/Xcode.app/Contents/Developer ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  exec swift test --disable-keychain "$@"
fi
PLUGINS=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
if [ -d "$PLUGINS" ]; then
  exec swift test -Xswiftc -plugin-path -Xswiftc "$PLUGINS" "$@"
else
  exec swift test "$@"
fi
