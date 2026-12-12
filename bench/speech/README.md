# Speech engine comparison (Part 3, T-008)

Compares speech-to-text engines on TellMac's own commands: how many commands each gets right, word errors, time and memory. It's a separate Swift package, so TellMac itself doesn't depend on the engines being compared.

**Engines** (`--engine`):
- `apple-speech`, `apple-dictation`, `apple-dictation-vocab`: Apple's `SpeechTranscriber` and `DictationTranscriber` (en_IN), the last with 327 command phrases and names as custom vocabulary.
- `parakeet-v2`, `parakeet-eou`: Parakeet TDT v2 and the 120M streaming end-of-speech model, through FluidAudio 0.18.6.
- `whisper-base.en`, `whisper-small.en`, `whisper-large-v3-turbo`: Whisper through WhisperKit 1.1.1.

**Repeat:**
```sh
swift build -c release --disable-keychain    # --disable-keychain: Swift's package manager otherwise asks for your github.com password
.build/release/speech-bench record             # optional: record 32 commands in your voice (in a terminal you type in)
./run-all.sh                                   # every engine on every set; models download on first use
.build/release/speech-bench summary            # the table
```

**Test sets** (in `~/Library/Caches/TellMac/speech-tests`, never committed):
- `tts/Aman` and `tts/Samantha`: each starter command's example sentence (`tellmac samples`) spoken by macOS's Indian English and US English voices, made with `say -v <voice> -o <id>.wav --file-format=WAVE --data-format=LEI16@16000`.
- `voice`: your own recordings.

Each set is a folder with a `manifest.tsv`: file, command id, sentence.

**Where things go:**
- Models: `~/Library/Caches/TellMac/models`, about 2 GB; delete it to free the space.
- Per-file results: `~/Library/Caches/TellMac/speech-tests/results`.
- Apple's model is managed by macOS.

**What is measured:**
- Each file is transcribed and matched to a command by TellMac's matcher.
- A command counts as right only if the matched command is the one said; "slots" also needs the slot values right.
- Word errors are counted after normalising case, punctuation and numbers.
- Time is from handing over the whole recording to getting the text, which is the delay after a push-to-talk key is released.
- For the streaming model, the time after the speech ends is also reported.
- Memory is the process's peak.
