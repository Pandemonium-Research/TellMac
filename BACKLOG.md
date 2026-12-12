# Backlog

Work that could come next. **Not prioritized:** the user picks the order and agrees each item's scope and done-check before it starts. Items needing a new install say so; installs happen only after asking.

## Done
- **Part 1: menu-item lister** (D-004). Checked on Safari, Finder, Notes and VS Code (TESTS.md T-002, T-003); results in F-005 and F-006.
- **Part 2: starter command list, built** (D-006, D-007).
  - What was built: `tellmac` and the `TellMacCore` library; 157 commands in `commands.json`; unit tests.
  - Checks: TESTS.md T-005 to T-007.
  - Done-check: 124 of 157 commands verified, including the on-screen and disruptive ones (T-005). The rest are listed below.

## Next
- **Finish Part 2's done-check (T-005).** Small, and each item needs the user:
  - Try the confirmation prompt in a real terminal: `.build/debug/tellmac try-confirm`, then Return, Esc, or wait 10 s.
  - One real confirm-level run on something harmless, such as force-quitting TextEdit with no documents open.
  - Set up page history for go-back and go-forward. Try next and previous track while music plays.
  - Optional: allow System Events (Automation) so menu-bar hiding can work.
- **Part 3: speech to text** (D-005), in progress.
  - Done: the engine comparison (T-008, F-011) and the matcher.
  - Engine chosen: Apple SpeechTranscriber (D-008).
  - Live listening (D-009, D-010): `tellmac listen`, hold ⌥Space. Made dependable over three spoken tests (T-009).
  - **In progress: free-form sentences (D-011, D-012).**
    - Done: the understanding pipeline (learned → fast matcher → split at "and"/"then" → model), `tellmac plan`, and a frozen held-out test. Apple's model scored 22 of 32 with some wrong actions (F-013, T-010).
    - Done: FunctionGemma 270M trained on this Mac (D-012). It beat Apple's model on the held-out sentences: 25 against 22 of 32, fewer and safer wrong actions, about 9× faster (F-015).
    - Now (the user decides):
      - run it from Swift (mlx-swift) or through a local helper;
      - ask before low-confidence plans;
      - new test sentences written after training.
    - Then:
      - show a model's plan before it runs, with a way to cancel; and "forget that" for learned sentences;
      - use the chosen model inside `tellmac listen`;
      - the user's live test.
  - Done (D-014): the notch panel in `tellmac listen` (T-011).
  - Done (D-014): always-on listening with "Hey Mac" / "TellMac" (T-012). Still to check: the user's own voice, a longer false-trigger test with a podcast playing, and battery drain over an hour.
  - Done (D-015): conversation mode (⌥⇧Space, "keep listening" / "that's all", Stop on the panel, off after a minute with no command); app nicknames; carrying the verb into a short second step; the battery answer on the panel.
  - Done (D-015, F-019): model version 2 (more "nothing fits" training), now in use; "find" needs an on-page wording.
  - Next:
    - retest conversation mode live (the first test ran while the GPU was training);
    - the user tries conversation mode;
    - `--pause` for the end-of-speech pause.
  - Open:
    - while a question waits on the panel (up to 10 s), speech isn't listened to;
    - version 2 gives no plan for a few requests version 1 got right ("I'm done for the day, lock the screen").
  - Done (D-013): the trained model inside TellMac, through mlx-swift (T-013). Next: the user's own voice with it; one build command (an Xcode-selected toolchain or a script); then the TellMac.app and .dmg (D-014).
  - Open questions from the comparison:
    - whether a long-lived Apple analyzer makes the custom vocabulary fast;
    - a more forgiving matcher ("Wi-Fi of" → "wi-fi off");
    - the downloaded models (about 2 GB in `~/Library/Caches/TellMac/models`) are kept for swapping engines later.

## Candidates
- **Customizable hotkeys** (user, 12 Dec 2026): let the user choose the talk key and the confirm/cancel keys.
- **Configurable wake words** (D-014): "TellMac" and "Hey Mac" first.
- **Fewer wrong actions when nothing fits** (F-015, public set): more varied "no command" training (music and Mac-info questions, Voice Control commands), then test on a new unseen set. Also two matcher rules: "show {app}" shouldn't take Voice Control's "show numbers"; "find {text}" shouldn't take requests like "find me a good restaurant".
- **TellMac.app and a .dmg** (D-014): menu-bar app with its own permissions; signing (a stable self-signed identity for this Mac; Developer ID and notarization to share it).
- **A nicer-looking pill** (the user, 12 Dec 2026: "after functionality is good"). Ideas for the user to choose from:
  - grow out of the notch with a smooth spring animation instead of fading in;
  - a live sound-level wave while listening;
  - an icon for each kind of command (app, window, volume, web);
  - a compact pill that expands only for answers and questions;
  - softer colours and type that match macOS.
- **Text replies in the notch panel** (the user's idea): TellMac answering in text there, with the LLM work. The panel itself is built (D-014, T-011).
- **Swap speech engines** (D-008): an option to use Parakeet v2 or Whisper instead of Apple, reusing the adapters in bench/speech.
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
