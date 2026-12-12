#!/bin/sh
# Compile each language's version of the Accessibility check into build/.
# A language whose compiler is missing is skipped, not fatal.
cd "$(dirname "$0")" || exit 1
mkdir -p build

have() { command -v "$1" >/dev/null 2>&1; }

{
  echo "date: $(date '+%Y-%m-%d %H:%M %Z')"
  echo "macOS: $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m)"
  echo "machine: $(sysctl -n hw.model), $(sysctl -n machdep.cpu.brand_string), $(( $(sysctl -n hw.memsize) / 1073741824 )) GB"
  have clang  && echo "clang: $(clang --version | head -1)"
  have swiftc && echo "swiftc: $(swiftc --version 2>&1 | head -1)"
  have rustc  && echo "rustc: $(rustc --version)"
  have go     && echo "go: $(go version)"
  have node   && echo "node: $(node --version)"
} > build/versions.txt

if have clang; then
  clang -O2 src/ax.c -framework ApplicationServices -o build/c
  clang -O2 src/ax_objc.m -framework AppKit -framework ApplicationServices -o build/objc_appkit
fi
if have swiftc; then
  swiftc -O src/ax_plain.swift -o build/swift
  swiftc -O src/ax_appkit.swift -o build/swift_appkit
fi
have rustc && rustc -O src/ax.rs -o build/rust
have go && (cd src/go && go build -o ../../build/go .)

cat build/versions.txt
ls build
