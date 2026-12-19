# TellMac: developer guide

How to build and run TellMac from source, every `tellmac` command, how it works, what has been measured, and where the project stands. The product page is the [README](../README.md).

> **Status:** TellMac is a command-line tool you build from source. TellMac.app (menu bar) and a .dmg are next ([BACKLOG.md](../BACKLOG.md)). So far it has been tested on one Mac, mostly with one person's voice.

## Requirements

- A Mac with Apple silicon, since the model runs through MLX. Tested on an M3 with 8 GB.
- macOS 26 or later, for Apple's SpeechTranscriber. Tested on macOS 27.2.
- English. The recognizer is set to English (India) for now (`Sources/TellMacCore/Listener.swift`); it doesn't yet follow the Mac's language setting.
- To build: Xcode 27.2 with its Metal Toolchain. Setup is in [FINDINGS](../FINDINGS.md) F-018.
- Permissions for the app you run `tellmac` from (Terminal, or VS Code for its built-in terminal), in System Settings → Privacy & Security:
  - Microphone, to listen;
  - Accessibility, for most commands;
  - Screen Recording, for screenshots;
  - Automation for System Events, only to hide the menu bar.

## Building and running

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer   # or once: sudo xcode-select -s /Applications/Xcode.app
swift build -c release                                            # about 2.5 minutes the first time
.build/release/tellmac listen --wake
```

Then hold ⌥Space and say "open Safari", or just say "Hey Mac, open Safari".

- **The command model** isn't in this repo. Sentences TellMac doesn't know need it. TellMac uses version 3 (`tellmac-functiongemma-v3-balanced3-8bit`): its data and its training on a free Colab T4 (about 45 minutes) are in [training/README.md](../training/README.md#version-3-d-021-part-c-training). Version 2 is quicker to make, with the steps in the same file: a Python setup, about 1.3 GB of downloads, and about 15 minutes of training on an M3. TellMac uses it when version 3 isn't there. Both are kept in `~/Library/Caches/TellMac/models`. Without either, `listen` says so, and known phrases still work.
- **A debug build** (`swift build`) works too, but the model runs 3–4 times slower in it.

### TellMac.app (in progress, D-023)

```sh
scripts/make-app.sh      # builds dist/TellMac.app with the model inside, signs it, and runs its self-test
scripts/make-dmg.sh      # dist/TellMac-<version>.dmg: the app and a link to Applications
open dist/TellMac.app
```

- **Menu bar only,** with no Dock icon. The menu shows TellMac's state, with "Listen for “Hey Mac”", Conversation Mode, Pause Listening (which turns the microphone off), Change Talk Key…, Set Up TellMac…, About, and Quit.
- **The first-run setup window** (D-019) opens at the first launch, and at the permissions step if a permission goes missing (as after a rebuild, below). The menu and the window both read `Engine` (`Sources/TellMacApp/Engine.swift`). `tellmac setup-preview <folder>` draws its pictures in dark and light.
- **It runs the same listening session as `tellmac listen`** (`Sources/TellMacListen`).
- **The talk key** (D-027) is ⌥Space unless changed: Change… in the setup's shortcut step, Change Talk Key… in the menu, or `tellmac settings talk-key ctrl+opt+t`. The rules for which keys are allowed are in `Sources/TellMacCore/TalkKey.swift`. Conversation mode is always the talk key plus ⇧.
- **The command model is inside the app** (D-024): `make-app.sh` copies it from `~/Library/Caches/TellMac/models` (or `TELLMAC_MODEL_SOURCE`), with `app/NOTICE.txt`, the notice the Gemma Terms of Use ask for.
- **Its own permissions:** Microphone and Accessibility are asked for TellMac.app itself, separately from Terminal, in the setup window. Listening starts by itself once they're allowed.
- **Quit TellMac before rebuilding it.** `scripts/make-app.sh` refuses while it runs from `dist/`. On an 8 GB Mac a release build with TellMac and its model running can take ten minutes instead of three, because the Mac swaps.
- **To see the first launch again:** `tellmac settings` doesn't show it, but deleting `"setupDone"` from `~/Library/Application Support/TellMac/settings.json` does.
- **Apple silicon and macOS 26 only,** like the `tellmac` tool. It needs nothing from Xcode.
- **Signing:** with the "TellMac Self-Signed" certificate when it's in the login keychain (D-023 step 4). macOS then keeps TellMac's permissions across rebuilds. `TELLMAC_SIGN_IDENTITY` names another certificate.
  - **Without one** (a new Mac), the app is signed ad hoc, and each rebuild is a new app to macOS. Remove the old TellMac from Accessibility with − (System Settings → Privacy & Security), then press Open Settings in the setup window, which adds the new build.
  - **Making one:** a self-signed certificate for code signing only (keyUsage digitalSignature, extendedKeyUsage codeSigning, not a CA), made with `/usr/bin/openssl` and imported with `security import … -T /usr/bin/codesign`. It doesn't need to be trusted. The first signing asks for the login keychain's password: choose **Always Allow**, or every build asks.
  - **Keep it:** a new certificate makes the next build a different app to macOS, for everyone. Keep a password-protected .p12 of it, with its key, outside the repo (one was made on 18 Dec 2026). The repo ignores `*.p12`.
    - **Back it up with care:** `security export -t identities` exports *every* identity in the keychain. Export only this one, either from Keychain Access (select "TellMac Self-Signed" → File → Export Items…) or with `SecItemExport` on that identity alone.
    - **On a new Mac,** double-click the .p12 (or `security import file.p12 -k ~/Library/Keychains/login.keychain-db -T /usr/bin/codesign`), then choose Always Allow at the first signing.
- **The menu-bar icon** shows only once TellMac is allowed in System Settings → Menu Bar (macOS 26+).
- **The self-test** (`TellMac.app/Contents/MacOS/TellMac --self-test`) checks that the commands and MLX's GPU library load from inside the app and that the command model answers. It opens no window and asks for nothing.
- **Nothing unasked is written:** the session's progress lines go to standard output, which nothing keeps when the app is opened from Finder.
- **Making a release** (so far: v0.1.0 and v0.1.1 on 18 Dec 2026, v0.1.2 on 19 Dec):
  1. Raise `VERSION` in `scripts/make-app.sh` for a new version. The build number is the commit count, so it goes up by itself.
  2. Quit TellMac, then run `scripts/make-app.sh` and `scripts/make-dmg.sh`. Note the .dmg's SHA-256 (`shasum -a 256 dist/TellMac-<version>.dmg`) for the notes.
  3. Tag it (`git tag -a v<version> -m "…"`), then push `main` and the tag.
  4. Copy the .dmg to a folder under the plain name `TellMac.dmg` (`cp -c`, which takes no extra space). The website's Download button and the README link to `releases/latest/download/TellMac.dmg`, so they always get the newest version.
  5. `gh release create v<version> dist/TellMac-<version>.dmg <folder>/TellMac.dmg --repo Pandemonium-Research/TellMac --title "TellMac <version>" --notes-file <notes> --verify-tag --latest`. Not a pre-release: the README links to the latest release. **Give both files in this one command:** `gh` keeps the release a draft until every file is up, so the Download button never points at a release without `TellMac.dmg`. For v0.1.1 the plain copy was uploaded afterwards, and the button gave a 404 for about 10 minutes. At about 0.5 MB/s, the two uploads take about 20 minutes.
  6. Update the version and size on the website (`site/index.html`: the hero's line under the button, and the Download section). Give sizes in decimal megabytes (bytes ÷ 1,000,000), as Finder and Safari show them, not the binary ones GitHub and `ls -h` show.
  - **The notes say how to open a self-signed app:** Done, then System Settings → Privacy & Security → Open Anyway. They also give the requirements, the SHA-256, and the Gemma notice.
  - **Every release must be signed with the same certificate,** or people's permissions don't carry over to the new version.

### The website (D-026)

`site/` is TellMac's one-page website: plain HTML, CSS and a little JavaScript, with no build step, framework, fonts from elsewhere, cookies or analytics. Vercel serves it, with `site` as the project's root folder.

```sh
open site/index.html                     # look at it locally
open "site/index.html?frame=confirm"     # hold the animation on one scene: listening, done, answer or confirm
```

- **The pill animation** (`site/main.js`) plays three scenes on a drawn Mac screen:
  - arranging windows with ⌥Space;
  - a battery question with "Hey Mac";
  - "quit all apps" waiting for a click.

  It runs only while on screen. Reduce Motion, or no JavaScript, shows a still frame. On a phone, the screen zooms into the pill.
- **The text follows the README:** its claims, commands and FAQ. When those change, change both.
- **The icons in `site/assets/`** are copies from `docs/brand/`.
- **The link-preview picture** (`site/assets/og.png`, 1200 × 630) is the site's own screen, held on the listening scene: `docs/brand/make-social-card.sh` remakes it. Its words are part of an app-screen mock-up, which the SF Pro licence allows; marketing pictures with other text need an open-licence font (docs/brand/README.md).
- **Pictures of the page:** Chrome can draw it without opening a window: `"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=<a new folder> --window-size=1440,1400 --screenshot=<file> "file://$PWD/site/index.html?frame=answer"`. Add `--blink-settings=preferredColorScheme=1` for light. Chrome won't make a window narrower than about 500 px, so for a phone, put the page in a 390 px `<iframe>`.

