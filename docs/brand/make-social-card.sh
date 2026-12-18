#!/bin/sh
# Makes site/assets/og.png, the picture shown when a link to the website is shared (1200 × 630).
# It's the website's own Mac screen, held on the pill listening under the notch, with the windows.
# Needs Google Chrome (headless: no window opens). Serves the repo on 127.0.0.1 for a few seconds.
set -eu
cd "$(dirname "$0")/../.."

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$CHROME" ] || { echo "Needs Google Chrome"; exit 1; }
WORK="$(mktemp -d "${TMPDIR:-/tmp}/tellmac-card.XXXXXX")"
PORT=$(( 20000 + $$ % 20000 ))

python3 -m http.server "$PORT" --bind 127.0.0.1 > /dev/null 2>&1 &
SERVER=$!
cleanup() { kill "$SERVER" 2> /dev/null || true; rm -rf "$WORK"; }
trap cleanup EXIT
sleep 1

"$CHROME" --headless=new --disable-gpu --hide-scrollbars --no-first-run \
  --user-data-dir="$WORK/profile" --force-device-scale-factor=2 \
  --window-size=600,315 --virtual-time-budget=4000 \
  --screenshot="$WORK/card.png" "http://127.0.0.1:$PORT/docs/brand/social-card.html" > /dev/null 2>&1

SIZE="$(sips -g pixelWidth -g pixelHeight "$WORK/card.png" | awk '/pixel/ {printf "%s ", $2}')"
[ "$SIZE" = "1200 630 " ] || { echo "Unexpected size: $SIZE"; exit 1; }
cp "$WORK/card.png" site/assets/og.png
echo "Done: site/assets/og.png (1200 × 630)"
