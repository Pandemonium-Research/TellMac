#!/bin/sh
# Repeats the Part 1 check (DECISIONS.md D-004): builds tellmac-menus and prints the
# summary for each app. Only the summaries are printed, because the full item lists
# contain personal content (your name, bookmarks, history, recent files).
# The apps must already be running. Usage: tests/menu-catalog/run.sh [app ...]
cd "$(dirname "$0")/../.." || exit 1
swift build -c release 2>&1 | grep -E "error|Compiling|Build complete" || exit 1
[ $# -eq 0 ] && set -- Safari Finder Notes "Visual Studio Code"
for app in "$@"; do
  echo
  .build/release/tellmac-menus --app "$app" | sed -n '/^Summary for/,$p'
done