### Every command

Run these as `.build/release/tellmac …`.

```sh
# Listening
tellmac listen                              # hold ⌥Space (or your talk key), say a command, let go
tellmac listen --wake                       # also always-on: "Hey Mac, …" / "TellMac, …"
#   --pause <s>  end-of-speech pause (default 0.75)    --caption words|intent  what the live words show
#   --dry-run    run nothing                           --no-panel  --no-model  --file <audio> (a recording instead of the microphone)
tellmac settings [<name> <value>]           # TellMac's settings: caption, wake-word, talk-key (e.g. talk-key ctrl+opt+t)

# Commands
tellmac list [--group <g>] [--status <s>]   # every command: id, safety, status, first phrase
tellmac show set-volume                     # one command and every way to say it
tellmac run set-volume n=40                 # run one by id; values are name=value
tellmac run empty-trash --dry-run           # say what would happen, change nothing
tellmac run left-half --in Safari           # bring an app forward first; act only if it's still in front
tellmac match "open safari"                 # which command a sentence means, and its values
tellmac samples                             # one example sentence per command
tellmac discover                            # what this Mac adds: apps, Settings panes, Shortcuts
tellmac check                               # check the command list for mistakes

# Sentences in your own words
tellmac model "make it louder"              # the command model's plan, and how sure it is
tellmac model-test tests/planner/fresh.tsv  # score the model on a test set
TELLMAC_MODEL=<folder> tellmac model-test tests/planner/compound2.tsv  # score another trained model (training/README.md)
tellmac learned                             # sentences learned from the model
tellmac forget "<sentence>"                 # forget one
tellmac plan "<sentence>" [--run]           # the same with Apple's on-device model, the earlier approach (D-011)
tellmac plan-test tests/planner/heldout.tsv # score Apple's model on the frozen held-out sentences

# Clicking and the pill
tellmac targets Notes "open the top note on the left"   # what a click command would press, without pressing it (--click to press)
tellmac try-confirm --panel                 # try the pill's confirm question; runs nothing
tellmac panel-demo                          # every kind of pill, live on screen for 45 s; runs nothing
tellmac setup-preview <folder>              # pictures of the first-run setup and the talk-key recorder, drawn off screen
tellmac panel-preview <folder>              # pictures of every kind of pill, drawn off screen

# Tests
tests/run-unit-tests.sh                     # unit tests (work with only the Command Line Tools)
```

