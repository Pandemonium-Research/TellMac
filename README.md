# TellMac

Say what you want, and your Mac does it.

TellMac turns a spoken command into an action on a Mac. Commands it already knows are matched on the device and run straight away. A new task goes to an LLM once, and the result is saved as a new fast command, so the set of instant commands grows with use.

**Status:** Mac only, written in Swift.
- **Part 1 is done:** `tellmac-menus`, a command-line tool that lists an app's menu items (results in [FINDINGS.md](FINDINGS.md), F-005 and F-006).
- **Part 2 is built:** `tellmac`, which runs the 160 starter commands by name, with the safety levels built in (D-007). 125 are verified on this Mac (TESTS.md T-005). The 8 confirm-level ones (restart, empty the Bin and others) have only been dry-run.
- **Part 3 (speech to text) is under way:**
  - Done: a matcher that turns recognized text into a command, and a comparison of 8 speech engines on TellMac's commands ([bench/speech](bench/speech/), FINDINGS.md F-011).
  - On the user's own voice, Apple's built-in recognizer got every command right in 63 ms.
  - Engine chosen: Apple SpeechTranscriber (DECISIONS.md D-008).
  - Live listening: `tellmac listen` (hold ⌥Space), made dependable over three spoken tests (D-010):
    - the first word is kept;
    - recognition runs while the key is held (about 50–130 ms after letting go);
    - small mishearings are tolerated;
    - desktops switch with real ⌃←/⌃→.
  - **In progress: understanding free-form sentences** (D-011, D-012):
    - Apple's on-device model got 22 of 32 held-out sentences, with some confidently wrong actions (F-013).
    - Google's FunctionGemma 270M, trained on TellMac's commands on this Mac in about 10 minutes, got 25 of 32 in about 140 ms each (F-015).
    - It now runs inside `tellmac` (mlx-swift, D-013), 8-bit, about 60 ms per sentence. Version 2 (D-015) was retrained with more "nothing fits" examples, and wrongly picks something on everyday requests TellMac can't do 3.0% of the time instead of 7.0%, and gets 53 of 58 fresh published requests right (F-019). Sentences the fast matcher doesn't know go to it. Plans at least 95% sure run; others wait on the panel for a click or ⌥Return (T-013).
  - **Notch panel (D-014, D-017):** `tellmac listen` shows a black pill that springs out of the notch.
    - **Compact,** like the notch widened, while listening (with a live sound wave), working, in conversation or typing mode (with Stop), and for short results ("Opened Safari").
    - **Expanded** for answers, errors, questions, and for words heard that no command matched. Confirm-level commands are confirmed there by a click or ⌥Return.
    - **What it heard** shows while it works, for at least 0.8 s, before the result replaces it.
    - **Live words** appear under the notch while you speak: your words without "Hey Mac" and "um" (the default), or the command they match so far: `tellmac settings caption intent`.
    - Each kind of command has its own icon.
    - Without a notch, it floats below the menu bar.
    - Pictures: [with a notch](docs/images/pill.png), [without](docs/images/pill-no-notch.png).
  - **Typing (D-016):**
    - "type …" types into the field with the cursor;
    - "type … in the search bar / prompt box / address bar" finds the field first;
    - "press enter" or "send it" submits;
    - "ask ChatGPT / Claude / Gemini …" asks an assistant;
    - "start typing" … "stop typing" types everything you say.
    - Password fields are never typed into.
  - **Clicking inside windows (D-018):**
    - "click Done", "press the Send button", "click the Downloads link": by name;
    - "open the top note on the left", "click the second result", "open the first video": by position;
    - "show numbers", then "click 7" (or just "seven"): numbered badges on everything clickable, like Voice Control.
    - Risky buttons (Delete, Send, Erase…) are asked about on the panel first; voice can't confirm them.
    - `tellmac targets <app> ["<command>"]` shows what would be clicked, without clicking.
  - **Conversation mode (D-015):** press ⌥⇧Space or say "Hey Mac, keep listening". Everything you say is then a command, with no wake word, until you say "that's all", click Stop on the panel, press ⌥⇧Space, or a minute passes with no command.
  - **Always-on (D-014):** `tellmac listen --wake`, or say "start listening". Say "Hey Mac, …" or "TellMac, …" without touching the keyboard; "Hey Mac, stop listening" turns it off. In tests, 12 of 12 wake words were heard and nothing triggered in 144 s of everyday speech (T-012).
- The rest of the design is not decided.

