#!/bin/bash
# T-005 and T-007: checks of the starter commands that change nothing on screen.
#   1. tellmac check: the command list has no mistakes.
#   2. A dry run of every command, with sample values for its slots.
#   3. Error paths: bad numbers, values starting with "-", missing slots, no confirmation.
#   4. Live runs of sound, microphone, power and TellMac commands. Each change is read
#      back and the starting state restored at the end.
# Personal details (network address, VPN and device names) are redacted in the output.
# Needs the Accessibility permission for the app this runs from.
set -uo pipefail
cd "$(dirname "$0")/../.."
swift build >/dev/null 2>&1 || { echo "build failed"; exit 1; }
B=.build/debug/tellmac
redact() { sed -E 's/(IP address: ).*/\1<redacted>/; s/(say which VPN: |this Mac has: ).*/\1<redacted>/; s/(there are: ).*/\1<redacted>/; s/id=[0-9]+/id=…/'; }

echo "== 1. check"; $B check

echo; echo "== 2. dry run of every command"
sample() {
  case "$1" in
    app) echo "app=TextEdit" ;; app1) echo "app1=TextEdit app2=Safari" ;; n) echo "n=3" ;;
    text) echo "text=swift" ;; device) echo "device=Speakers" ;; focus) echo "focus=Work" ;;
    site) echo "site=github" ;; engine) echo "engine=youtube text=lofi" ;; pane) echo "pane=Bluetooth" ;;
    shortcut) echo "shortcut=Morning" ;; *) echo "" ;;
  esac
}
ok=0; failed=0
for id in $($B list | awk '$2 ~ /^(run|confirm|hands-only)$/ {print $1}'); do
  slot=$($B show "$id" | awk '/slots:/ {gsub(/[{}]/, "", $2); print $2}')
  # shellcheck disable=SC2046
  if out=$($B run "$id" $(sample "$slot") --dry-run 2>&1); then ok=$((ok+1)); else failed=$((failed+1)); echo "FAILED $id: $out"; fi
done
echo "dry runs: $ok passed, $failed failed"

echo; echo "== 3. error paths (expected exit code in brackets)"
t() { local want=$1; shift; out=$("$B" "$@" 2>&1); rc=$?; echo "[${want}→${rc}] $* :: $(echo "$out" | head -1 | redact)"; }
t 1 run set-volume n=150 --dry-run
t 1 run go-to-desktop n=twelve --dry-run
t 1 run open-app "app=-n /etc" --dry-run
t 1 run open-app --dry-run
t 1 run open-app bogus=1 --dry-run
t 1 run nosuch
t 3 run empty-trash
t 3 try-confirm
t 0 run set-volume n=seventy --dry-run

echo; echo "== 4. live runs, read back"
vol() { osascript -e 'output volume of (get volume settings)'; }
muted() { osascript -e 'output muted of (get volume settings)'; }
mic() { osascript -e 'input volume of (get volume settings)'; }
V0=$(vol); M0=$(mic); MU0=$(muted)
echo "start: volume $V0, microphone $M0, muted $MU0"
$B run volume-up >/dev/null;   echo "volume-up → $(vol)"
$B run volume-down >/dev/null; echo "volume-down → $(vol)"
$B run set-volume "n=twenty five" >/dev/null; echo "set-volume twenty five → $(vol)"
$B run set-volume "n=$V0" >/dev/null; echo "set-volume $V0 → $(vol)"
$B run mute >/dev/null;   echo "mute → muted $(muted)"
$B run unmute >/dev/null; echo "unmute → muted $(muted)"
$B run mic-mute >/dev/null;   echo "mic-mute → microphone $(mic)"
$B run mic-unmute >/dev/null; echo "mic-unmute → microphone $(mic)"
[ "$MU0" = true ] && $B run mute >/dev/null
echo "battery: $($B run battery | head -2 | tail -1 | redact)"
echo "repeat (battery again): $($B run repeat | head -2 | tail -1 | redact)"
echo "wifi-on (already on, no change): $($B run wifi-on | head -1)"
echo "network-info: $($B run network-info | head -2 | redact | tr '\n' ' ')"
$B run keep-awake n=1 >/dev/null
P=$(python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/Library/Application Support/TellMac/state.json"))).get("caffeinatePID") or "")')
echo "keep-awake n=1 → running: $([ -n "$P" ] && ps -p "$P" -o comm= || echo none)"
$B run stop-keep-awake >/dev/null; echo "stop-keep-awake → still running: $(ps -p "$P" -o comm= || echo no)"
echo "stop-keep-awake again: $($B run stop-keep-awake | head -1)"
echo "eject-all: $($B run eject-all | head -1)"
echo "vpn-connect: $($B run vpn-connect 2>&1 | head -1 | redact)"
echo "run-shortcut: $($B run run-shortcut shortcut=Morning 2>&1 | head -1)"
echo "sound-output nosuch: $($B run sound-output device=nosuch 2>&1 | head -1 | redact)"
echo "delete-immediately: $($B run delete-immediately | head -2 | tail -1)"
echo "help: $($B run help | wc -l | tr -d ' ') lines"
echo "window-to-desktop: $($B run window-to-desktop n=2 2>&1 | head -1)"
echo "hide-menu-bar: $($B run hide-menu-bar 2>&1 | head -1)"
echo "end: volume $(vol) (was $V0), microphone $(mic) (was $M0), muted $(muted) (was $MU0)"
