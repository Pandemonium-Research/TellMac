# Decisions

One entry per decision: what was decided, by whom, why, and what else was considered. Evidence lives in [FINDINGS.md](FINDINGS.md). A decision changes only by a new entry that replaces it.

## D-001 · Name: TellMac
- **Date:** 12 Dec 2026 · **Decided by:** the user
- **Why:** free on GitHub (repository and username) and PyPI when checked; nods to AppleScript's `tell application "…"`.
- **Evidence:** [docs/research.md §5](docs/research.md#5-name-check)

## D-002 · Platform: Mac only, for now
- **Date:** 12 Dec 2026 · **Decided by:** the user ("mac only for now at least")
- **Why:** every action source TellMac relies on (menus, AppleScript, Shortcuts, Apple's speech recognition) is Mac-specific.
- **Revisit if:** Windows becomes a goal. A shared Rust core with a native shell on each system (Raycast 2.0's approach) would then be worth considering. See F-002.

## D-003 · Language: Swift
- **Date:** 12 Dec 2026 · **Decided by:** the user, on Claude's recommendation
- **Why:**
  - Swift, C and Rust are tied on start-up time and memory: within a few ms and 0.2 MB, less than the run-to-run noise (F-001).
  - Swift calls all of Apple's libraries directly, including Swift-only ones such as the on-device language model.
  - The slow parts of TellMac (speech, matching, waiting on other apps) don't depend on the language.
- **Considered:**
  - Rust: only worth it for a cross-platform core.
  - C/C++: no speed gain, awkward for Apple's Objective-C libraries, not memory-safe.
  - Objective-C: no gain over Swift.
  - Go: has a garbage collector and is rare for Mac apps.
  - Python with PyObjC: about 2–3 times slower to start with AppKit and about 1.7 times the memory; fine for throwaway experiments only.
  - Electron: heaviest.
- **Evidence:** F-001, F-002, [tests/language-benchmark/](tests/language-benchmark/)

## D-004 · First part: a menu-item lister
- **Date:** 12 Dec 2026 · **Decided by:** the user
- **What:** a command-line tool that lists every menu item of a running app, with its menu path and keyboard shortcut, to measure how big the free action catalog is.
- **Done when:** it runs on Safari, Finder, Notes and VS Code, and reports item counts, shortcut counts, scan time and a sample from each.
- **Working name:** `tellmac-menus`. Proposed, not confirmed.
- **Alternative considered:** start with speech to text.
- **Result:** done on 12 Dec 2026. Checked in TESTS.md T-002 and T-003; results in FINDINGS F-005 and F-006.

## D-005 · Next part: speech to text
- **Date:** 12 Dec 2026 · **Decided by:** the user ("then we can start speech")
- **Order changed by D-006:** speech now comes after the starter command list.
- **Scope, agreed 12 Dec 2026:** compare all engines now (the user chose this over "measure Apple first", which was recommended, and over "build live listening now"):
  - Apple `SpeechTranscriber`, Apple `DictationTranscriber`, and `DictationTranscriber` with the command phrases as custom vocabulary;
  - Parakeet through FluidAudio;
  - Whisper through WhisperKit.
- **Test sets:** every starter command spoken by macOS's own voice, plus about 30 commands in the user's voice. The user agreed to the recordings, which stay on the Mac and are never committed.
- **What gets built:** a phrase matcher (spoken text to command), and a comparison tool that reports for each engine:
  - commands matched correctly;
  - word error rate;
  - time to text;
  - memory.
- **Done-check:** the numbers are recorded in FINDINGS and TESTS, and the user then chooses the engine. There's no pass mark for this first measurement.
- **Downloads approved by the user, 12 Dec 2026** (models in `~/Library/Caches/TellMac/models`):
  - Apple's English (India) speech model;
  - FluidAudio 0.18.6 (without its optional 94 MB text library), with Parakeet TDT v2 English and the 120M streaming end-of-speech model;
  - WhisperKit 1.1.1 with Whisper base.en, small.en and large-v3 turbo (compressed, 646 MB).
- **Also approved:** FluidAudio's 94 MB text library, which Swift's package manager insists on downloading even when it's switched off; it is not linked.
- **Result (12 Dec 2026):**
  - All 8 engines measured on 3 sets (F-011, T-008).
  - On the user's voice, five engines got 32 of 32 commands right. Apple SpeechTranscriber was the fastest of those and the lightest (63 ms, 28 MB, no third-party code).
  - **Engine chosen by the user:** see D-008.

## D-006 · Build a starter command list before speech
- **Date:** 12 Dec 2026 · **Decided by:** the user ("build the starter list first, then speech")
- **What:** TellMac should be useful straight away, so it ships with commands before it learns any. The list has three parts:
  1. commands found automatically: apps, Settings panes, Shortcuts, menus, websites;
  2. a hand-written core of system commands;
  3. ideas taken from competitors' command sets (the user asked for Raycast, Talon "or any of the competitors").
- **Evidence:** [docs/command-survey.md](docs/command-survey.md), F-008. Draft list: [docs/starter-commands.md](docs/starter-commands.md).
- **Approved by the user on 12 Dec 2026** ("approved … commit and build it"):
  - the draft list as written;
  - the build plan: a JSON command file, a runner with a dry-run mode, and automatic discovery of apps, Settings panes and Shortcuts;
  - the T-005 done-check (BACKLOG.md).
- **Also asked:** check the 13 methods marked "verify", and read Raycast's window-management commands.
- **Result (12 Dec 2026):**
  - Built as planned: `commands.json` (157 commands), the `tellmac` runner with `--dry-run`, and discovery.
  - The done-check is partly run: 25 commands verified, 0 failed. The on-screen and disruptive commands wait for the user's OK (TESTS.md T-005).
  - On-screen checks run with the user's OK ("go ahead but careful"): 108 of 157 verified. 8 commands didn't work at first; they were fixed by changing how they run (F-010).
  - A second round ran the disruptive commands, each approved by the user, plus the clipboard, media and dictation ones: 124 of 157 verified.
  - The 13 "verify" methods: F-009. Raycast's window management: docs/command-survey.md.
  - Some methods differ from the approved draft, for example restart through the Apple menu instead of System Events. Each is listed with its reason under "Changes while building" in docs/starter-commands.md, for the user to review.

## D-007 · Safety: destructive actions need the keyboard or mouse
- **Date:** 12 Dec 2026 · **Decided by:** the user ("destructive actions must have a confirm or need to use the keeb/mouse to be safe. this philosophy must be built in")
- **Rule:** every command carries a safety level, and it is part of the data, not an afterthought.
  - Destructive or hard-to-undo actions ask for confirmation, or can only be done by hand.
  - This applies to commands found automatically, such as menu items, as well as hand-written ones.
- **Details, agreed 12 Dec 2026:**
  - three levels: **run**, **confirm** and **hands-only**;
  - **confirmation is by key press or click only**, never by voice (user: "key/click confirm only"), so background speech can't approve a destructive action;
  - menu items are classified by the rules in [docs/starter-commands.md](docs/starter-commands.md#safety-levels-d-007).
- **How it is built in** (12 Dec 2026, `Sources/TellMacCore/Safety.swift` and `Runner.swift`):
  - A confirm-level command runs only with a `Confirmation` value. Its initializer is private: only reading a real key press from the terminal makes one, and a click will be added with the app. Nothing that hears speech can produce one.
  - Hands-only commands can only open a place or explain. The command-list check (`tellmac check`, unit tests) refuses anything else.
  - Spoken values are passed as arguments, never put into a program path, a shell or AppleScript source. Values starting with "-" and out-of-range numbers are refused.

## D-008 · Speech engine: Apple SpeechTranscriber
- **Date:** 12 Dec 2026 · **Decided by:** the user ("go with apple speechtranscriber")
- **What:** TellMac turns speech into text with Apple's `SpeechTranscriber`, English (India), built into macOS.
- **Why** (F-011):
  - It got 32 of 32 of the user's commands right, in 63 ms, using 28 MB.
  - It needs no third-party code and no models of TellMac's own.
  - The alternatives measured were slower (Whisper), missed a command (Parakeet v2), or both (Parakeet streaming).
- **Later:** let the user swap between engines (user: "we can alter add support for swap in options bw these models"). The comparison tool already has Parakeet and Whisper adapters ([bench/speech](bench/speech/)). The downloaded models (about 2 GB in `~/Library/Caches/TellMac/models`) are kept for that.

## D-009 · Live listening, first version: hold ⌥Space in a terminal command
- **Date:** 12 Dec 2026 · **Decided by:** the user. They chose the recommended options: the terminal command, and press first with always-on next.
- **What:**
  - `tellmac listen` runs in a terminal.
  - Hold ⌥Space, speak, let go: TellMac transcribes with Apple SpeechTranscriber (D-008), matches the command, and runs it with its safety level.
  - Confirm-level commands still need Return in that terminal; voice never confirms (D-007).
  - Nothing runs when nothing matches.
- **Why press-to-listen first:**
  - no commands triggered by background speech (videos, calls);
  - the microphone is on only while the key is held;
  - no cost when idle;
  - easy to measure.
  - ⌥Space needs no extra permission; holding a modifier key alone would need Input Monitoring for VS Code.
- **Next:** an always-listening mode with a wake word ("TellMac, …"), switched by "start/stop listening", measured for battery use and false triggers. The user asked whether TellMac should listen until switched off; this mode is the answer.
- **Proposed done-check:** the user says about 20 commands aimed at test apps. Recorded:
  - how many ran the right command;
  - the median time from releasing the key to the command starting;
  - that a confirm-level command waits for Return and that saying "yes" doesn't confirm it;
  - that an unknown phrase runs nothing.

## D-010 · Making listening dependable, before the LLM fallback
- **Date:** 12 Dec 2026 · **Decided by:** the user, after the second spoken test (10 of 16 matched; "not a very usable tool yet"). They chose the recommended options.
- **The microphone stays on** while `tellmac listen` runs, and only the last half-second before each press is kept. The microphone needs 150–180 ms to start (F-012), which cut off first words. macOS shows its orange microphone dot the whole time; audio outside presses is discarded at once.
- **Now (A):**
  - no lost first word;
  - recognize while the key is held;
  - tolerate small mishearings, strictly;
  - more phrasings from the user's tests ("close Mission Control", "show me my applications");
  - open files by name in the user's folders, with files that can run code shown in Finder instead.
- **Then (B):** the LLM fallback for free-form speech (BACKLOG). Which model is still to choose; macOS's on-device Foundation Models is a candidate.

## D-011 · Free-form speech: Apple's on-device language model
- **Date:** 12 Dec 2026 · **Decided by:** the user ("go ahead with apple's on-device model").
- **What:**
  - When the fast matcher doesn't recognize a sentence, Apple's on-device model (FoundationModels, macOS 26+, available on this Mac) turns it into a plan: one or more TellMac commands with their values.
  - Each step runs with its usual safety level (D-007). Once a plan works, the wording is saved so the next time is instant.
- **Why:**
  - Three spoken tests showed most misses were wording ("battery percentage") or small tasks ("open the new MrBeast video in YouTube"), not recognition.
  - The on-device model is private, free and needs no download.
  - The alternatives were a cloud model (API key, internet, sends speech text out, costs a little) and a local open model (1–2 GB download).
- **Proposed done-check:** every sentence that failed in the spoken tests, plus about 20 new natural or multi-step ones. Record how many come out as the right plan and how long the model takes; then the user tries it live.
- **Result so far (12 Dec 2026):**
  - On a frozen held-out set Apple's model got 22 of 32 (69%) in about 1.3 s, and about 1 in 6 sentences would have run something not asked for (F-013, T-010).
  - The user asked not to tune to known cases, and asked about a Parakeet-sized model instead. Still to decide: which model, and whether a model's plan must be confirmed before it runs.
  - `tellmac plan` works; live listening doesn't use the model yet.

## D-012 · Try a small trained model: FunctionGemma 270M, trained on this Mac
- **Date:** 12 Dec 2026 · **Decided by:** the user.
- **Why:**
  - Apple's general 3B model got 22 of 32 held-out sentences right, and about 1 in 6 would have run something not asked for (F-013).
  - The user asked for a Parakeet-sized model rather than a large one, and not to tune to known cases.
- **What:**
  - Fine-tune Google's FunctionGemma (270M, built for turning sentences into function calls) on TellMac's commands with Apple's MLX (`mlx-lm`, LoRA) on this Mac.
  - Compare it with Apple's model on the frozen 32 held-out sentences.
  - The Google Colab CLI is the fallback if training here is too slow.
- **Training data, following published practice** (ToolACE, arXiv 2409.00920; "Linguistic and Argument Diversity in Synthetic Data for Function-Calling Agents", arXiv 2601.17829):
  - the command and its values first, then varied natural sentences for it;
  - near-duplicates removed, and every example checked by TellMac's own validator;
  - explicit "no command" examples;
  - the right command shown among similar ones;
  - multi-step examples.
  - Real human wording and "no command" examples come from Amazon's MASSIVE (CC BY 4.0) and Google's mobile-actions (CC BY 4.0).
  - The test sentences, and anything close to them, stay out of training.
- **Approved downloads** (about 1–1.3 GB, all in `~/Library/Caches/TellMac`):
  - `mlx-lm` with its training extras, in a separate Python environment;
  - `mlx-community/functiongemma-270m-it-bf16` (570 MB, Gemma licence);
  - MASSIVE 1.1 (40 MB; English kept);
  - google/mobile-actions (26 MB).
- **Result (12 Dec 2026):**
  - Trained on this Mac in about 10 minutes. On the frozen 32 sentences it got 25 right against Apple's 22, made 5 wrong actions against Apple's 7 (none dangerous), and took about 140 ms against 1.3 s (F-015).
  - Its confidence flags its wrong plans.
  - **Still for the user to decide:** use it in TellMac, how to run it from Swift, and whether low-confidence plans need a key press.

## D-013 · Run the trained model inside TellMac with mlx-swift; ask before unsure plans
- **Date:** 12 Dec 2026 · **Decided by:** the user ("sure mlx swift"; "sure" to the confidence rule).
- **What:**
  - **Running the model:** TellMac runs the trained FunctionGemma model (D-012) itself, through Apple's mlx-swift (Swift MLX) and its LLM library, in one process, with no Python at run time.
  - **When to ask:** a plan from the model runs at once only when the model is at least 95% confident (its lowest token probability) and no step is confirm-level. Otherwise TellMac shows the plan and waits for Return or a click; voice never confirms (D-007).
- **Why:**
  - One process, no 723 MB Python setup, shippable.
  - On the held-out sentences, every wrong plan the model made was ≤ 0.88 confident (F-015).
- **Build note:**
  - mlx-swift's README says SwiftPM can't compile its Metal shaders, and that Xcode (`xcodebuild`) can. Xcode 26.0.1 is installed but not selected, and its licence isn't accepted yet.
  - First try: `swift build` with the Command Line Tools, plus the compiled shaders (`mlx.metallib`) from the same MLX version (0.32.5, which mlx-swift 0.33.1 wraps), taken from the approved Python install.
  - Fallback: the user accepts the Xcode licence, and the build uses Xcode.
- **Packages approved by the user (12 Dec 2026):** mlx-swift, Apple's mlx-swift-lm (its LLM library), and Hugging Face's swift-transformers (reads the model's tokenizer). Building needs Xcode 27.2's Metal compiler (installed; F-018).
- **Model chosen:** the trained model merged into one folder and stored in 8-bit (304 MB): 25 of 32 held-out and 136 of 182 public requests right, at about 70 ms. Full precision (543 MB) got 25 and 139, at about 95 ms.
- **Result (12 Dec 2026):** built into `tellmac` (Sources/TellMacModel), with the same answers as Python and 58 ms per sentence in a release build. In `tellmac listen` it plans sentences the fast matcher doesn't know: 95%-sure plans run, others wait on the panel; learning happens only after real runs (T-013, F-018).
- **Fair test (user, 12 Dec 2026):** "can we get some commands from online?" Test requests are to come from independent public sources, frozen and labelled before any model runs on them. MASSIVE can't be used, because it was in the training data.

## D-014 · Notch panel first, then always-on listening with wake words
- **Date:** 12 Dec 2026 · **Decided by:** the user.
- **Notch panel (Dynamic-Island style), built first:**
  - Shows when TellMac is listening, what it heard, what it ran, and anything waiting for confirmation.
  - It never takes keyboard focus.
  - **Confirming:** click Run or Cancel, or press ⌥Return to run and ⌥Esc to cancel. TellMac grabs those keys only while a plan waits (at most 10 s). Voice never confirms (D-007). The user: "maybe later we should have customizable hotkeys".
- **Always-on listening, next:**
  - The microphone stays on (macOS shows its orange dot).
  - TellMac acts only on sentences that start with a wake word. The user wants both **"TellMac, …"** and **"Hey Mac, …"** ("2nd feels more natural").
  - Holding ⌥Space keeps working without a wake word.
  - **Done-check to include:** false triggers from background speech, and CPU and battery use.
- **Later, user's idea:** a real TellMac.app (menu bar, its own permissions), packaged as a .dmg once things work.
- **Result:** the panel is built and tested (T-011, F-016). Always-on is built and tested with macOS's voices (T-012, F-017): 12 of 12 wake words heard, 0 false triggers in 144 s. The first version failed (fragmented results) and was redesigned.

## D-015 · Conversation mode, app nicknames, carrying the verb, retraining
- **Date:** 12 Dec 2026 · **Decided by:** the user, after testing with their own voice ("its tiring to say hey mac always").
- **Conversation mode:** TellMac treats everything it hears as a command, with no wake word, until turned off.
  - **On:** "Hey Mac, keep listening", or ⌥⇧Space.
  - **Off:** "stop listening" / "that's all" / "thanks, that's it", the Stop button on the panel, ⌥⇧Space again, or automatically after 1 minute with no command.
  - While it's on, the panel stays visible as a "listening to everything" pill with a Stop button, and unsure plans still ask first (D-013).
  - Speech that isn't a command isn't written to the log.
- **App nicknames:** initials plus the last word ("VS Code" for Visual Studio Code), a few common names (Zoom, Settings), and a trailing "window" or "app" dropped ("the Chrome window").
- **Carrying the verb:** in "X and then Y", a short Y borrows the start of X: "open Safari and then YouTube" → open YouTube; "turn off Wi-Fi and Bluetooth" → turn off Bluetooth.
- **Retraining:** more varied "nothing fits" examples. The test part of MASSIVE stays out of training from now on, as a fresh test of "nothing fits". The public set has now been seen, so the new model needs a fresh set of real command requests as well.
- **End-of-speech pause:** adjustable with `--pause <seconds>`; default stays 0.75 s. The user said "sure" to 0.6 s in one message but left it out in the question, so it's an option for them to try.
- **Result (12 Dec 2026):**
  - Conversation mode, nicknames, carrying the verb and the battery answer on the panel are built (T-014).
  - Model version 2 halves wrong actions on unseen requests (MASSIVE 7.0% → 3.0%; fresh set 11 → 8) and is now the one TellMac uses (F-019).
  - In conversation mode, model plans under 50% and one-word non-commands are dropped quietly rather than asked about. That rule was added after the first live test, and is open for the user to change.

## D-016 · Typing text into fields
- **Date:** 12 Dec 2026 · **Decided by:** the user (all four options).
- **"Type …"** types what was said into the field that has the cursor. **"Press enter" / "send it"** submits, as a separate step.
- **"Type … in the search bar / prompt box / address bar"** finds that field in the front window through Accessibility, puts the cursor there, and types.
- **"Ask ChatGPT / Claude / Gemini …"** opens the app if it's installed (otherwise the website), finds the prompt box, types the question and sends it. Here sending is part of what was asked for.
- **Typing mode:** "start typing" sends everything said into the field as text, until "stop typing".
- **Safety:**
  - never types into password fields (Accessibility's secure text fields);
  - sending is never automatic, except in "ask …", which asks for it by name;
  - "send" alone (one word) isn't a command, so chatter in conversation mode can't press Return.

## D-017 · Pill design pass, after the functionality is done
- **Date:** 12 Dec 2026 · **Decided by:** the user ("sure that would be nice"; "after functionality is good").
- **All five ideas:**
  - a spring animation out of the notch;
  - a live sound-level wave while listening;
  - an icon for each kind of command;
  - a compact pill that expands for answers and questions;
  - macOS-matching colours and type.
- **Built (12 Dec 2026):** pictures in [docs/images/pill.png](docs/images/pill.png) and [docs/images/pill-no-notch.png](docs/images/pill-no-notch.png); TESTS T-017.
  - **Compact:** a black pill as tall as the notch, widened to both sides. An icon on the left; on the right the wave, a short result ("Opened Safari") or a Stop ✕. Used for:
    - listening (orange microphone);
    - conversation mode (purple speech bubbles) and typing mode (teal keyboard), each with Stop;
    - working (blue sparkles, pulsing);
    - results of up to 30 characters (green, with the command's icon);
    - "didn't catch that" (grey).
  - **Expanded:** drops below the notch with an icon badge, what was heard and the answer. Used for:
    - answers (anything with a "%", or longer than 30 characters);
    - errors (red);
    - questions (yellow hand, Cancel ⌥⎋ and Run ⌥↩ buttons).
  - **Movement:** springs out of the notch with a small overshoot (0.5 s) and shrinks back into it. Without a notch, it fades and grows from a small pill below the menu bar.
  - **The wave:** five bars following the microphone, measured against the room's level (`Listener.loudness`).
  - **Icons:** one per kind of command: by command where it matters (battery, mute, search…), else by group. All are SF Symbols.
  - **Look:** system font and colours throughout; buttons drawn as capsules for the dark pill, instead of the standard light buttons.
  - **What was heard (the user's choice, 12 Dec 2026, "words, then result"):** the compact pill hid the heard words. Now:
    - while TellMac works, the pill shows the words ("“Open Safari”"), for at least 0.8 s;
    - then the result replaces them;
    - when words were heard but nothing was done (no command, not confirmed), the pill opens up to show them, so a mishearing is visible.
  - **Live words while speaking (the user: "show how it would look … then go ahead"; then both styles as a setting):**
    - **Where:** the pill grows a caption line under the notch, at a fixed width (460 points with a notch, 400 without), so it doesn't jump as words come. Older words are cut off at the left.
    - **Two styles,** set with `tellmac settings caption words|intent` (or `--caption` for one session), and later in TellMac.app's Settings window:
      - `words` (the default): your words, without the wake word and fillers ("um", "uh");
      - `intent`: the command your words match so far ("→ Open Safari, then open youtube"), else your words.
    - The start of a wake word ("Hey") isn't shown, and a shorter version of the same words is ignored for half a second, so the caption doesn't flicker.
  - **How long things stay (the user, 12 Dec 2026: the conversation-mode on/off cards "stay for a long time"):**
    - mode changes say a few words, so they stay compact: "Sure, I'm listening", "Okay, stopped listening", "Sure, I'll type what you say", "Okay, stopped typing";
    - compact results go after 2 s;
    - an opened-up card stays 2.5 s plus reading time (0.045 s per character), at most 6 s, plus 1 s for errors (it was 6–8 s).

## D-018 · Clicking things inside a window
- **Date:** 12 Dec 2026 · **Decided by:** the user (all three ways; the recommended click method and safety).
- **By name:** "click Done", "press the Send button", "click the Downloads link". TellMac finds a button, link, tab, checkbox or list item by its label through Accessibility.
- **By position:** "open the top note on the left", "click the second result", "open the first email". It picks an item from a list, table or sidebar by order and side.
- **Numbers on screen:** "show numbers" puts numbered badges on everything clickable in the front window, as Voice Control does. "Click 7" (or just "7" while they show) clicks one; "hide numbers" removes them.
- **How it clicks:** an Accessibility press first (the pointer doesn't move); if the element can't be pressed, a real click at its centre, with the pointer put back.
- **Risky buttons** (Delete, Send, Erase, Empty Bin and the other words of the menu rules, D-007): asked about on the panel first, confirmed by a click or ⌥Return, never by voice. Hands-only words are refused.
- **Built (12 Dec 2026):** five commands in a new "clicking" group: click-named, click-position, show-numbers, hide-numbers and click-number (FINDINGS F-021, TESTS T-016).
  - **Which list "the first …" means:** the list named like the thing said ("note" → a list described as Notes); else the list on the side said; else the largest list. On a web page: its links in reading order, without the page's top 64 points (the header) and, unless "on the left" is said, its left column.
  - **Badges** stay a minute, or until a click by number or "hide numbers". While they show, a number alone ("seven") clicks.
  - **`tellmac run click-number`** without badges numbers the items the same way, for testing.
- **Changed after the user's tests (12 Dec 2026, T-018):**
  - **Badges:**
    - they belong to the app they were made for, and go away as soon as another app comes in front or that app quits;
    - they also go away after any click, when conversation mode ends, on "hide numbers", or after a minute;
    - each badge draws its own number, so "12" is never cut to "1";
    - they're numbered in reading order: top to bottom, then left to right.
  - **Headings in lists are skipped when counting.** A row holding one line of text that is clearly shorter than most rows, in a list where most rows hold more, is a heading ("Previous 7 Days", "October" in Notes).
  - **Positions said as a number:** "note one", "email 3 on the left". Also "move to the first note" and "the top left note" (position, side, thing).
  - **Names found more loosely:**
    - symbols said as words ("H=40" ↔ "H equal to 40");
    - units written short ("centimetre" ↔ "cm");
    - kinds of thing left out ("… note", "… playlist");
    - words spelt or sounding nearly the same ("Duranda" ↔ "Dhurandhar");
    - at least two thirds of the spoken words must fit a label.
  - **More ways to ask for the badges:** "show me number badges", "what can I click".
- **Changed after the user's third test (12 Dec 2026, T-019):**
  - **"Open <name>" clicks something in the window in front.** When a sentence starting "open", "go to", "show", "select", "choose" or "switch to" matches no command, TellMac looks in the front window for a label holding every spoken word, and clicks it if there is one. Otherwise the sentence goes to the command model as before. Every word is required because "open …" could mean many things.
  - **Row labels hold all their text** (up to 10 pieces), so a note's title is in its label, not just its picture's description, date and first word.
  - **New command "press a key":** "press escape", "click escape", "hit tab", the arrows, Space, Page Up/Down, Home, End. Only harmless keys; Return stays "press enter".
- **Changed after the user's fourth test (13 Dec 2026, T-020):**
  - **A column of similar items is a list,** even when the app doesn't call it one (WhatsApp's chats). The test: at least 3 items with about the same left edge, width and height, each just below the one before. "The first chat" is its first item; "on the left" picks the leftmost column.
  - **"Escape" on its own** presses Escape.
  - **Look again (F-025):** when a window shows almost nothing to Accessibility (4 items or fewer), TellMac switches on what makes apps built on Chrome's engine fill it in (AXManualAccessibility, AXEnhancedUserInterface), waits 0.8 s and looks again. This also applies to finding text fields. Window moves switch AXEnhancedUserInterface off while they run, as Rectangle does, because with it on these apps fight the move.

## D-019 · First-run setup (proposed 13 Dec 2026; approved 17 Dec 2026)
- **The user:** "apps like raycast hv … setup pages … can we do that". The research is FINDINGS F-026.
- **Six steps,** in the pill's dark style; pictures in [docs/images/setup/](docs/images/setup/) (`tellmac setup-preview`):
  1. **Welcome:** the pill showing live words, the tagline, "Setup takes about 2 minutes".
  2. **Permissions:** Microphone and App control (Accessibility), plus the menu-bar icon (optional).
     - Each row has a reason saying when it's used, and Allow becomes "✓ Allowed".
     - Allow shows the system prompt first, or opens the exact System Settings page.
     - Checked every half-second and whenever TellMac comes to the front, with a real test call; TellMac comes back to the front once it's granted.
     - Continue waits for both and says why.
     - It handles macOS 27.3's new System & App Protection Override page.
  3. **Models:** Apple's speech model, then TellMac's command model with a progress bar. You can continue while the command model downloads: built-in phrases work until it's done.
  4. **Microphone test:** a live wave and live words, and the input device.
  5. **Shortcut and wake word:** ⌥Space (press it to test; change it), a switch for "Hey Mac" with its privacy note, and the conversation-mode tip.
  6. **Try it:** three commands ticked off as you say them, open at login (on), and "TellMac lives in the menu bar".
- **Screen Recording** is asked only when a screenshot command is first used.
- **Built (18 Dec 2026, T-040):** the live window in TellMac.app (`Sources/TellMacApp/SetupWindow.swift`), with the screens in `Sources/TellMacCore/SetupViews.swift`. Pictures of both appearances are in docs/images/setup/ (`-light` for light).
  - **When it opens:** at the first launch; at the permissions step when a permission has gone missing; and from the menu's "Set Up TellMac…".
  - **Each step turns on only what it needs:**
    - the permissions are checked twice a second and when TellMac comes to the front;
    - the models step installs Apple's speech model with its progress, and loads the command model;
    - the microphone test listens to one sentence, with the talk keys off;
    - the shortcut step turns on ⌥Space and "Hey Mac";
    - Done starts everything; closing the window early does too.
  - **Defaults as in the approved pictures:**
    - "Hey Mac" is on; it takes effect at the shortcut step;
    - open at login is on; it takes effect at Done.
  - **Different from the pictures:**
    - no "Change" for the shortcut yet: it's always ⌥Space;
    - the microphone line links to Sound settings instead of a picker;
    - the command model isn't downloaded yet (D-023): the step shows "Ready" when it's in `~/Library/Caches/TellMac/models`, and "Not yet" when it isn't;
    - App control: macOS's alert the first time, System Settings after that;
    - the menu-bar row checks whether the icon is on screen.
  - **Not checked:** macOS 27.3's new page for app control (this Mac runs 27.2.1).
- **The user's answers (17 Dec 2026):**
  - light and dark, following the system's setting ("both"): built 18 Dec 2026, with white cards on TellMac's white in light;
  - signing: the user asked whether there's a way around the $99; the free routes and their limits are in FINDINGS F-036. Then: self-signed for now (D-023).
  - building it: the user chose "setup screens from the start": TellMac.app's first version has this setup (D-023).

## D-020 · Brand: two quote marks, black and Signal orange
- **Date:** 13 Dec 2026 · **Decided by:** the user ("sure B"; then, about the first near-black: "would a black be better?").
- **The mark:**
  - two curved quote marks, the first white and the second Signal orange, on a black icon;
  - they stand for what you say: the pill shows the words it heard in quotes, and the second mark is lit, as the pill is when it hears you.
- **Colours:**
  - Black `#000000`, the same black as the pill;
  - Graphite `#1C1C1F` for windows;
  - White `#F5F5F7`;
  - Signal `#FF9F0A`, the one accent and the pill's listening colour.
  - The colours with meanings (green for done, the pill's state colours, D-017) stay.
- **Files and rules:** [docs/brand/](docs/brand/): the icon in every size, the menu-bar template, the mark, and how they're made.
- **Applied:**
  - the first-run setup screens (D-019): orange buttons and current step, neutral icon tiles, the icon on the welcome step, and a light-grey backdrop for the pictures;
  - the README shows the icon;
  - the pill and hero pictures (panel-preview) are drawn on the same light-grey backdrop. The build session did this on the marketing session's suggestion (commit dfc461e); the user hasn't been asked about it separately.
- **Considered and turned down by the user:**
  - **Round 1:**
    - a T built from the notch pill: "looks phallic";
    - a speech bubble with a command prompt: "looks like every messenger";
    - a sound wave that turns into a tick: "ok but not great", too close to SpeakType.
  - **Round 3:** a Mac screen with the notch, and a pointer with voice arcs. The user had asked for marks as clean and well made as a good favicon.
- **First black:** a near-black `#111113`, which looked blue next to the orange. The icon file also rendered it bluer (13, 13, 22), because the shadow filter worked in linear colour; the filter now works in sRGB.
- **Not decided:** a lettered name in an open-licence font.

## D-021 · Multi-step tasks (13 Dec 2026)
- **Decided by the user:** "the planner need to be made better for compound and sequential tasks?". Of four parts proposed, the user chose A, B and C, in that order. D (open-ended goals that look at the screen between steps) is later.
- **A. Run steps reliably (built 13 Dec 2026, T-024):**
  - **Wait for the real state** instead of a fixed 0.6 s pause between steps (`Readiness`):
    - after opening or switching to an app: until it's in front with a window;
    - after opening a site or a search: until the browser is in front and the page says it has loaded, or its title stops changing;
    - after opening a folder: until Finder is in front;
    - otherwise 0.3 s;
    - at most 12 s, then the rest of the plan is skipped, with the reason.
  - **Pinned to the plan's app:** after a step brings an app forward, later steps that act on "the app in front" run only if that app is still in front, never whichever app happens to be there.
  - **On the pill:** "2 of 3 · Click the first chat" while a plan runs; a failure says which step stopped it and why.
  - **`tellmac model "<sentence>" --run`** runs a plan from the terminal with the same waits.
- **B. Understand compound sentences better (built 15 Dec 2026, T-025):** a step planner in the matcher (`Matcher.compoundPlan`), used by `tellmac listen` before learned sentences and the model, so it works without the model loaded.
  - **Splitting:** at commas and at "and", "then", "after that", "also". Not at "next", which starts commands ("next desktop").
    - "Lock the screen after turning off Bluetooth" runs in the right order: Bluetooth first.
    - Parts that are only fillers ("uh", "wait", "Hey Mac") are dropped.
  - **Words that point back:**
    - "it / this / that": the app the last step was about ("open Music and hide it" → hide Music);
    - "there / here": where the last step went;
    - "a new one": the thing the last step named ("close this tab and open a new one" → new tab);
    - "open Safari on the left" is two steps.
  - **Not split when it shouldn't be:** a whole-sentence match gives way to steps only when every step is a command on its own. "Click the search bar and type cats" splits; "search for salt and pepper shakers" and "type rock and roll" don't.
  - **Borrowing a verb:** a short part matches on its own before borrowing the previous verb ("open the first note and scroll down" is a scroll).
  - **App names:** little or generic words ("the", "desktop", "next") no longer match the start or end of an app's name.
  - **Still to do, in part C:** giving the model the previous step as context; the model has to be trained for it.
- **C. Retrain the model (version 3):** after B. Version 2 had 8,772 examples:
  - about 22 sentences per command;
  - 891 two-step requests and no longer ones;
  - none of the commands added since (typing, clicking, scrolling, keys, settings pages);
  - 270 real-speech sentences.
  Version 3 aims for 60–100 varied sentences per command, a few thousand two- to four-step requests, versions with fillers and restarts, and about a quarter "nothing fits". Roughly 20–30k examples, judged on the held-back test sets.
  - **Updated after the user's questions (14–15 Dec 2026):**
    - Build the full pool from real public commands (F-031), then train two sets and keep the better:
      - **balanced:** ~30k examples, about 150 per command;
      - **large:** ~70–80k examples, about 500 per command.
    - **Both are trained on a free Colab T4 with the same code and settings** (the user: "why not use colab only"), so only the data differs. The Mac stays free; its MLX training is the fallback if Colab has no GPU. Checkpoints are saved during training and downloaded as it goes. The result is converted to 8-bit MLX and tested on the Mac like version 2.
    - Both are judged on the held-back test sets and the part-B multi-step set.
    - Sources: OmniACT, AndroidControl, MASSIVE, OVOS intents and mobile-actions; not Android in the Wild, which has no licence.
    - Paraphrases from FreeInference (DeepSeek and Qwen), one request at a time, nothing personal sent.
    - The user's own logs are never used.
  - **Result (16 Dec 2026):** after five trainings (F-032 to F-034), the balanced set with 40% "nothing fits", near misses, and no "nothing fits" lines that are screen-brightness or sound commands (`balanced4`) is TellMac's model (the user: "do 1 sure"). It turns down far more requests it can't do than version 2, and when it fails it mostly does nothing. The everyday brightness and battery wordings moved to the fast matcher (T-030). No fifth round for now: training noise is about as large as the last changes (F-034).
  - **Changed (17 Dec 2026):** TellMac's model is `balanced3`. With the everyday wordings in the fast matcher (T-030, T-031), it is ahead on the large sets never trained on (MASSIVE, and OVOS's test file) and makes the fewest wrong plans (F-035). The user asked which would be better and went with Claude's recommendation.
  - **Kept (17 Dec 2026):** after the live test (T-035) Claude first suggested balanced4, then, with the test's wordings in the fast matcher (T-036), recommended keeping balanced3: the two are level on real requests, and balanced3 makes half the wrong plans on everything else (F-037). The user: "ok".

## D-022 · After the tenth live test: "it", the help answer, simple replies (17 Dec 2026)
- **Decided by the user,** from Claude's options after the live test (T-035).
- **"It" follows the last thing changed** (Claude's recommendation): within 30 s of a brightness change, "turn it up / down [a little]" changes the brightness. Otherwise, and whenever the sound is named ("make it louder", "turn the volume down"), it means the volume.
  - Why: in T-035 the user said "Can you turn the brightness up?", then "Turn it down a little", meaning the brightness; the model guessed scroll down.
  - Built: `Matcher.itMeans` and the last change in `tellmac listen` (volume or brightness, and when). Unit test: `itFollowsTheLastChange` (T-037). Not yet tried live.
- **The help answer** (the user chose a short pill and the full list): "what can you do" shows "Try “open Safari”, “turn it up”, “put it on the left”" on the pill. The terminal lists every command as a plain example sentence, by group ("Sound: turn the volume up a bit · mute the sound · …"), the same examples as `tellmac samples`. Before, it printed every phrase pattern, brackets and all.
- **Simple replies** (Claude's recommendation): "are you there?", "can you hear me?", "are you working?", "is this working?", "hello" → "Yes, I'm listening." on the pill; nothing else runs. "Thanks" still ends conversation mode.
- **Misheard words** ("the transcript isn't working very well": the user meant words heard wrong, such as "TellMac" heard as a name and "better" read as battery): not changed yet; the options are in BACKLOG.

## D-023 · TellMac.app and its .dmg (17 Dec 2026)
- **Decided by the user,** from Claude's options:
  - **Order:** the first-run setup (D-019) from the start, then signing and the .dmg.
  - **Signing:** self-signed for now (F-036). A code-signing certificate goes in the user's login keychain, added with the user's OK at that step. It keeps the Microphone and Accessibility permissions across rebuilds. A Developer ID comes later, for sharing widely.
  - **The command model:** first, downloaded at setup from Hugging Face. **Replaced on 18 Dec 2026 by D-024:** it comes inside the app.
- **Plan (Claude):**
  1. **Shared code:** the listening session moves from the `tellmac` tool into a library (`TellMacListen`) used by both. `tellmac listen` keeps its options and terminal output.
  2. **TellMac.app:** a menu-bar app, with no Dock icon and the brand's icon and menu-bar template. Its menu: listening on or off, conversation mode, setup, quit. `scripts/make-app.sh` builds and assembles it with SwiftPM, so there's no Xcode project.
  3. **The first-run setup window,** live, light and dark (D-019).
  4. **Self-signed signing, then the .dmg** (`hdiutil`, part of macOS).
- **Built so far (17 Dec 2026):**
  - step 1, the shared code (T-038);
  - step 2, the app (T-039). The bundle identifier is `app.tellmac.TellMac`. macOS keeps permissions by identifier and signing certificate, so neither should change. The app needs macOS 26 and is signed with the hardened runtime, with entitlements for the microphone and System Events, ready for notarization later.
  - step 3, the setup window (T-040, D-019). The menu and the window read one shared engine (`Sources/TellMacApp/Engine.swift`), so they never disagree.
  - step 4, signing and the .dmg (18 Dec 2026, T-041):
    - **The certificate:** the user said "sure", asked what it means for them and their keychain, then "ok go ahead and sign it". It is "TellMac Self-Signed": RSA 2048, valid to 2036, for code signing only. It isn't a certificate authority and isn't marked trusted. It lives only in the user's login keychain, and only `codesign` may use its key ("Always Allow").
    - **What it gives:** macOS's designated requirement is now `identifier "app.tellmac.TellMac" and certificate root = H"9945…4ba9"`, the same for every build, so permissions survive rebuilds and updates. Gatekeeper still warns on other Macs (F-036).
    - **If the certificate is lost,** later builds are a new app to macOS, and everyone allows TellMac once more. A password-protected backup is worth making. **Made on 18 Dec 2026** (the user: "do it"): a .p12 with this one certificate and its key, protected by a password the user chose in macOS's own dialog. It's kept on the user's Mac, outside the repo.
    - **The .dmg:** `scripts/make-dmg.sh` makes it, with the app and a link to Applications, signed the same way.

## D-024 · The command model comes inside the app (18 Dec 2026)
- **Decided by the user:** "can we package the model and make dmg and have option to download non default model like speaktype allows and only those improved versions go to hf for download if we ever do that". They then asked whether shipping with the model or without is better. Claude recommended with it, for the reasons below.
- **Why inside:**
  - the model is trained on the app's own command list, so the two change together anyway;
  - nothing to download at setup, and it works offline;
  - TellMac still makes no network requests of its own, so the README's privacy line stays true;
  - nothing needs publishing.
- **The cost:** the app grows from 47 MB to about 350 MB, and the .dmg is about 300 MB: 8-bit weights barely compress.
- **How:**
  - `scripts/make-app.sh` copies the model (`CommandModel.defaultName`) into `TellMac.app/Contents/Resources/Models`, with `NOTICE.txt`, the notice the Gemma Terms of Use ask for;
  - the app loads it from there first (`CommandModel.defaultFolder`), and the `tellmac` tool still uses `~/Library/Caches/TellMac/models`;
  - the setup's models step says it "comes with TellMac", and the self-test fails if the model isn't inside.
- **Later, if ever:** optional or improved models to download, as SpeakType offers. Only those would go to Hugging Face, and only with the user's OK then. The default stays built in.

## D-025 · A public repository, under the GPL-3.0 (18 Dec 2026)
- **Decided by the user:**
  - the repository goes in the user's GitHub organization. The other owners don't push unless the user asks;
  - public, after a scan of the whole history (T-042);
  - commits use the user's GitHub "noreply" address instead of their personal email, rewritten before the first push;
  - the licence: **GPL-3.0** ("sure", from Claude's options: GPL-3.0 recommended, MIT, Apache-2.0, or none).
- **What the GPL means here:** anyone can use, change and share TellMac. Anything they distribute that's built on it must be GPL too, with its source, so no closed copy can be sold. The user owns the code, so they can still release their own versions however they like.
- **Not under the GPL:**
  - the command model, which is under the Gemma Terms of Use (`app/NOTICE.txt`);
  - the name and the icon.
- **`LICENSE`** is the official text, byte for byte: SHA-256 `3972dc97…b36986`, the same as gnu.org's `gpl-3.0.txt`. It was copied from GNU coreutils' copy on this Mac.

## D-026 · A one-page website, served by Vercel (18 Dec 2026)
- **Decided by the user:**
  - a website for downloading, on Vercel, for its memorable free address (`tellmac.vercel.app`, free when checked on 18 Dec 2026);
  - in this repository, in `site/` ("ig shouldnt be an issue");
  - a short animation of how the pill works;
  - the footer credits the user by name ("sure"), as the README does;
  - no price on the page, neither "free" nor a price ("no need to say either");
  - the design: "rest is all fine". The user turned down one detail, a badge with a glowing dot above the headline ("makes it look ai gen"). The version moved to the line under the Download button.
- **Claude's recommendations, accepted:**
  - plain HTML and CSS, with no framework, outside fonts, cookies or analytics, to match TellMac's privacy promise;
  - the brand's colours, in light and dark;
  - the animation drawn in HTML rather than a video: sharp at any size, a few KB, and it follows the theme;
  - generic windows, not any app's real interface;
  - simple drawn icons, not SF Symbols, whose licence is for Apple platforms' apps.
- **The Download button** links to `releases/latest/download/TellMac.dmg`. So each release also carries the .dmg under that plain name (the developer guide's release steps).
- **Before announcing it:** someone on another Apple silicon Mac should go through download, Open Anyway and the setup.
- **Live on 18 Dec 2026 at https://tellmac.vercel.app.** It's a Vercel project named `tellmac` in the user's Hobby account, built from `main` with root folder `site` and the preset "Other" (no build). Each push to `main` updates it.

## D-027 · A talk key you can change (18 Dec 2026)
- **Why:** Raycast's default hotkey is also ⌥Space (F-026), so with Raycast installed, holding ⌥Space opened Raycast rather than TellMac. ChatGPT's Mac app may use it too (not checked).
- **Decided by the user:**
  - which keys: **a modifier plus a key** ("Modifier + key (Recommended)"), rather than also allowing one modifier held alone, such as the right ⌥ or Fn. Holding a modifier alone would need macOS's Input Monitoring permission and a seventh setup step;
  - where to change it: **the menu opens the setup's shortcut step** ("Menu opens setup step (Recommended)"), rather than a recorder inside the menu. It moves to the Settings window once there is one.
- **The rules** (`Sources/TellMacCore/TalkKey.swift`):
  - ⌃ or ⌥ must be held; ⌘ may be added. ⌘ alone isn't allowed: it would take that shortcut from every app;
  - ⇧ isn't allowed: conversation mode is always the talk key plus ⇧;
  - refused, each with a reason in plain words:
    - ⌥↩ and ⌥⎋, which answer TellMac's questions (D-007);
    - ⌥ with a letter, digit or punctuation key, which types a character (é, ß);
    - ⌥ with an arrow or Delete, which moves or deletes by word while typing;
    - macOS's own shortcuts: the ones turned on in System Settings → Keyboard Shortcuts (Spotlight, input sources, Mission Control and others), and a few in every app's menus (Emoji & Symbols, Force Quit, Lock Screen).
  - **A key another app already has** is found by trying it: if macOS won't let TellMac register it, the old key stays and the setup says so. If the other app catches the key first (Raycast does), pressing it opens that app instead and nothing is recorded, which also shows it's taken.
  - **⌥Space stays the default.**
- **How it's changed:**
  - In the setup's shortcut step, **Change…** waits for the new key. The modifiers being held show as pressed keycaps next to an empty dashed key. Esc or Cancel stops without changing anything. Pictures: `docs/images/setup/5-shortcut-change.png` and its light version.
  - In the menu, **Change Talk Key…** opens that step and starts waiting straight away.
  - From the terminal: `tellmac settings talk-key ctrl+opt+t` (US key names, as in `Keys`), checked by the same rules. TellMac.app and `tellmac listen` use it the next time they start.
- **What follows the key:** conversation mode (the key plus ⇧), the setup's keycaps, the pill's messages ("Too short: hold ⌃⌥T while you speak"), the menu's status line and Conversation Mode shortcut, and `tellmac listen`'s messages.
- **Saved** in `settings.json` as `talkKey`: the key's position, its modifiers, and the label printed on it. A missing or broken value, or one the rules no longer allow, falls back to ⌥Space.
- **Not changed:** the confirm and cancel keys, ⌥↩ and ⌥⎋. The backlog item asked for those too; they're taken only while a question is open, so they clash with nothing for long.

## D-028 · Fixes from the demo-video rehearsal (19 Dec 2026)
The marketing session's rehearsal found four problems. The user chose each fix, from Claude's options:
- **Everyday wordings: "Matcher + true examples (Recommended)".** The model stays balanced3, which makes the fewest wrong plans (D-021, F-035). The everyday wordings it turned down go to the fast matcher, and "I want to", "I'd like to", "I need to", "let me" and "can I" count as polite openings (F-038, T-046). Not chosen: switching back to version 2 (20 of 26 everyday wordings, but about three times the wrong plans), or only changing the examples. Every example sentence on the README and the website is now checked by a unit test.
- **The confirm question: "Plain lines (Recommended)".** It says what will happen in plain words, not which menu item or key TellMac presses (T-047). Each confirm-level command that isn't built in has a `confirm` line, and `tellmac check` requires one. Not chosen: the title alone ("Empty the Bin?") with no second line.
- **Side by side: "Open it and wait (Recommended)".** An app that's closed is opened, and one with no window is asked for one, as clicking its Dock icon does; TellMac waits up to 5 s (T-048). Not chosen: only a clearer error.
- **"The search bar" in a browser: "Skip the address bar (Recommended)".** It means the page's search field; the address bar only when "address" or "URL" is said (T-049). Not chosen: leaving it for later.

## Open, not decided
- **Architecture.** [docs/research.md §3](docs/research.md#3-architecture-sketch-proposal-not-decided) is a proposal only.
- **Name of the menu-lister command.**
