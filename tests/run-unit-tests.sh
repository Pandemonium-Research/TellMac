#!/bin/bash
# Runs the Swift Testing unit tests (tests/TellMacCoreTests).
# With only the Command Line Tools (no Xcode), the Swift Testing macro plugin sits in a
# folder the build doesn't search, so it is passed in here. Harmless when Xcode is installed.
set -euo pipefail
cd "$(dirname "$0")/.."
PLUGINS=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
if [ -d "$PLUGINS" ]; then
  exec swift test -Xswiftc -plugin-path -Xswiftc "$PLUGINS" "$@"
else
  exec swift test "$@"
fi
