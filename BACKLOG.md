# Backlog

Work that could come next. **Not prioritized:** the user picks the order and agrees each item's scope and done-check before it starts. Items needing a new install say so; installs happen only after asking.

## Done
- **Part 1: menu-item lister** (D-004). Checked on Safari, Finder, Notes and VS Code (TESTS.md T-002, T-003); results in F-005 and F-006.
- **Part 2: starter command list, built** (D-006, D-007).
  - What was built: `tellmac` and the `TellMacCore` library; 157 commands in `commands.json`; unit tests.
  - Checks: TESTS.md T-005 to T-007.
  - Done-check: 108 of 157 commands verified, including the on-screen ones (T-005). The rest are listed below.

## Next
- **Finish Part 2's done-check (T-005).** Each item needs the user's OK.
  - Disruptive, one at a time: lock, sleep, displays off, screen saver, Siri, Wi-Fi off, Bluetooth on.
  - Clipboard commands (copy, cut, paste, clear clipboard, screenshot to clipboard, copy last screenshot), ideally with the clipboard saved and put back.
  - Media keys (they may start Music), dictation (microphone), go back and forward.
  - Try the confirmation prompt in a real terminal (`! .build/debug/tellmac try-confirm`).
  - Optional: allow System Events (Automation) so menu-bar hiding can work.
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
- **Starter-list follow-ups** (found while building Part 2; each needs the user's OK to add):
  - clear notifications;
  - Focus modes by name;
  - move a window to another desktop (Talon's method);
  - move to a display by name;
  - Stage Manager: Control Center's switch opens Apple's one-time introduction first (F-010);
  - the Wi-Fi name, which needs the Location permission, so TellMac must be an app;
  - the user's own search engine instead of Google;
  - menu titles in other languages for Empty Bin;
  - Raycast ideas: Maximize Height or Width, Reasonable Size, sixths (docs/command-survey.md).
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