The menu lister from Part 1 is a separate tool:

```sh
.build/release/tellmac-menus --app Safari   # every menu item of a running app, by name or bundle id
.build/release/tellmac-menus                # the app in front
```

## How it works

1. **Speech to text:** Apple's SpeechTranscriber recognizes speech while you hold the key, or after the wake word.
2. **Learned sentences:** sentences the model worked out before run at once.
3. **The fast matcher:** each command's phrases from `commands.json`. It accepts app nicknames ("VS Code"), tolerates small mishearings, and splits "X and then Y" into steps.
4. **The command model:** for anything else, FunctionGemma 270M, fine-tuned on TellMac's commands, picks the commands and says how sure it is. Its plan is offered only when every step has the values its command needs, each one said in the sentence (not made up: a site, app or words nobody said).
5. **Safety check, then run:** through Accessibility (buttons, menu items, windows, text fields), key presses, macOS's own tools (`open`, `pmset`, `networksetup`, `screencapture`…) and links.

**Where things are:**
- `Sources/TellMacCore/Resources/commands.json`: every command, with its phrases, safety level and test status;
- `Sources/TellMacCore/`: matching, running, safety, listening, typing, clicking and the pill;
- `Sources/TellMacModel/`: the command model;
- `Sources/TellMacListen/`: the listening session (hotkey, wake words, conversation and typing modes, the model's plans), shared by `tellmac listen` and TellMac.app (D-023);
- `Sources/tellmac/`: the `tellmac` command and its options;
- `Sources/TellMacApp/`, `app/` (Info.plist, entitlements) and `scripts/make-app.sh`: TellMac.app: the menu bar, the setup window, and the engine both read;
- `Sources/tellmac-menus/`: the menu lister;
- `training/`: how the model's training data is made, and the training steps.

## Safety levels

| Level | What happens | Commands |
|---|---|---|
| **run** | Runs at once. Reversible or harmless. | almost all |
| **confirm** | Waits for you. In `tellmac listen`, click Run on the pill or press ⌥Return; click Cancel or press ⌥Esc to stop. With `tellmac run`, press Return in the terminal, or Esc to stop. After 10 s it's cancelled. Voice never confirms. | force quit, quit all, restart, shut down, log out, empty the Bin, move to the Bin |
| **hands-only** | Never runs by voice. TellMac opens the place where you do it yourself, or explains how. | Low Power Mode, delete immediately |

- **The same wait applies** to buttons with risky names (Delete, Send, Erase, Empty Bin and others) and to model plans that are less than 95% sure.
- **Spoken words are passed only as values.** They never go into a shell command or AppleScript, so a sentence can't become code.

The rules are in [DECISIONS.md](../DECISIONS.md) D-007 and in `Sources/TellMacCore/Safety.swift`.

## Measured so far

| What | Result | Details |
|---|---|---|
| Speech to text: 32 commands in a real voice | 32 right, 63 ms each, 28 MB (Apple SpeechTranscriber, chosen from 8 engines compared) | [FINDINGS](../FINDINGS.md) F-011 |
| From letting go of ⌥Space to the command starting | about 50–130 ms, for phrases TellMac knows | [TESTS](../TESTS.md) T-009 |
| People's own wording: 58 published requests, none seen in training | 57 right (version 2: 54) | F-035 |
| Everyday requests TellMac can't do: 2,655 from Amazon's MASSIVE test set | a wrong command picked 0.8% of the time (version 2: 3.0%); 3 of those would have run without asking (version 2: 10) | F-035 |
| Requests to a voice assistant: 1,385 from OVOS's test set, never trained on | 1,245 right (version 2: 1,201); 5 wrong plans would have run without asking (version 2: 22) | T-033, F-035 |
| The command model | about 60 ms per sentence; 304 MB on disk; trained on a free Colab T4 in about 45 minutes | F-018, F-034 |
| Wake words | 12 of 12 heard; nothing triggered in 144 s of everyday speech (macOS's voices) | T-012 |

All of this was measured on one Mac (Apple M3, 8 GB, macOS 27.2) in a quiet room, with one person's voice and macOS's synthetic voices. Other voices, accents, rooms and Macs are still to be tested.

## What TellMac keeps on your Mac

- **What TellMac keeps, all on your Mac:**
  - `~/Library/Caches/TellMac/listen-log.tsv`: when you gave each command, what TellMac heard, what it ran and how long that took;
  - `~/Library/Application Support/TellMac/`: the sentences it learned (`learned.json`), your settings (`settings.json`), and the last command plus anything it started, such as keep-awake (`state.json`).

## Where it stands

- **Part 1, done:** `tellmac-menus` lists any app's menu items (FINDINGS F-005, F-006).
- **Part 2, done:** 173 commands with safety levels; 129 verified on a real Mac (TESTS T-005, T-012, T-014). The 8 confirm-level commands have only been dry-run.
- **Part 3, done so far** (DECISIONS D-008 to D-018):
  - listening with the key, wake words and conversation mode;
  - typing and clicking;
  - the command model (version 3 since 16 Dec 2026, F-034, F-035);
  - the pill's design pass.
- **Next:**
  - TellMac.app in the menu bar, and a .dmg;
  - tests with more voices, a longer false-trigger test, and battery use ([BACKLOG.md](../BACKLOG.md)).
- **Not built yet:**
  - saying an app's menu items by voice: the lister reads them, but no spoken command presses them;
  - moving a window to another desktop, clearing notifications, and Focus modes by name.

## Project documents

- [`DECISIONS.md`](../DECISIONS.md): what has been decided, by whom and why.
- [`FINDINGS.md`](../FINDINGS.md): measurements and published facts, each with its source.
- [`BACKLOG.md`](../BACKLOG.md): possible next parts, not prioritized.
- [`TESTS.md`](../TESTS.md): every check run so far, how to repeat it, and its result.
- [`docs/starter-commands.md`](starter-commands.md): the approved starter command list, with safety levels, and what changed while building it.
- [`docs/command-survey.md`](command-survey.md): which commands Voice Control, Raycast, Talon, Rectangle, Atticus and Alfred offer.
- [`docs/research.md`](research.md): what exists already, where Mac actions come from, a first architecture sketch, and the name check (12 December 2026).
- [`docs/brand/`](brand/): TellMac's icon, mark, colours and rules (D-020), and the scripts that make the icon files.
- [`site/`](../site/): the website (D-026), served by Vercel.
- [`training/`](../training/): the training data patterns and scripts for the command model (D-012), and how the data is made.
- [`tests/planner/`](../tests/planner/): sentences for testing free-form understanding (frozen held-out, fresh, public, multi-step and near-miss sets, and development sets) and the results.
- [`bench/speech/`](../bench/speech/) and [`tests/speech/`](../tests/speech/): the speech engine comparison and its results.
- [`tests/TellMacCoreTests/`](../tests/TellMacCoreTests/) and [`tests/starter-commands/`](../tests/starter-commands/): the unit tests and command checks.
- [`tests/menu-catalog/`](../tests/menu-catalog/): the Part 1 check, its probe scripts and results.
- [`tests/language-benchmark/`](../tests/language-benchmark/): the start-up and memory benchmark behind the choice of Swift.

## Credits

TellMac's own code is under the GPL-3.0 ([LICENSE](../LICENSE), D-025). The libraries below keep their own licences, and the command model is under the Gemma Terms of Use ([app/NOTICE.txt](../app/NOTICE.txt)).

- **The command model** is fine-tuned from Google's [FunctionGemma 270M](https://ai.google.dev/gemma/docs/functiongemma/model_card), used under the [Gemma Terms of Use](https://gemma.ai/resources/terms/). TellMac isn't affiliated with or endorsed by Google. The model's files aren't in this repo.
- **Training data:**
  - Amazon's [MASSIVE](https://github.com/alexa/massive) (© Amazon.com, Inc. or its affiliates);
  - Google's [mobile-actions](https://huggingface.co/datasets/google/mobile-actions).

  Both are licensed CC BY 4.0, and both were turned into TellMac training examples ([training/README.md](../training/README.md)).
- **Libraries:**
  - Apple's [mlx-swift](https://github.com/ml-explore/mlx-swift) and [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) (MIT);
  - Hugging Face's [swift-transformers](https://github.com/huggingface/swift-transformers) (Apache 2.0);
  - their own dependencies (MIT or Apache 2.0).
- **Speech recognition** is Apple's SpeechTranscriber, part of macOS.
- **Command ideas** came from Voice Control, Raycast, Talon, Rectangle, Atticus and Alfred ([docs/command-survey.md](command-survey.md)).
- Mac and macOS are trademarks of Apple Inc. TellMac isn't affiliated with Apple.

## Licence

No licence has been chosen yet.