- [`DECISIONS.md`](DECISIONS.md): what has been decided, by whom and why.
- [`FINDINGS.md`](FINDINGS.md): measurements and published facts, each with its source.
- [`BACKLOG.md`](BACKLOG.md): possible next parts, not prioritized.
- [`TESTS.md`](TESTS.md): every check run so far, how to repeat it and its result.
- [`docs/command-survey.md`](docs/command-survey.md): which commands Voice Control, Raycast, Talon, Rectangle, Atticus and Alfred offer.
- [`docs/starter-commands.md`](docs/starter-commands.md): the approved starter command list, with safety levels, and what changed while building it.
- [`docs/research.md`](docs/research.md): what exists already, where Mac actions come from, a first architecture sketch and the name check (12 December 2026).
- [`tests/language-benchmark/`](tests/language-benchmark/): the start-up and memory benchmark behind the choice of Swift.
- [`tests/menu-catalog/`](tests/menu-catalog/): the Part 1 check, the probe scripts and their results.
- [`tests/TellMacCoreTests/`](tests/TellMacCoreTests/) and [`tests/starter-commands/`](tests/starter-commands/): the Part 2 unit tests and command checks.
- [`bench/speech/`](bench/speech/) and [`tests/speech/`](tests/speech/): the Part 3 speech engine comparison and its results.
- [`tests/planner/`](tests/planner/): the sentences for testing free-form understanding (a frozen held-out set and a development set) and results.
- [`training/`](training/): training data patterns and scripts for the small FunctionGemma model (D-012), with how the data is made.

## Building

TellMac needs **Xcode 27.2** with its Metal Toolchain (for the command model, D-013; setup in FINDINGS.md F-018). Either pass Xcode to each build, as below, or select it once with `sudo xcode-select -s /Applications/Xcode.app`.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
```

The command model's files live in `~/Library/Caches/TellMac/models` and are made with the steps in [training/README.md](training/README.md).

## Part 1: list an app's menu items

```sh
swift build -c release
.build/release/tellmac-menus --app Safari   # by name or bundle id; the app must be running
.build/release/tellmac-menus                # the app in front
```

It needs the Accessibility permission for the app you run it from (System Settings → Privacy & Security → Accessibility).

## Part 2: run the starter commands

```sh
swift build
.build/debug/tellmac list                      # every command: id, safety, status, first phrase
.build/debug/tellmac show set-volume           # one command and every way to say it
.build/debug/tellmac run set-volume n=40       # run it; slots are name=value
.build/debug/tellmac run empty-trash --dry-run # say what would happen, change nothing
.build/debug/tellmac run left-half --in Safari # bring an app forward first; act only if it's still in front
.build/debug/tellmac check                     # check the command list for mistakes
.build/debug/tellmac discover                  # apps, Settings panes and Shortcuts on this Mac
.build/debug/tellmac match "open safari"       # which command a sentence means (Part 3's matcher)
.build/debug/tellmac samples                   # one example sentence per command
.build/debug/tellmac listen                    # hold ⌥Space, say a command, let go; shows the notch panel (--dry-run, --no-panel)
.build/debug/tellmac listen --wake             # also always-on: "Hey Mac, open Safari" / "TellMac, …"
.build/debug/tellmac try-confirm --panel       # try the panel's confirm question; runs nothing
.build/debug/tellmac panel-demo                # every kind of pill, live on screen (45 s); runs nothing
.build/debug/tellmac panel-preview <folder>    # pictures of every kind of pill, drawn off screen
.build/debug/tellmac plan "open safari and go to youtube"   # free-form sentence → commands (Apple's model); --run to run
.build/debug/tellmac plan-test tests/planner/heldout.tsv     # score the model on the frozen held-out sentences
.build/debug/tellmac learned                    # sentences learned from the model; forget "<sentence>" removes one
.build/release/tellmac model "what's the battery percentage"   # the trained command model: plan and how sure it is
.build/release/tellmac model-test tests/planner/public.tsv     # score it on a test set (build with -c release first)
.build/release/tellmac listen --wake           # fastest: the release build runs the model in about 60 ms (--no-model to leave it out; --pause 0.6 for a shorter end-of-speech pause)
tests/run-unit-tests.sh                        # unit tests (works with only the Command Line Tools)
```

- **Safety levels:**
  - **run** commands run at once.
  - **confirm** commands (force quit, quit all, restart, shut down, log out, empty the Bin, move to the Bin) run only after you press Return in the terminal. Esc or 10 seconds cancels.
  - **hands-only** commands never run; TellMac opens the place where you do it yourself, or explains.
- **Where things are:**
  - The commands are in `Sources/TellMacCore/Resources/commands.json`.
  - The code that runs them is in `Sources/TellMacCore/`.
- **Permissions:**
  - Most commands need Accessibility.
  - Screenshots need Screen Recording.
  - Menu-bar auto-hide needs Automation for System Events.

