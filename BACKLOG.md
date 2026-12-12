# Backlog

Work that could come next. **Not prioritized:** the user picks the order and agrees each item's scope and done-check before it starts. Items needing a new install say so; installs happen only after asking.

## Done
- **Part 1: menu-item lister** (D-004). Checked on Safari, Finder, Notes and VS Code (TESTS.md T-002, T-003); results in F-005 and F-006.

## Next
- **Part 2: starter command list** (D-006, D-007). Survey done ([docs/command-survey.md](docs/command-survey.md)); the draft list ([docs/starter-commands.md](docs/starter-commands.md)) is waiting for the user's review.
  - Proposed build after approval:
    - a JSON data file of commands, with phrases, how each runs, its safety level and its sources;
    - a command-line runner with `list`, `run` and `--dry-run`, where confirm-level commands need a key press;
    - automatic discovery of apps, Settings panes and Shortcuts.
  - Proposed done-check: every run-level command that is safe to try works on this Mac, recorded in TESTS.md T-005.
- **Part 3: speech to text** (D-005). Scope and done-check still to be agreed; see the speech comparison below. Its test phrases can come from the starter list.

## Candidates
- **Speech-to-text comparison on our own commands.** Record 50–100 spoken commands, including menu-item and app names.
  - **Engines:**
    - Apple `SpeechTranscriber`;
    - Apple `DictationTranscriber` with the menu names passed as `contextualStrings`;
    - Parakeet TDT v3 and EOU through FluidAudio;
    - Whisper through WhisperKit;
    - possibly Moonshine.
  - **Measures:**
    - commands matched correctly after transcription;
    - word error rate;
    - time from end of speech to text;
    - memory;
    - model size.
  - *Needs installs: the FluidAudio and WhisperKit Swift packages, plus model downloads.* See F-004.
- **Push-to-talk capture.** Hotkey, microphone, end-of-speech detection.
- **More catalog sources.** AppleScript dictionaries (`sdef`), Shortcuts (`shortcuts list`), about 100 hand-picked system actions.
- **Intent matching.** Match spoken text to catalog entries and fill in parameters; measure hit rate and latency.
- **Executor.** Press menu items (`AXPress`), send AppleEvents, run shell commands.
- **Confirmation before irreversible actions.** Send, delete, pay.
- **LLM fallback.** Plan unknown tasks, then save the plan as a new fast action.
- **Menu-lister follow-ups** (see F-005, F-006).
  - JSON output for the catalog.
  - Record `AXIdentifier` as a stable action ID.
  - Separate the user's own content (Recent Items, bookmarks, history, recent files, window titles) from commands.
  - Mark Option-key alternates.
  - Menus that fill in only when opened (Notes: Share, Recent Notes).
  - Section headings counted as items.
- **Automated tests for shortcut decoding.** Cover `Shortcut.format` and the glyph and key-code tables using Swift Testing, which the Command Line Tools include (TESTS.md).
- **Python re-measure (optional).** Repeat F-001 for Python with `pyobjc-framework-ApplicationServices`. *Needs install.*
- **Later, if data allows.** Fine-tune a speech model or train an intent model on logged misses, with the user's consent.
- **Windows.** Only if D-002 changes.
