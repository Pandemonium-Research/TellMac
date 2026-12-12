#!/bin/bash
# T-008: runs every engine on every test set, one engine per process (so memory is measured per engine).
# Sets: ~/Library/Caches/TellMac/speech-tests/tts/{Aman,Samantha} (macOS voices) and .../voice (your recordings,
# if made with `speech-bench record`). Models download on first use into ~/Library/Caches/TellMac/models.
# Usage: bench/speech/run-all.sh [engine ...]
set -uo pipefail
cd "$(dirname "$0")"
swift build -c release --disable-keychain >/dev/null 2>&1 || { echo "build failed"; exit 1; }
BIN=.build/release/speech-bench
T="$HOME/Library/Caches/TellMac/speech-tests"
ENGINES=${*:-apple-speech apple-dictation apple-dictation-vocab whisper-base.en whisper-small.en parakeet-v2 parakeet-eou whisper-large-v3-turbo}
SETS="$T/tts/Aman $T/tts/Samantha"
[ -f "$T/voice/manifest.tsv" ] && SETS="$SETS $T/voice"
for e in $ENGINES; do
  for s in $SETS; do
    echo "== $e on $(basename "$s") ($(date +%H:%M:%S))"
    $BIN run --engine "$e" --set "$s" 2>&1 | grep -vE "^\s*$" | tail -3
  done
  $BIN models
done
echo "== summary"; $BIN summary
