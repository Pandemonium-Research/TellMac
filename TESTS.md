# Tests

Every check run on TellMac: what it checks, how to repeat it, when it last ran, and the result. Each new check gets an entry; each re-run updates its entry. The files needed to repeat a check live under [`tests/`](tests/), and what a check taught us goes in [FINDINGS.md](FINDINGS.md).

**Status key:** ✅ pass · ⚠️ partly checked · ❌ fail · ⏳ not run yet

| ID | What it checks | Kind | Last run | Result |
|---|---|---|---|---|
| T-001 | Start-up time and memory by language | Benchmark | 12 Dec 2026, 3 runs | ✅ Done; F-001 |
| T-002 | `tellmac-menus` arguments, errors and exit codes | Manual | 12 Dec 2026 | ⚠️ 9 of 10 cases checked |
| T-003 | Part 1 done-check: menus of Safari, Finder, Notes, VS Code | Scripted, manual set-up | 12 Dec 2026, 3 runs plus 1 before a fix | ✅ Pass; F-005 |
| T-004 | Probes of raw shortcut values and section headings | Exploration | 12 Dec 2026 | Found 3 decoding bugs, all fixed; F-006 |
| T-005 | Starter commands work on this Mac (D-006 done-check) | Scripted + on-screen | 12 Dec 2026 | ⚠️ 125 of 160 verified. 8 failed at first and were fixed. 6 ran without a read-back. 17 not run: confirm-level, or nothing to act on |
| T-006 | Unit tests: phrases, safety rules, keys, shortcut decoding, window layouts, desktop choice, the command list, the matcher | Automated (Swift Testing) | 12 Dec 2026 | ✅ 38 tests pass |
| T-007 | `tellmac` dry runs, error paths and exit codes | Scripted | 12 Dec 2026 | ✅ 157 of 157 dry runs; 9 of 9 error cases |
| T-008 | Speech engines on TellMac's commands: accuracy, time, memory | Benchmark | 12 Dec 2026 | ✅ Done: 8 engines × 3 sets; F-011 |
| T-009 | Live listening (`tellmac listen`, D-009, D-010) | Scripted + manual | 12 Dec 2026 | ⚠️ Spoken tries: 3 of 6, then 10 of 16. Fixed (D-010); the 6 misses now match in tests; retest pending |
| T-010 | Free-form sentences → commands (D-011, D-012) | Scripted | 12 Dec 2026 | ⚠️ Held-out 32: Apple 22, FunctionGemma 25. Public 182: Apple 134 (46 wrong actions), FunctionGemma 137 (43 wrong, 4 past the 95% rule) |
| T-011 | Notch panel: states, confirming by click and ⌥Return / ⌥Esc, focus (D-014) | Scripted + screenshots | 12 Dec 2026 | ✅ All states shown; 6 of 6 confirm paths right; focus never taken |
| T-012 | Always-on listening with wake words (D-014) | Scripted (speech through the speakers) | 12 Dec 2026 | ✅ Wake word 12 of 12; 0 false triggers in 144 s; command matched 8 of 12 (the other 4 are matcher phrasings) |
| T-013 | The trained model inside TellMac (Swift, mlx-swift; D-013) | Scripted + speech through the speakers | 12 Dec 2026 | ✅ Same scores as Python (25/32, 136/182); 58 ms; 4 of 4 end-to-end sentences right |
| T-014 | Conversation mode, nicknames, carrying the verb; model version 2 on fresh sets (D-015) | Scripted + speech through the speakers | 12 Dec 2026 | ⚠️ Model 2 halves wrong actions on unseen requests (MASSIVE 7.0% → 3.0%); conversation mode's live retest pending |
| T-015 | Typing into fields (D-016) | Scripted (TextEdit) + unit tests | 12 Dec 2026 | ⚠️ Typing and typing into the find field work; typing mode and "ask …" not yet run live |
| T-016 | Clicking inside windows (D-018) | Scripted (test page in background Safari, Activity Monitor read-only) + unit tests | 12 Dec 2026 | ⚠️ By name, by position and clicking work; the number badges, the panel question for risky buttons and Chrome pages not yet run live |
| T-017 | The pill design pass (D-017) | Pictures drawn off screen + unit tests; the user's live test log for T-015/T-016 | 12 Dec 2026 | ⚠️ All nine states drawn and checked, with and without a notch; the animation and the wave not yet seen live |
| T-018 | Badges and clicking in Notes, from the user's tests (D-018) | The user's live log and screenshots + unit tests + read-only checks | 12 Dec 2026 | ⚠️ Fixed and unit-tested; not yet re-run live |
| T-019 | Clicking, the user's third test (D-018) | The user's live log + unit tests | 12 Dec 2026 | ⚠️ Fixed and unit-tested; not yet re-run live |
| T-020 | Clicking, the user's fourth test (D-018) | The user's live log + unit tests + read-only checks (Spotify) | 13 Dec 2026 | ⚠️ Fixed and unit-tested; Spotify still to check live |
| T-021 | A crash and the end of sentences, the user's fifth test | The user's live log + crash report + unit tests + spoken files | 13 Dec 2026 | ⚠️ Fixed and checked off line; not yet re-run live |
| T-022 | Apps, search, windows and Finder, the user's sixth test | The user's live log + unit tests + spoken files + a read-only Finder check | 13 Dec 2026 | ⚠️ Fixed and checked off line; scrolling not yet run live |
| T-023 | The browser in front, Enter, and web addresses: the user's seventh test | The user's live log + unit tests + a spoken file | 13 Dec 2026 | ⚠️ Fixed and checked off line; not yet re-run live |
| T-024 | Running multi-step plans reliably (D-021 part A) | Unit tests + a live command-line run | 13 Dec 2026 | ⚠️ The safety stop works; waiting for an app still to check in `tellmac listen` |
| T-025 | Compound sentences (D-021 part B) | A new multi-step test set + unit tests | 15 Dec 2026 | ✅ 51 of 51 on the new set (from 34); other sets unchanged. Not yet run live |
| T-026 | Parts A and B live, the user's eighth test | The user's live log + unit tests + a spoken file | 15 Dec 2026 | ⚠️ Two bugs fixed off line; not yet re-run live |
| T-027 | Parts A and B live again, the user's ninth test | The user's live log + unit tests | 15 Dec 2026 | ⚠️ Plans missing a value they need are no longer offered; not yet re-run live |
| T-028 | Version-3 data and Colab training, checked before the real runs (D-021 part C) | Labels read by eye + leak and personal-data checks + two trial runs | 15 Dec 2026 | ✅ Labels paired by sentence; 0 test sentences in the data; training format fixed |
| T-029 | Model plans with made-up values; a blind near-miss test | Unit tests + all test sets + a new near-miss set | 16 Dec 2026 | ✅ 12 made-up plans refused, nothing right lost; near-miss set written before round 3 |
| T-030 | Everyday brightness and battery wording in the fast matcher; model version 3 in use | Unit tests + all test sets | 16 Dec 2026 | ✅ Battery questions right again (cases 23, near misses 50); not yet run live |
| T-031 | Everyday volume, saving and help wording in the fast matcher | Unit tests + all test sets | 16 Dec 2026 | ✅ "save my work" and "What can you do?" right (held-out 26, public 158); nothing lost; not yet run live |
| T-032 | Values said in another unit; the refused plan named; numbers in the scorer | Unit tests + all test sets | 17 Dec 2026 | ✅ "two hours" as 2 minutes refused; no test sentence changed; scorer: "two" = 2 |
| T-033 | OVOS's test file as another test set | 1,385 voice-assistant requests never trained on | 17 Dec 2026 | ✅ Balanced3 1,245, balanced4 and version 2 1,201; the fast matcher misreads some noisy requests |
| T-034 | Balanced3 as TellMac's model; two more brightness wordings | Unit tests + all nine test sets | 17 Dec 2026 | ✅ Six sets 363 / 394, MASSIVE 2,621, OVOS 1,245; nothing lost; not yet run live |
| T-035 | Balanced3 and the new wordings live, the user's tenth test | `tellmac listen --wake`, conversation mode | 17 Dec 2026 | ⚠️ Nothing wrong ran; 7 real requests got no plan (brightness and volume with "a little", "pull up", "thank you so much"); feedback on help and simple replies |
| T-036 | The live test's missed wordings in the fast matcher; values said another way | Unit tests + all nine test sets | 17 Dec 2026 | ✅ "turn the brightness down a little", "pull up {app}", "keep my mac awake for an hour" (60 minutes), "thank you so much" |
| T-037 | The user's answers after the live test: "it", the help answer, simple replies (D-022) | Unit tests + `tellmac run` | 17 Dec 2026 | ✅ "turn it down" after a brightness change → brightness down; help in plain sentences; "are you there?" answered; not yet run live |
| T-038 | The listening session moved into a shared library (D-023 step 1) | Unit tests, two scored sets, spoken files | 17 Dec 2026 | ✅ Same results as before the move |
| T-039 | TellMac.app in the menu bar (D-023 step 2) | `scripts/make-app.sh`, self-test; the user opened it | 17–18 Dec 2026 | ✅ Builds, signs, loads its resources and the model from inside the app; ⌥Space worked for the user. "Hey Mac" was off by default, with no setup to say so |
| T-040 | The first-run setup window, live, in light and dark (D-019, D-023 step 3) | build, self-test, pictures of every step; the user's first try | 18 Dec 2026 | ⚠️ Builds and draws. The user's try: the window was a title bar too tall (fixed), and App control wasn't seen, most likely an older build's entry (the step now explains it) |
| T-041 | Signing with the self-signed certificate, the model inside the app, and the .dmg (D-023 step 4, D-024) | `make-app.sh`, `make-dmg.sh`, codesign | 18 Dec 2026 | ✅ Signed by "TellMac Self-Signed" with a stable requirement; self-test loads the model from inside the app; the .dmg checks itself |
| T-042 | The whole history checked before going public (D-025) | `git grep` over every commit, commit messages | 18 Dec 2026 | ✅ No secrets, key files or personal data in any version; the commit email rewritten to GitHub's noreply address |
| T-043 | Releases on GitHub: v0.1.0, v0.1.1, v0.1.2 | `gh release create`, the GitHub API, `curl` | 19 Dec 2026 | ✅ v0.1.2 is the latest release; both .dmg files on GitHub match the local one byte for byte; the Download link serves it, with no gap |
| T-044 | The website, live on Vercel | `curl`, headless Chrome | 18 Dec 2026 | ✅ Every file the same as the repo; the animation runs; the Download button reaches TellMac.dmg; no outside requests |
| T-045 | Changing the talk key (D-027) | unit tests, `tellmac settings`, setup pictures, `make-app.sh`; the user's on-screen try | 18 Dec 2026 | ✅ 13 new unit tests pass (80 in all); refused keys are refused from the terminal; the user tried it on screen: "it works" |
| T-046 | Everyday wordings the model turned down, now in the fast matcher (D-028, F-038) | the new everyday set, all nine test sets, unit tests | 19 Dec 2026 | ✅ Everyday 12 → 21 of 26; our six sets 365 → 367; nearmiss, MASSIVE and OVOS unchanged; every README and website example has a plan |
| T-047 | The confirm question in plain words (D-028) | catalog check, `tellmac show`, unit tests | 19 Dec 2026 | ⚠️ The five commands with internal wording have plain lines; not yet seen on the pill |
| T-048 | Side by side with an app that's closed or has no window (D-028) | build | 19 Dec 2026 | ⏳ Built; not yet tried on screen |
| T-049 | "Type … in the search bar" in a browser uses the page's field, not the address bar (D-028) | unit tests | 19 Dec 2026 | ⏳ Built and unit-tested; not yet tried on screen |

**Automated tests:** T-006, run with `tests/run-unit-tests.sh`. The development Mac has only the Command Line Tools, which include Swift Testing but not XCTest. The script passes the folder of Swift Testing's macro plugin, which `swift test` doesn't find by itself there (F-009).

---

## T-001 · Start-up time and memory by language
- **Checks:** how long the same tiny Accessibility program takes to start, and how much memory it uses, in C, Rust, Go, Swift, Python, Node, Objective-C + AppKit, Swift + AppKit and Python + AppKit.
- **Repeat:** `tests/language-benchmark/build.sh && python3 tests/language-benchmark/bench.py 20`
- **Data:** [tests/language-benchmark/results/2026-12-12.txt](tests/language-benchmark/results/2026-12-12.txt), with details in that folder's [README](tests/language-benchmark/README.md).
- **Result:** C, Rust and Swift are within run-to-run noise of each other; Python and Node are heavier. Memory repeats within 0.3 MB; times vary by a few ms on a busy machine.
- **Open:** Swift + AppKit started 20–45 ms slower than Objective-C + AppKit in 2 of 3 runs. Unresolved.

## T-002 · `tellmac-menus` arguments, errors and exit codes
- **Repeat:** run each line below in bash and check `$?`.
- **Results, 12 Dec 2026:**

| Command | Expected | Got |
|---|---|---|
| `--help` | usage, exit 0 | ✅ exit 0 |
| `--bogus` | "Unknown argument", exit 1 | ✅ exit 1 |
| `--app` with no value | error, exit 1 | ✅ exit 1 |
| `--app NoSuchAppXYZ` | "No running app matches", list of running apps, exit 1 | ✅ exit 1 |
| `--app com.apple.finder` | matches by bundle id | ✅ exit 0, 273 items |
| `--app finder` | name match ignores case | ✅ exit 0, 273 items |
| `--app "Visual Studio Code"` | matches the .app file name (the app calls itself "Code") | ✅ exit 0 |
| no `--app` | reads the app in front | ✅ read VS Code |
| without Accessibility permission | permission message, exit 2 | ⚠️ message shown; exit code not captured (zsh). Can't re-check while the permission is on. |
| app that doesn't answer (3 s timeout) | AXError message, exit 1 | ⏳ not run |

## T-003 · Part 1 done-check (D-004)
- **Checks:** `tellmac-menus` lists every menu item of Safari, Finder, Notes and VS Code, with paths and shortcuts. Reports counts, scan time and a sample.
- **Set-up:**
  - Accessibility allowed for VS Code, the app hosting the terminal.
  - Safari and Notes opened in the background (`open -g -a`) with no window in front, and quit afterwards. Finder and VS Code were already running.
- **Repeat:** `tests/menu-catalog/run.sh`. It prints summaries only, because the full lists contain personal content. To see the items, run `.build/release/tellmac-menus --app Safari`.
- **Data:** [tests/menu-catalog/results/2026-12-12.txt](tests/menu-catalog/results/2026-12-12.txt).
- **Result: ✅ pass.**
  - Counts: Safari 468, Finder 273, Notes 267, VS Code 362, stable across 3 runs (Safari ±1).
  - Shortcuts: 116, 124, 99 and 120.
  - Scan time: 39–948 ms. The first scan of an app is the slowest.
  - No undecoded shortcuts after the fix.
  - Details in FINDINGS F-005.
- **Before the fix (run 0, Finder only):** 112 shortcuts instead of 124:
  - 2 shown as raw glyph codes;
  - Globe (fn) shortcuts shown without 🌐;
  - key-code-only shortcuts missing.
- **Re-checked 12 Dec 2026, after the menu reader moved into `TellMacCore` (Part 2):** Finder still gives 273 items (211 + 62), 124 shortcuts and 0 failed reads, the same as before.

## T-004 · Probes of raw menu values
- **Checks:** the raw Accessibility values behind items that printed wrongly, and whether section headings differ from real items.
- **Repeat:** `swift tests/menu-catalog/probes/probe_shortcuts.swift` and `swift tests/menu-catalog/probes/probe_headings.swift`. Both are hard-wired to Finder.
- **Result:**
  - Modifier bit 16 is Globe (fn).
  - Some shortcuts exist only as a virtual key code.
  - Glyph 0x95 is 🌐 and 0x96 is 🎤.
  - Option-key alternates carry modifiers but no key.
  - Section headings can't be told apart from items.
  - Cocoa items carry `AXIdentifier` (for example `_zoomLeft:`).
  - All in FINDINGS F-006. The first three led to fixes in `Shortcut.format`.

## T-005 · Starter commands work on this Mac (D-006 done-check)
- **Checks:** each command does what it says on this Mac, read back where possible: a window frame, the current Space, a setting, a process.
- **Repeat:**
  - `tests/starter-commands/run-safe.sh` (part 4): commands that change nothing on screen. Every change is undone at the end.
  - On-screen commands: run by hand with `tellmac run … --in <app>` and the helper [`tests/starter-commands/onscreen/tmh.swift`](tests/starter-commands/onscreen/tmh.swift), as described in the on-screen results.
- **Data:**
  - [results/2026-12-12.txt](tests/starter-commands/results/2026-12-12.txt): the scripted checks.
  - [results/2026-12-12-onscreen.md](tests/starter-commands/results/2026-12-12-onscreen.md): the on-screen checks, run with the user's OK ("go ahead but careful").
  - Personal details are left out of both.
- **Result, 12 Dec 2026:** 125 of 160 commands verified, in two rounds of on-screen checks plus the scripted ones. Since then 3 commands were added (close Mission Control, two ways to open a file by name); close Mission Control is verified, and the file commands are covered by unit tests only.

| Status | Commands | Notes |
|---|---|---|
| verified | 125 | run through `tellmac` and read back |
| of those, failed at first and fixed | 8 (included in the 125) | next/previous/go-to desktop, show-desktop, app-windows, force-quit-window, notification-center, side-by-side. Dark mode also failed when run twice in a row, until fixed (F-010) |
| unconfirmed | 6 | stage-manager-on/off (Apple's one-time introduction), hidden-files, reload, next-track, previous-track (nothing playing) |
| needs permission | 2 | menu-bar hiding (System Events) |
| later | 8 | not built yet |
| untested | 17 | listed below |

- **The second round (disruptive, clipboard, media, dictation)** ran with the user's OK for each disruptive command. Details are in the on-screen results.
- **Untested, nothing to act on here:**
  - open-last-download (would open a personal file);
  - eject-all (no disks);
  - vpn-connect and vpn-disconnect;
  - run-shortcut (no Shortcuts);
  - sound-output;
  - next-display (one display; its refusal works).
- **Untested, still to set up:** go-back and go-forward (the test's page history didn't load).
- **Never run for real:** the 8 confirm-level commands. They have dry runs plus a confirm-then-cancel test: with no key press, empty-trash exits 3 and does nothing.

## T-006 · Unit tests
- **Repeat:** `tests/run-unit-tests.sh`
- **Covers:**
  - phrase notation: expansion, multi-word alternatives, no duplicates, malformed phrases;
  - menu-title safety rules: 16 titles, including "Empty Bin…" (run), "Empty Bin" (confirm) and "Delete Immediately…" (hands-only);
  - key parsing and symbols, and that every key in the command list parses;
  - shortcut decoding from Part 1: Globe, key-code-only and glyph cases;
  - window layouts: thirds, bigger, smaller;
  - number words;
  - the command list itself:
    - no problems;
    - all 14 approved groups present;
    - exactly the approved confirm and hands-only commands;
    - hands-only commands only open something or explain;
    - no spoken slot inside a program path or AppleScript source.
- **Result, 12 Dec 2026:** ✅ 38 tests, all pass. Added since the first run:
  - desktop choice (next, previous, desktop N skipping full-screen apps) and half-screen layouts;
  - the matcher (Part 3): 24 sentences to their commands, slot values, 5 sentences that must match nothing, text normalising, and every command's example sentence coming back to its own command, so no two commands are said the same way.

## T-007 · `tellmac` dry runs, error paths and exit codes
- **Repeat:** `tests/starter-commands/run-safe.sh` (parts 1–3).
- **Result, 12 Dec 2026:**
  - `tellmac check`: no problems.
  - 157 of 157 dry runs succeed.
  - Error cases:

| Case | Expected | Got |
|---|---|---|
| number out of range (`n=150`) | refused, exit 1 | ✅ |
| not a number in range (`n=twenty` for desktops 1–16) | refused, exit 1 | ✅ |
| value starting with "-" (`app=-n /etc`) | refused, exit 1 | ✅ |
| missing slot | refused, exit 1 | ✅ |
| unknown slot | refused, exit 1 | ✅ |
| unknown command | exit 1 | ✅ |
| confirm-level command with no key press | nothing done, exit 3 | ✅ |
| `try-confirm` with no terminal | not confirmed, exit 3 | ✅ |
| number word (`n=seventy`) | read as 70 | ✅ |
| confirm with Return, and cancel with Esc or after 10 s, in a real terminal | — | ⏳ needs you: `! .build/debug/tellmac try-confirm` |

## T-008 · Speech engines on TellMac's commands (Part 3, D-005)
- **Checks:** for each engine:
  - how many spoken commands come out as the right command (via the matcher);
  - word errors;
  - time from handing over a recording to text;
  - peak memory.
- **Engines:**
  - Apple SpeechTranscriber, DictationTranscriber, and DictationTranscriber with custom vocabulary;
  - Parakeet v2 and Parakeet streaming (FluidAudio 0.18.6);
  - Whisper base.en, small.en and large-v3 turbo (WhisperKit 1.1.1).
- **Sets:**
  - 157 command sentences in macOS's Indian English voice;
  - the same 157 in its US English voice;
  - 32 in the user's own voice (not committed).
- **Repeat:** `bench/speech/run-all.sh` (see [bench/speech/README.md](bench/speech/README.md)).
- **Data:** [tests/speech/results/2026-12-12.md](tests/speech/results/2026-12-12.md) and the [summary table](tests/speech/results/2026-12-12-summary.tsv).
- **Result, 12 Dec 2026:**
  - On the user's voice, five engines got 32 of 32 right, Apple SpeechTranscriber fastest among them (63 ms, 28 MB).
  - On synthetic voices, Apple with vocabulary and Parakeet v2 were best (about 93% US, 75–80% Indian).
  - Details and caveats in F-011.
- **Problems found and fixed during the run:**
  - Apple's model must be reserved by each program.
  - DictationTranscriber's only result isn't marked final.
  - The first 32 recordings were silent: no microphone access. The recorder now checks access and each take's level.
  - The streaming model needed silence padding.
  - The package fetch hung on a keychain prompt.

## T-009 · Live listening (D-009 done-check)
- **Checks:**
  - hold ⌥Space, speak, let go, and the right command runs;
  - the time from letting go to the command starting;
  - confirm-level commands wait for a key press (voice can't confirm);
  - an unknown phrase runs nothing.
- **Same path without a microphone, 12 Dec 2026:** `tellmac listen --file <recording> --dry-run` on the user's 32 recordings. ✅ 32 of 32 matched the right command; from handing over the clip to the command starting, median 59 ms (53–78 ms).
- **Live smoke test, 12 Dec 2026:** `tellmac listen --dry-run` in the background, with ⌥Space held for 1.5 s by a simulated key press while Finder was in front.
  - ✅ The global key started and stopped recording.
  - ✅ The microphone heard the room ("That's right, D."); no command matched, so nothing ran.
  - ✅ Ctrl-C printed the summary.
  - That first live clip took 243 ms from letting go.
- **First spoken try by the user, 12 Dec 2026:** ❌ 3 of 6 matched, and it was slow.
  - Time from letting go: 1,410 ms for the first command, then 341–392 ms.
  - Matched: "Open Safari.", "Move left.", "Move, right?".
  - Not matched: "Open text edit.", "Open new window." and "Open YouTube in Safari, please.".
- **Fixes:**
  - **Speed:** the microphone's small chunks are now joined and converted once. A converter per chunk cost about 300 ms and reset the resampler at every chunk boundary. A warm-up in the microphone's format avoids the slow first command.
  - **Matching:**
    - app and pane names ignore spaces, and the real name is passed on ("text edit" → TextEdit);
    - polite words at the start or end are ignored;
    - a leading "open" or "show" is dropped if nothing else matches;
    - "… in <browser>" works on website and search commands.
- **After the fixes:**
  - The simulated presses took 146 ms for the first, then 96–98 ms.
  - The 3 failed sentences now match.
  - "Don't close the window" still matches nothing.
  - Unit tests have new cases, 38 tests pass.
  - The engine comparison is unchanged: Apple 74.5%, 89.2%, 100%.
- **Second spoken try by the user, 12 Dec 2026:** ⚠️ 10 of 16 matched; 91–805 ms from letting go (median 271 ms). The user: "not a very usable tool yet".
  - **Misses:**
    - "Right?": the first word was lost, because the microphone takes 150–180 ms to start;
    - "Open Wikipedia and Safari." ("in" misheard);
    - "Close machine control." (misheard, and not a phrase);
    - "Exit mission control." (not a phrase);
    - "Show me my applications." (not a phrase);
    - "Open <file name> in downloads." (opening files by name wasn't a feature).
  - **Time grew with how long the key was held,** because recognition only started after letting go.
- **Fixes (D-010):**
  - **The microphone stays on,** keeping the half-second before each press.
  - **Recognition runs while the key is held,** fed through one converter that keeps its state.
  - **The recognizer's alternative transcriptions are tried** when its best guess doesn't match.
  - **One sound-alike word is allowed** (a simplified Metaphone key: machine ≈ mission, sapphire ≈ Safari), only when nothing matches exactly, never two, and never with a negation.
  - **"… and Safari" works like "… in Safari".**
  - **New commands:** close Mission Control (only when it's open), and opening a file by name (Desktop, Documents, Downloads, iCloud Drive). If two names fit about equally, it asks for more of the name; files that can run code are shown in Finder.
  - **More phrasings** for the Apps view ("show me my applications").
- **After these fixes:**
  - **Speech played through the speakers** while the key was held (simulated): "open downloads", "move the window to the left half" and "take a screenshot" all matched, 78–95 ms after letting go, with 3-second presses.
  - **The 6 misses above** now match in unit tests; 43 tests pass.
  - **The file path** still gets 32 of 32 of the user's recordings.
  - **The engine comparison for Apple** went to 75.2% (Indian voice) and 90.4% (US voice), from 74.5% and 89.2%. The user's voice stays at 100%, and there are no new wrong commands.
- **Third spoken try by the user, 12 Dec 2026:**
  - ⚠️ 3 of 8, and 1 of 1 in a short second run. Time from letting go: 40–217 ms (median 133 ms).
  - "Who left?" and "battery percentage" didn't match. "Open the new MrBeast video in YouTube" isn't a command; that's a task for the LLM fallback.
  - **The user reported that moving to a desktop gave a black screen.** Reproduced: pressing the desktop in Mission Control's bar left the desktop undrawn, and macOS then bounced back to VS Code's desktop.
  - **The user asked for ⌃←/⌃→ and ⌃↑/⌃↓ instead.** Research showed the missing hidden key flags (F-010, corrected).
  - **After the fix, all through `tellmac`:**
    - previous and next desktop: ✅ correct desktop, read back, drawn normally (screenshot);
    - desktop 1: ✅ two ⌃← presses;
    - Mission Control: ✅ ⌃↑ opens it, ⌃↓ closes it, and "close" when it isn't open says so.
    - Each switch takes about 1 s, macOS's own slide.

## T-010 · Free-form sentences → commands (D-011)
- **Checks:** sentences the fast matcher doesn't know, turned into commands by the understanding pipeline: learned sentences, fast matcher, splitting at "and"/"then", then Apple's on-device model.
  - Counted: right plan; **wrong action** (would run something not asked for); no plan; model time.
- **Repeat:** `.build/debug/tellmac plan-test tests/planner/heldout.tsv` (frozen; fingerprint in the results) and `… tests/planner/cases.tsv` (development set). It only plans; nothing runs.
- **Data:** [tests/planner/results/2026-12-12-apple.txt](tests/planner/results/2026-12-12-apple.txt).
- **Result, 12 Dec 2026:**
  - Held-out: 22 of 32 (69%); model median 1.3 s.
  - Wrong actions: "shut everything up" → shut down, and "throw this file away" → empty the Bin, both stopped by confirmation. "Quit the music app" → quit the app in front, and "send a message to john" → open Documents, would have run.
  - Development set: 21–23 of 29, and optimistic (tuned on). Details in F-013.
- **FunctionGemma 270M trained on TellMac's commands (D-012), 12 Dec 2026:**
  - **Repeat:** `~/Library/Caches/TellMac/venv/bin/python training/eval.py`. It mirrors TellMac's pipeline and validator.
  - **Held-out:** 25 of 32 right, 5 wrong actions (none dangerous), 2 with no plan; model alone 23 of 32. About 140 ms per sentence.
  - **Development:** 24 of 29.
  - **Model confidence:** all wrong held-out model plans were ≤ 0.88, and 14 of 20 right ones were at 1.0.
  - **Data:** [tests/planner/results/2026-12-12-functiongemma.txt](tests/planner/results/2026-12-12-functiongemma.txt). Details and caveat (possible phrasing leakage) in F-015.
- **Public set, 12 Dec 2026:** 182 requests published by Apple, MacRumors, OS X Daily, Fortune and macOSWorld ([public.tsv](tests/planner/public.tsv)), labelled before any model ran. The user asked for sentences from online.
  - **FunctionGemma:** 137 right, 43 wrong actions. On the 39 TellMac can do, 37 right with 0 wrong; on the 112 it can't, 36 wrong actions. With the 95% rule, 4 wrong model plans would run unasked.
  - **Apple:** 134 right, 46 wrong actions.
  - **Repeat:** `.build/debug/tellmac plan-test tests/planner/public.tsv` and `~/Library/Caches/TellMac/venv/bin/python training/eval.py public.tsv`.
  - **Data:** [results](tests/planner/results/2026-12-12-public.txt). Analysis in F-015.
- **Still to run:** a live test once the model is in `tellmac listen`. After any retraining, a new unseen test set.

## T-011 · Notch panel (D-014)
- **Checks:**
  - the panel shows listening, working, done, nothing and the question states at the top centre, including over a full-screen app;
  - only a click on Run or ⌥Return confirms, while Cancel, ⌥Esc or 10 s of nothing cancels;
  - the app in front keeps focus;
  - Accessibility (VoiceOver) can read the panel.
- **Repeat:** `tellmac try-confirm --panel`, which runs nothing and prints how it was answered. For the listening states, `tellmac listen --dry-run`.
- **Result, 12 Dec 2026:**
  - ⌥Esc → not confirmed; ⌥Return → confirmed. Both sent only while Finder was in front.
  - A real mouse click on Cancel → not confirmed; on Run → confirmed. The pointer was put back each time.
  - No input → not confirmed after 10 s, in 4 runs. One earlier run said "confirmed": the user had clicked Run by mistake. Since then the panel records how each answer was given.
  - Finder stayed in front through every question and click. Over full-screen VS Code the panel showed and VS Code kept focus.
  - Spoken commands in `tellmac listen --dry-run` (speech played through the speakers): "Listening…" with a pulsing orange dot, then "Take a screenshot." in the done state, and "What is the weather in London?" in the no-match state. Front app and desktop were unchanged.
  - Accessibility could not read the panel until the process finished starting up as an app (`finishLaunching`). Fixed in `try-confirm`; `tellmac listen` already starts up fully.

## T-012 · Always-on listening with wake words (D-014)
- **Checks:**
  - "Hey Mac, …" and "TellMac, …" run the command; the wake word alone followed by the command works;
  - everyday speech without a wake word triggers nothing;
  - CPU use.
- **Setup:** `tellmac listen --wake --dry-run`, with Finder in front and macOS's voices (Samantha, US; Daniel, UK) played through the speakers. The test script lives in the scratchpad; the sentences are listed below.
- **First version:** ❌. It acted on the recognizer's final results while listening continuously, and those arrive in fragments ("Hey Mac" | "open" | "downloads"), about 2.5–3 s late. The user saw it fail. Redesigned (F-017).
- **Result after the redesign, 12 Dec 2026:**
  - **Wake word heard:** 12 of 12 ("Hey Mac, open downloads / take a screenshot / turn up the volume"; "TellMac, open Safari / show the desktop / what's the battery level?", in both voices). The whole sentence was recognized each time.
  - **Command matched:** 8 of 12. "Turn up the volume" and "what's the battery level" aren't phrasings the fast matcher knows; that's the matcher, not the wake word. The trained model is meant for these.
  - **The command started** about 0.6 s after the speech ended, about 1.3–1.6 s after the wake word.
  - **Wake word alone ("Hey Mac." … "Open downloads."):** 2 of 2.
  - **False triggers:** 0 in 144 s of everyday speech, read in both voices. It included "Hey Max", "I told Mac, my cousin", "Tell Michael", "Mac and cheese", "My Mac keeps asking me to update" and command-like sentences ("Open the window a little", "turn the music down").
  - **CPU:** TellMac's process used 1.5–2.5% with always-on and 1.9% without it; memory 21 MB against 15 MB. Apple's `mediaanalysisd` service read 85% and 86% with always-on, 72% and 99% without it, and 84% with TellMac not running at all, so its load is mostly its own background work (Photos analysis). Always-on's extra cost is smaller than that variation. A battery figure needs a longer test on battery power.
- **The user's first try, 12 Dec 2026:** ❌ 0 of 5 matched.
  - **What happened:** the user held ⌥Space *and* said the wake word ("Hey Mac, open downloads."). The key path recognized it correctly but didn't remove the wake word, so "Mac open downloads" matched nothing. Always-on stays out of the way while the key is held, so it didn't act either.
  - **Fix:** the matcher now removes a leading wake word whichever way the sentence arrived. 4 new unit tests; 44 pass.
- **Still to run:** the user's own voice again (no key needed with `--wake`), in a normal room; a longer false-trigger test (a podcast or video playing); battery drain over an hour.

## T-013 · The trained model inside TellMac (D-013)
- **Checks:**
  - the Swift version gives the same plans as the Python scorer (training/eval.py) on the held-out and public sets;
  - speed and memory;
  - in `tellmac listen`, a sentence the fast matcher doesn't know goes to the model;
  - plans at least 95% sure run; less sure ones wait on the panel;
  - "no command fits" does nothing;
  - nothing is learned during a dry run.
- **Repeat:**
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build -c release`;
  - `.build/release/tellmac model-test tests/planner/heldout.tsv` (and `public.tsv`);
  - `.build/release/tellmac model "<sentence>"`.
- **Result, 12 Dec 2026:**
  - **Same as Python, 8-bit model:**
    - held-out 25 of 32, 5 wrong actions, 2 with no plan;
    - public 136 of 182, 44 wrong actions;
    - the 95% rule lets through 1 and 4 wrong plans, and asks about 6 and 8 right ones.
  - **Speed:** model median 58 ms (release build). Memory peaked at 370–610 MB.
  - **End to end** (`tellmac listen --wake --dry-run`, speech through the speakers, Finder in front):
    - "Hey Mac, what's the battery percentage?" → battery, 99% sure, ran, done 0.70 s after the speech;
    - "turn up the volume" → volume up, 99%, 0.92 s;
    - "start a new document" → asked on the panel (59% sure), and ⌥Esc cancelled it;
    - "what's the weather?" → nothing, 0.81 s.
  - **Dry-run learning:** the first run learned 2 sentences during the dry run. That was a bug; it's fixed, and the 2 entries were removed. After the fix, 0 were learned.
  - **First-sentence delay:** 6.1 s in the first run (room-level bug, F-018); 0.70 s after the fix.
  - **Also after the change:** 44 unit tests pass (`tests/run-unit-tests.sh` now uses Xcode's tools); `tellmac check` is clean; 160 of 160 dry runs pass.
- **The user's own voice, 12 Dec 2026** (`tellmac listen --wake`, release build, 26 sentences):
  - **22 did something; nothing wrong ran.**
    - The model handled phrasings the fast matcher doesn't know at 95–99% confidence, in 80–200 ms: "what's the battery percentage", "can you go to the downloads folder", "turn up / turn down the volume", "open a new tab in Safari", "God, mission control" (misheard).
    - The fast matcher handled close Safari, move left/right, Mission Control, open and close Activity Monitor, and searches.
    - The user confirmed two unsure plans ("open Safari again", 94%; "please open Safari and then YouTube", 53%, which did only the first step).
  - **The 95% rule stopped three wrong guesses on misheard speech**, and the user cancelled each: "Mo left" → left half (51%), "Moo, right?" → volume up (21%), "open my VS code session" → open a file (13%).
  - **Nothing was done for 4:** "what's the weather" (correct), "open Microme" (misheard), "switch to energy and activity monitor" (unclear), "go to Chrome window" (should have switched to Chrome).
  - **Time:** after the user stopped talking, TellMac waits 0.75 s for a pause, then the command started 0.1–0.3 s later, up to about 1.4 s when the model had more to do.
  - **Found:**
    - app nicknames aren't known ("VS Code", "Chrome window");
    - a one-word second step ("…and then YouTube") is dropped;
    - saying "Hey Mac" every time is tiring. The user asked for a mode that listens to everything until turned off by voice or click.
- **Still to run:** a confirm-level command proposed by the model.

## T-014 · Conversation mode, nicknames, carrying the verb, model version 2 (D-015)
- **Unit tests:** 47 pass. New since T-013:
  - app nicknames ("vs code", "the chrome window");
  - carrying the verb ("open safari | youtube" → open YouTube; "turn off wifi | bluetooth" → Bluetooth off);
  - the battery sentence;
  - "go to / take me to / bring … to the front" for apps.
- **Conversation mode, first live test** (dry run, speech through the speakers, Finder in front, with the model-2 training running on the GPU at the same time):
  - ⌥⇧Space turned it on; "Open downloads." with no wake word ran; "That's all." turned it off.
  - **Failures:**
    - a chatter sentence came through as "." and went to the model, which guessed volume up at 77% and asked;
    - "Take a screenshot." came through as "What?".
    - One model call took 12.6 s because training held the GPU.
  - **Fixes:** text with no letters counts as nothing heard. In conversation mode, one-word utterances the fast matcher doesn't know and model plans under 50% are dropped quietly, and "not a command" doesn't flash the panel.
  - **Still open:** while a question waits on the panel, speech isn't listened to.
- **Conversation mode retest, 12 Dec 2026** (release build, GPU free, `--wake --dry-run`, speech through the speakers, Finder in front): ✅ 7 of 7.
  - "Hey Mac, keep listening." turned it on.
  - With no wake word: "Open downloads." and "Take a screenshot." ran. "What's the battery percentage?" ran, from a sentence learned in the user's own session.
  - Chatter ("I was telling my friend about the dinner last night.") → no command fits, nothing shown.
  - "That's all." turned it off ("Hey Mac" still works). "Open downloads." afterwards, with no wake word, was ignored.
  - **Panel, checked in screenshots (deleted afterwards, since they showed the user's windows):**
    - "TellMac · Sure, I'm listening. Just talk; say 'that's all' when you're done.";
    - then the lasting purple pill "Listening to everything · Say 'that's all' or click Stop", with a Stop button.
- **`--pause <seconds>`** sets the end-of-speech pause (0.3–2 s; default 0.75).
- **Learned sentences:** 9 learned in the user's session, 8 of them complete. One is incomplete ("please open safari and then youtube" → only open Safari, a 53% plan the user confirmed); learned sentences are checked first, so it would hide the new verb-carrying. Suggested to the user, who agreed; it was removed. That sentence now gives both steps through verb-carrying (open Safari → open YouTube, 100%).
- **Model version 2** (repeat: `TELLMAC_MODEL=<folder> ~/Library/Caches/TellMac/venv/bin/python training/eval.py heldout.tsv public.tsv fresh.tsv ~/Library/Caches/TellMac/datasets/massive-test.tsv`):
  - **Frozen 32:** 25 right, 3 wrong actions (version 1: 26 and 5).
  - **Fresh 58, unseen:** 50 right, 8 wrong (version 1: 47 and 11).
  - **MASSIVE test part, 2,655 unseen:** 2,571 right, 80 wrong, 3.0% (version 1: 2,468 and 186, 7.0%).
  - **Public 182** (categories seen in training since version 2): 153 and 28 (version 1: 136 and 44).
  - **With the 95% rule,** wrong model plans that would run without asking: frozen 1, fresh 0, MASSIVE 10 (version 1: 1, 1, 17).
  - **Data:** [results](tests/planner/results/2026-12-12-v1-v2.txt); analysis in F-019. TellMac now uses version 2 (version 3 since 16 Dec 2026: F-034, T-030).
- **Find fix:** 4 of the fresh set's wrong actions came from the fast matcher's bare "find {text}"; it now needs an on-page wording.
  - **After the fix, version 2 on the fresh set:** 53 of 58 right, 5 wrong actions. All 5 are model plans under 95%, so they would ask rather than run.
  - Frozen set unchanged (25, 3). Unit tests pass (47).

## T-015 · Typing into fields (D-016)
- **Unit tests:** 49 pass. They cover:
  - the type, type-in-field, press-enter, ask, start-typing and stop-typing phrasings;
  - text kept as said ("Type Hello, World." → "Hello, World");
  - "type I live in London" being plain typing, not typing into a field called "London";
  - assistant names ("chat gpt" → ChatGPT).
- **Live in a TextEdit test document, 12 Dec 2026:**
  - **`type-text`:** ✅ typed "Hello, World! TellMac typing test." exactly.
  - **`type-in-field` "search field":**
    - ✅ with the find bar open it typed into the find field, and the document was unchanged;
    - ✅ with the find bar closed it refused ("no field like 'search field'") rather than typing elsewhere.
  - **Clean-up:** the test document was emptied and deleted without saving. On-screen testing then stopped because the user was using the Mac.
- **`ask-ai`:**
  - The user OK'd one live question ("What is the capital of Peru?" to Claude). Before running it, a safety gap was fixed: while waiting for the prompt box, TellMac searched whatever app was in front. It could have typed into another app's chat box, an editor's for example. Now:
    - it only looks in the assistant's own app, or in the browser that opens the assistant's page;
    - just before typing, it checks again that this app is in front and has the keyboard focus.
  - **Live run, 12 Dec 2026:** ⚠️ Claude opened, but its window showed only an "out of date, update Claude" screen with no prompt box. TellMac stopped with "couldn't find Claude's prompt box", and nothing was typed or sent. Claude was quit again afterwards.
  - **Retry the same evening, with the user's go-ahead:** ✅ after two fixes.
    - **The "out of date" screen** was Claude still loading, plus an update notice in the corner. Once loaded, the app had its prompt box ("Write your prompt to Claude"), with plain Claude chosen rather than Code. No update was needed.
    - **Try 2:** stopped by the new check, with nothing typed.
    - **Try 3:** stopped by the new check, with nothing typed. Claude was in front, but macOS's system-wide "focused element" was empty, though Claude itself reported its prompt box as focused.
      - Fix: when the system-wide answer is empty, ask the front app.
    - **Try 4:** ✅ "Asked Claude in Claude", 1.7 s. Claude's window then showed the question and "Lima".
    - **Also changed:** when the assistant's app isn't running yet, TellMac now waits up to 30 s for the prompt box, instead of 12 s.
    - The Claude app was left open, showing the answer.
- **Typing mode:** not yet run live.
- **The user's typing test, 12 Dec 2026** (conversation mode, YouTube open in Safari):
  - **Failures:**
    - "Type MrBeast video in the textbox" typed nothing: "textbox" as one word wasn't a field name, so it tried the cursor's field, and there was none.
    - "Type in the search box for MrBeast video": that word order wasn't known.
    - "Go to Mission Control" matched the app *Mission Control* through "go to {app}" and waited 6 s for it.
    - "Oh, wait, it needs to. Okay, close Safari.": chatter in front of the command.
  - **Fixed:**
    - field names written as one word ("textbox" → text box); a generic "text box" picks the page's search field;
    - "type in the {field} for {text}";
    - "(go|switch) to mission control";
    - when a whole utterance doesn't match, its last sentence is tried.
  - **Unit tests:** 49 pass.
  - **Still unhandled:** "It did start close mission control" → the model chose open Mission Control at exactly 95%. Mission Control toggles, so the effect was right, but by luck.
- **From the user's conversation-mode test, fixed here:**
  - "Move to the left tab" → previous tab;
  - "Move right again" ("again" ignored);
  - "Open YouTube and MrBeast latest video" → search YouTube;
  - "that's all" said with conversation mode off now says so, instead of falling into the wrong branch.

## T-016 · Clicking inside windows (D-018)
- **Unit tests:** 49 pass. New cases:
  - "click Done", "press the Send button" and "open the downloads link" → click by name;
  - "Open the top note on the left" → position 1, thing "note", area "left";
  - "click the second result", "open the first video" and "click the last one in the sidebar" → click by position;
  - "show numbers", "hide the numbers", "click 7", "click seven" and "number twelve";
  - checks that "press enter", "open a new tab", "open the last download" and "go to the second desktop" are still not clicking.
- **What would be clicked, read only** (`tellmac targets <app> "<command>"`, which clicks nothing):
  - **Activity Monitor:**
    - "click Memory" and "click the CPU tab" → the Memory and CPU tabs;
    - "click inspect" → Inspector;
    - "select the first process" and "click the second one" → the first and second rows;
    - "click the stop button" → Stop (Activity Monitor then asks with its own dialog).
  - **Chrome:** nothing found. Its full-screen window was on another desktop: the toolbar was hidden above the screen, and the page wasn't shown to Accessibility (F-021).
- **Real clicks on a local test page in Safari, in the background** (`tellmac targets Safari "…" --click`; Safari stayed behind and the pointer didn't move):
  - "click the second result" → page title "clicked: result 2" ✅;
  - "click subscribe" → "clicked: subscribe" ✅;
  - "click remember me" → "clicked: checkbox" ✅;
  - "click delete all" → found, confirm-level, not clicked ✅ (only the panel can confirm it);
  - "open the top link on the left" → first "Side link two" (the header rule cut too much), then "Home" (no header rule on the left), then, fixed, "Side link one" ✅;
  - "click the first result" / "click the last result" → the first and third results ✅.
- **Clean-up:** Safari was opened for the test and quit afterwards.
- **Command model** (fresh set, Swift, after the new commands): 54 of 58 right and 4 wrong, with 1 wrong one over 95%: "Hey Siri, block off an hour" → mute (96%). It was already 94% in the earlier Python run; the model's prompt has no command list, so the new commands don't change it.
- **Not yet run live:**
  - the number badges (they only show while `tellmac listen` runs);
  - the panel question for a risky button;
  - clicking by voice in Notes, Mail or Finder.

## T-017 · The pill design pass (D-017)
- **Pictures** (`tellmac panel-preview <folder>`, drawn off screen so nothing appears on the screen): all nine states, with and without a notch. Saved as docs/images/pill.png and pill-no-notch.png.
  - **First version:** the contents were pushed out of view and the corners were square with white behind them (F-022). Fixed and checked again.
  - **Icons:** "?" and "!" showed as plain dots and were then too faint; now a white mark on the colour.
- **Unit tests:** 49 pass. `tellmac check` finds no problems.
- **Not yet seen live:** the spring, the wave following the voice, and clicking Stop / Run on the new buttons. `tellmac panel-demo` plays every state on screen in 45 s, for the user to try.
- **Heard words (the user's choice):** pictures checked: "“Open Safari”" while working, and an opened-up pill for "“Open the pod bay doors”" with "No command matches, so nothing was done".
- **Live words:**
  - **Pictures:** the caption line, with and without a notch; a long sentence is cut at the start ("…second note and then type hello world in the search bar").
  - **Through the live recognizer, with spoken files** (`say -o`, played nowhere; `tellmac listen --file … --show-words --dry-run`):
    - "Hey Mac, um, open Safari and then YouTube": 14 updates; captions "open" … "open Safari and then YouTube". In intent style: "→ Open Safari" … "→ Open Safari, then open youtube".
    - "Click on the second note and then type hello world in the search bar": 22 updates, word by word.
    - The final text was the same with live words on and off, for both files.
    - Fixed after the first run: a lone "Hey" showed before "Mac".
  - **Unit tests:** 52 pass, with 3 new ones for tidying and both styles.
  - **`tellmac settings`:** shows the caption setting; an unknown value is refused, and nothing is written.
- **The user's screenshots, 12 Dec 2026:** the "keep listening" and "stopped listening" cards stayed too long (6–8 s, expanded).
  - Now: short compact messages for mode changes, and reading-time limits for cards (D-017).
  - Unit tests: 56 pass. Not yet seen live.

### The user's live test log, 12 Dec 2026 (conversation mode: Notes, WhatsApp, Safari, Spotify)
Recorded without the names or note titles it contained.
- **Worked:**
  - "Um, open text edit" (model, 99%);
  - opening and quitting Notes, WhatsApp, Safari and Spotify;
  - "click on <a chat's name>" in WhatsApp found the chat, then "Type, hi …" typed into it;
  - "click on the 2nd / fourth / fifth note";
  - opening YouTube, Wikipedia and luma.com; closing tabs; "open applications"; "move left"; "that's it".
- **Problems:**
  1. **"Wait, not texted it, yes, open Notes app"** went to the model at 58% and was asked about. The fallback tries only the last *sentence*, not the last clause after a comma.
  2. **"Go to the top left note" / "click on the first note"** clicked the "Previous 7 Days" heading row in Notes, so every note number was one off. "Top left" was read as the thing "left note".
  3. **"Select previous seven days"**, **"show me number badges"** and **"and send"** aren't phrasings TellMac knows.
  4. **Names didn't match a note's title:** "click on <a note's title with a size in it>", where "40 centimetre" was said and the title has "cm", and one word was misheard, and a Spotify playlist name. Spotify may also need the "look again" for its tree (F-020).
  5. **"Search for MrBeast's latest video" with YouTube in front** searched Google. Only "open YouTube and …" in one sentence searches YouTube.
  6. **"Type in the search bar, MrBeast"** and **"type in the search bar"** typed into the cursor's field ("in the search bar …") instead of using the search bar.
  7. **"What do you see on the screen?" / "what options do you see in Spotify?"** have no command. "Show numbers" is the nearest.
  8. **"Close it"** → close window (model, 69%): no result line followed in the log.
- **Also:** my live "ask Claude" retries ran during this test and brought Claude forward. The user noted it was "conflicting with mine". On-screen tests now check first that the user isn't testing.

## T-018 · Badges and clicking in Notes, from the user's tests (D-018)
- **The user's screenshots after "show numbers" in Notes:**
  - the badges stayed after Notes was quit and VS Code came in front;
  - their numbers were unreadable ("12" showed as "1", others as stray marks);
  - the numbers were in no clear order.
  - From the log, the badges were up at 23:27:40 and gone by 23:29:11 (the minute's timer), but they should have gone when Notes quit.
- **The user's log (conversation mode, Notes):**
  - "Move to the first note" → no command;
  - "Click on <a note's title with "=" and a size in it>" → no name found (the note is titled with "H=40 cm");
  - "Click on note one" and "click on note one on the left" → read as names, so not found;
  - "Show numbers" → 30 numbers;
  - **Live words added no delay:** median 73 ms from letting go to the command starting.
- **Fixed:**
  - badges hide on an app switch, the app quitting, any click and the end of conversation mode; each badge draws its own number; numbering is in reading order;
  - heading rows are skipped;
  - "note one" is a position; "move to …" and "the top left note" are understood;
  - names are compared with symbols, units and near-spellings allowed;
  - "show me number badges" and "what can I click" are understood.
- **Read-only checks on Notes (opened in the background, nothing clicked, no note text printed, quit afterwards):**
  - "move to the first note", "click on note one" and "go to the top left note" all reached the same row, the first note;
  - "click on the second note" reached the next note, past the heading between them.
- **Name matching** couldn't be checked against Notes: a window opened in the background reports a zero size (F-024). It's checked with made-up labels instead.
- **Unit tests:** 56 pass. New:
  - the log's sentences;
  - "click the last one" (it briefly broke when "one" counted as a number) and "go to the top left note";
  - writing names the same way ("H=40 cm" ↔ "H equal to 40 centimetre");
  - near-spellings, and a name not on screen finding nothing.
- **New tool:** `tellmac targets <app> --why "<name>"` shows, for each item, only which of the spoken words its label has (other words as ·).

## T-019 · Clicking, the user's third test (D-018)
Recorded without the chat names and note titles in the log.
- **Worked:**
  - "click on <a chat>" in WhatsApp found it, once by part of its name;
  - "click on the first note" skipped the heading and selected the first note;
  - live words added no delay: median 59 ms from letting go to the command starting.
- **Problems, and fixes:**
  1. **"Show numbers" then "click on 21" → "no numbers are showing".** Putting badges up first takes old ones down, and that also forgot the numbers just made. A bug from T-018; fixed: taking badges down to replace them no longer forgets the numbers.
  2. **"Click on <a note's title>" → nothing found, twice.** A note row's label held only its first three pieces of text (a picture's description, the date, a word), not the title. Rows now give up to 10 pieces.
  3. **"Open <a chat's name>" → no command, while "click on …" worked.** "Open …" now clicks a label holding every spoken word in the front window, before the model is asked.
  4. **"Click escape" → looked for a button called "escape".** New command: press a harmless key.
  5. **"21 please"** with the badges up → not taken as a number. "Please", "number", "click" and "on" are now ignored around a number.
  6. **Conversation mode turned off at once the first time,** with no command heard. That comes from Stop or ⌥⇧Space; the log now says which, so a recurrence can be told apart from a click.
- **Unit tests:** 56 pass. New cases: the key phrasings, and strict name matching.

## T-020 · Clicking, the user's fourth test (D-018)
Recorded without the chat names in the log.
- **Worked, after the T-019 fixes:**
  - "show numbers", then "click on seven" → clicked the seventh item;
  - "click back";
  - "click on <a chat>";
  - "open <a chat's name>" → found it in the window and clicked it;
  - opening and quitting apps;
  - median 69 ms from letting go to the command starting.
- **Problems, and fixes:**
  1. **"Click on the 1st chat" in WhatsApp** → "couldn't find a list". Fixed: a column of similar items counts as a list. Checked with made-up layouts.
  2. **"Escape"** on its own, twice → not taken (a one-word utterance in conversation mode). Fixed: it's a command now.
  3. **Spotify:** "click on <a playlist>" found nothing; "show numbers" gave 3; "type … in the search bar" found no field.
     - Spotify, opened in the background for a read-only count, showed 16–17 items with either switch (F-025).
     - Built: look again after switching on Chrome's accessibility. Not yet checked with Spotify in front.
- **Unit tests:** 58 pass, including the column test and "Escape".

## T-021 · A crash and the end of sentences, the user's fifth test
Recorded without the chat name in the log.
- **Crash:** after "open <a chat whose name ends in emoji>" clicked the chat, TellMac died with a bus error inside macOS's emoji drawing (F-027).
  - Fixed: the pill leaves emoji out.
  - Unit tests: a name with emoji, a family emoji made of joined pieces, and text with %, # and accents.
- **Conversation mode didn't end:** "So, uh, wait, uh, that's it, thank you" (model 36%) and "Wait, thank you" (model, nothing).
  - Fixed: when the whole sentence doesn't match, its last one to three comma-separated parts are tried, longest first. Not when a part starts with "and" or "then", which means several steps.
  - "that's it, thank you" was also added as a way to end it.
  - "Uh", "um", "so", "yeah", "oh" and "wait" are now ignored at the start.
- **The model ran "Yeah, my laptop, uh, go to youtube.com"** at 82%: it asked on the pill and was confirmed, but the log didn't say so. It now prints "Confirmed (…)".
- **A bug in the last-sentence fallback (T-015):** it split sentences at every full stop, including the one in "youtube.com". It now splits only at a full stop followed by a space.
- **Spoken files** (`say -o`, `--dry-run --no-model`):
  - "Yeah, my laptop. Go to youtube.com" → understood as "go to youtube.com" → open youtube.com;
  - "So, uh, wait, uh, that's it. Thank you" → end conversation mode;
  - "Open Safari, then YouTube" → left for the model, not cut to "YouTube";
  - "Yeah, it's active. Open WhatsApp" → the synthetic voice was heard as "Open *with* WhatsApp", so no match. A transcription difference; the user's own live sentence worked.
- **Unit tests:** 59 pass.

## T-022 · Apps, search, windows and Finder, the user's sixth test
Recorded without the names in the log.
- **Worked:**
  - Chrome, a new tab, Mission Control in and out, and desktops left and right;
  - "keep this to the left" (model, 97%);
  - "ask Claude …", which took 11 s while Claude started;
  - "open downloads" and "open documents", "show numbers", "that's it, thank you";
  - 38 commands, median 73 ms from letting go to the command starting.
- **Problems, and fixes:**
  1. **"Open Finder" clicked the Finder row in Activity Monitor.** Finder lives in a system folder, so it wasn't in the app list, and the "open <name> on screen" fallback (T-019) found the word in the front window.
     - Fixed: every running app is in the app list too. "No, open Finder" now works through the comma fallback.
  2. **"Scroll down"** → the model guessed volume down (65%) and asked.
     - New commands: scroll down and up, to the top and bottom.
     - They work through Accessibility first (the scroll area's page actions, or its scroll bar). A scroll-wheel event at the window's middle is used only if that spot belongs to the app in front.
  3. **"Search for github.com in Chrome"** searched for "github.com in chrome". Fixed:
     - "in / on / using <a browser>" at the end of a search means that browser;
     - a web address on its own opens the site ("search for github.com" → github.com).
  4. **"Open Safari and keep it to the right"** → nothing (20%); **"keep it to the right"** → the model at 56%.
     - New phrasings: "keep / put / move / snap / send it to the left / right".
     - Now "Open Safari and keep it to the right" → open Safari, then the right half, fully certain without the model.
  5. **"Move left twice"** → nothing (49%). Fixed: "twice", "three times" … "five times" repeat commands that make sense again (desktops, tabs, volume, brightness, scrolling, undo, keys).
     - A spoken file "Next tab three times" → next tab ×3.
     - The synthetic voice said "move left twice" as "to ice".
  6. **"Open control panel"** → nothing; it now opens System Settings. **"Open Wi-Fi"** turned Wi-Fi on (model, 98%); "open <settings page>" now opens that page in System Settings.
  7. **"Ask Claude for <something>"** sent "for <something>"; "ask <assistant> for …" now drops the "for".
  8. **"Click on the first folder" in Finder** clicked the whole file area.
     - Finder's column view is a "browser" holding one list per column. TellMac took the browser as the list, whose one item was its scroll area. Read-only check on a background /Applications window, closed afterwards.
     - Fixed: lists inside are used. The main list leaves out sidebars (unless "on the left" is said), and of side-by-side columns it takes the rightmost.
  9. **"Open <the home folder's name, said as two words>"** found nothing: Finder's sidebar writes it as one word. Fixed: a name said as several words matches a label written as one.
- **Unit tests:** 59 pass, with the new phrasings and made-up names.

## T-023 · The browser in front, Enter, and web addresses: the user's seventh test
- **What went wrong:**
  - The user worked in Chrome, but "search for github.com" opened Safari (the default browser), so Safari was quit three times.
  - "Enter", "Return" and "Send" on their own were dropped as one-word chatter (5 times).
  - "Type GitHub.com and enter" typed the words "and enter".
  - "Search for github.com on this" searched for "github.com on this".
  - "github.com" on its own was dropped.
  - "Move to Chrome" needed the model (90%, confirmed).
  - "Open githab.com" (a mishearing) opened githab.com.
- **Fixed:**
  - Sites and searches open in the browser in front when none is named. "On this", "here" and "in this tab" are dropped as meaning that.
  - "Enter", "Return", "Send" and "Submit" on their own press Return.
  - "Type … and enter / then press enter / and send" types, then presses Return.
  - A web address on its own opens it.
  - "Move to <app>" switches to it.
  - **A misheard address one letter off a site TellMac knows** (same first letter, 6+ letters) goes to the known site: "githab.com" → github.com. Opening near-miss addresses is risky, because lookalike domains are used for scams. Other addresses are left as they are ("example.com").
- **Checked:**
  - every sentence above, with `tellmac match`;
  - a spoken file "Type github dot com and enter" → typed, then pressed Return (dry run);
  - unit tests: 59 pass.

## T-024 · Running multi-step plans reliably (D-021 part A)
- **Unit tests:** 60 pass, including knowing an app by its name or its bundle's name.
- **Live, from the terminal** (`tellmac model "open calculator and press escape" --run`; Calculator wasn't running, and was quit afterwards):
  - plan: open Calculator, then press Escape, found without the model (by parts, 100%);
  - step 1 opened Calculator, but it didn't come to the front, and after 8 s the rest was skipped: "Step 1 of 2 (Open an app): Calculator didn't come to the front within 8 s";
  - **so Escape was not pressed in the app that was in front (VS Code).** With the old fixed 0.6 s pause it would have been.
  - Why Calculator stayed behind: macOS doesn't let a command-line program bring another app forward (F-029). In the user's `tellmac listen` sessions apps do come forward (their logs: "open WhatsApp", then clicks in WhatsApp).
- **Changed after the test:** the wait is now 12 s, for slow-starting apps.
- **Still to check, by the user with `tellmac listen`:**
  - "open Calculator and press escape";
  - "open WhatsApp and click on the first chat";
  - "open YouTube and play the first video": the page has to load first.

## T-025 · Compound sentences (D-021 part B)
- **New test set:** `tests/planner/compound.tsv`, 51 sentences written and labelled on 15 Dec 2026 before anything ran on them:
  - two-step requests with "and", "then", "after that", "also" and commas;
  - "it / there" pronouns;
  - three- and four-step requests;
  - fillers and restarts;
  - typing and clicking chains;
  - 6 sentences with "and" that must not be split;
  - one with a part TellMac can't do.
- **Scoring:** expected plans can now name values ({app=Safari}) and give whole alternative plans (`||`). Rows meaning "this, or nothing" still score as before; the fresh set stayed at 54/58.
- **Results** (`tests/planner/results/2026-12-15-compound.txt`):
  - before part B: 34 of 51 right, 15 wrong (6 would have run without asking), 2 no plan;
  - after the first pass: 49 of 51. Both misses came from "next" splitting "next desktop", and "the" matching an app named "The …";
  - final: **51 of 51**, none wrong.
- **The other sets, unchanged:** fresh 54/58, cases 24/29, held-out 26/32, public 152/182. No public miss comes from the new step planner.
- **A caution:** the compound set was written before running, but fixes were made against it. A second set, written and run only once, will judge model version 3.
- **Unit tests:** 63 pass. New: splitting, plans with "it" / "a new one" / "on the left", sentences not to split, and "open desktop".

## T-026 · Parts A and B live, the user's eighth test
- **Worked:**
  - "Open WhatsApp and put it on the left": the step plan waited for WhatsApp to open (10.9 s from the wake word), then snapped it;
  - Mission Control in and out; quitting apps;
  - median 79 ms from letting go to the command starting.
- **Bug 1, from part B: "That's it, thank you" stopped ending conversation mode.**
  - The step planner split it at the comma into "end conversation" twice and sent that to the plan runner. Conversation mode is handled by `listen` itself, so the plan failed ("not built yet") and the mode stayed on (twice in the log).
  - Fixed:
    - commands `listen` handles itself (conversation and typing modes, listening on/off, cancel) never go into a plan;
    - the same command twice in a row is merged, unless it makes sense twice;
    - a whole-sentence match gives way only to 2+ different commands.
  - Checked: a spoken "That's it, thank you" → one "end conversation"; "scroll down and then scroll down again" still gives two scrolls.
- **Bug 2: "Open Safari and put it on the right"** opened Safari, then failed: "Right is greyed out in Safari right now". Its window was there, but the menu wasn't ready yet.
  - Fixed: right after an app has opened, a step that finds its menu item greyed out waits 0.5 s and tries again, up to four times.
- **"Go to desktop"** went to the model (Desktop folder, 57%) and wasn't confirmed. The user meant the main desktop, so "go / switch / move / take me (back) to the (main / first / home) desktop" now goes to Desktop 1. "Show desktop" and "open desktop" (the folder) are unchanged.
- **Unit tests:** 64 pass; the compound set stays 51 of 51.

## T-027 · Parts A and B live again, the user's ninth test
- **Worked:**
  - "Go to desktop" → Desktop 1 (the T-026 change);
  - "Open Notes app and put it to the left" → opened, waited, snapped (5.5 s);
  - "Open Safari and put it to the right" → worked this time: the greyed-out retry from T-026 did its job (7.3 s);
  - "That's it, thank you" → ended conversation mode.
- **Problem: "Open a new tab in Safari and search."** The model planned new tab, then "search a site" with no site and no words (67%). It was asked about and confirmed, then step 2 failed ("say which engine").
  - **Fixed:** a model plan in which a step lacks a value its command can't do without (the values every way of saying it has) is not offered. That sentence now gives "no plan" instead of a question that can't succeed.
- **Unit tests:** 65 pass, including the values each command needs.
- **Building the version-3 data:** bulk labelling with the debug build of `tellmac match-file` was about 10× too slow (one batch still unfinished after 10 minutes). It was stopped and rerun with the release build.

## T-028 · Version-3 data and the Colab training, checked before the real runs (D-021 part C)
- **Labels:** the first labelling run had MASSIVE's labels shifted one place ("explain" → a search for "what happened to katy perry"). `match-file` skips empty lines, and a request that was only a wake word became empty. The labeller now pairs results by the sentence `match-file` echoes. Second run: **0** labels whose words aren't in their sentence (all 41,000 rows checked).
- **Label samples read by eye:** click labels without purposes or positions, typed and searched text without places, no clicks from MASSIVE. Rare misreadings remain ("the last name field" as "the last *name field*"), the same as the matcher at runtime.
- **Leaks:** **0** sentences of compound, compound2, heldout, fresh and public appear in either training set (after normalising). No personal data in either set (grep).
- **Trial run 1** (400 version-2 examples on a T4, 100 steps): upload, training, merge, download, 8-bit conversion and `TELLMAC_MODEL=<folder> tellmac model` all worked. The model wrote every value name in the data into each call (`force_quit_app{app:whatsapp,app1:None,…}`): Hugging Face's JSON loader gives all examples the same columns. **Fixed:** examples are rendered and tokenized from the JSON by the script, which stops on any "None".
- **Trial run 2:** the learned part of each example is only the answer (`call:open_trash{}`, `No TellMac command does that.`). Batch 32 trains 28.5 examples a second against 14.3 at batch 8, so the real runs use batch 32.

## T-029 · Model plans with made-up values, and a blind near-miss test (16 Dec 2026)
- **Problem:** a model can make up a value. The retrained balanced model (F-033) planned "open site *macbook.com*" for "Open the website for OSXDaily.com", and "keep awake for *10* minutes" for "keep my Mac awake for an hour". `model-test` counted both as right, because it checks the command, not the value.
- **Fixed:** a model plan with a value that wasn't said isn't offered, like one missing a value (T-027).
  - A value counts as said when its words are in the sentence; when it's a name said with or without spaces or dots ("text edit", "washington post" for washingtonpost.com, "news dot ycombinator dot com"); or when words of the sentence mean it on this Mac: a nickname ("chrome", "vs code"), the start of a Settings pane ("privacy", "wifi"), a number or position ("seventy", "the second").
  - A device, VPN or Focus name needs only one of its words ("my airpods" for AirPods Pro).
  - Known limit: a converted value isn't recognised ("an hour" as 60 minutes), so such a plan gives "no plan".
- **Unit tests:** 66 pass, including made-up and said values.
- **Effect, all test sets, same models:**
  - version 2: nothing right lost; 2 MASSIVE plans refused, both for requests that should get "nothing"; MASSIVE 2,572 / 2,655 (2,570 before);
  - retrained balanced model: 12 plans refused, every one with a value nobody said: the two above; "Show me pictures of my kids" → switch to Photos; "please begin clash of clans" → switch to Contacts; "seven hundred" → volume 70; "divide two hundred by four" → volume 40; "can you please advise" → ask *ChatGPT* about "advice"; "Click" → click *unmute*. MASSIVE 2,504 (2,496 before); held-out 28 (29 before: the 10-minute plan had counted as right).
- **New test set, `tests/planner/nearmiss.tsv`:** 53 sentences written before the third round of version-3 data, never tuned against.
  - 38 Mac-like requests TellMac can't do: room lights, opinions about music, files by date, "is X on?" questions, news, accessibility features, people, timers.
  - 15 close ones it can: brightness, music, mute, downloads, battery, network, Do Not Disturb, dark mode, Bluetooth, screenshot, web search.
  - Before round 3: version 2 **42**, retrained balanced **46**, large **42**; none would run a wrong plan without asking.
  - The balanced model's misses: "I need more light over here" → brightness up (0.92); "Is night shift on right now?", "Is my Mac set to dark mode?", "Are my notifications silenced?" → turn them on; "Which wifi network am I connected to?" → nothing.
  - After round 3: balanced3 **50** (F-034). Its misses: "Start recording my screen" → screenshot (0.50, asked first); "It's hard to see, my display is too dim" and "Which wifi network am I connected to?" → nothing.

## T-030 · Everyday brightness and battery wording in the fast matcher; model version 3 in use (16 Dec 2026)
- **Problem:** the fast matcher knew only exact phrases ("brightness up", "brighter", "battery level"). Everyday wording ("turn up the brightness", "dim the screen", "battery percentage", "what's my battery at") went to the model, so it worked or not depending on the training: balanced3 said nothing to brightness, balanced4 to battery questions (F-034).
- **Added to the catalog:**
  - brightness up: "(turn up|increase|raise) [the|my] [screen|display] brightness", "[make] [the|my] (screen|display) brighter", "brighten [up] [the|my] (screen|display)", "more brightness", "[the|my] (screen|display) is too (dark|dim)";
  - brightness down: the same with turn down, decrease, lower, reduce, dim, dimmer and darker, "less brightness", and "… is too bright";
  - battery: "battery [level|percentage|percent|status|life]", "how much (battery|charge) [is left|do i have [left]|left|have i got]", "(what is|what's) [my|the] battery [level|percentage|at]", "is [my|the] battery low", "check [my|the] battery".
  - Every brightness phrase names the screen, the display or brightness itself, so "dim the lights", "increase the brightness in the room" and "turn up the brightness of the lamp" still match nothing.
- **Unit tests:** 66 pass, with 11 new phrasings and 3 near misses in the matcher's tables. "what's" is written out in the catalog as speech-to-text spells it; "what is" alone didn't match "What's".
- **Model version 3 in use:** with no `TELLMAC_MODEL`, `tellmac model "I want to see the desktop"` gives balanced4's plan (open the Desktop folder), not version 2's (show desktop).
- **Effect on the test sets,** with balanced4:
  - cases 21 → **23** and nearmiss 49 → **50**: the battery questions are right again. Held-out 25, fresh 58, public 157, compound 51 and compound2 39 are unchanged.
  - MASSIVE: 2,598 of 2,655, unchanged. Wrong model plans sure enough to run without asking: 7, down from 8, because "turn up the brightness" is now the matcher's.
  - 11 test sentences now go through the fast matcher instead of the model. 10 expect brightness or battery ("What's the battery percentage?", "Increase my screen brightness", "Make the screen dimmer"…). The other is MASSIVE's "turn up the brightness", which MASSIVE marks "nothing" but is right on a Mac; balanced4 already answered it the same way.
  - The phrasings were chosen after seeing the models miss brightness and battery sentences, so for these 11 sentences the test sets now check the catalog rather than an unseen request. No test sentence was copied into the catalog.
- **Not done:** the same gap for volume ("turn up the volume", "lower the volume", "make it louder"), saving ("save my work") and help ("what can you do"), in BACKLOG for the user to decide.

## T-031 · Everyday volume, saving and help wording in the fast matcher (16 Dec 2026)
- **Problem:** as for brightness (T-030), the fast matcher knew only exact phrases ("volume up", "louder", "save this", "what can i say"). "turn up the volume", "save my work" and "what can you do" went to the model; balanced4 said nothing to the last two.
- **Added to the catalog:**
  - volume up: "(turn up|increase|raise) [the|my] (volume|sound)", "make (it|this|the sound|the music) louder", "more volume", "(it's|it is|this is) too quiet", "[the] volume is too low";
  - volume down: the same with turn down, decrease, lower, reduce, quieter, "less volume", "too loud", "[the] volume is too (high|loud)", plus "softer" and "turn (it|the sound|the music) down";
  - mute: "(turn|switch) [the] sound off", "(turn|switch) off the sound";
  - save: "save my (work|document|file|changes)", "save (it|[the] changes)";
  - help: "what can you do", "what can i (ask|do)", "list [all] [the] commands", "what commands (are there|can i (use|say))".
  - Whole sentences only: "turn up the volume on the tv", "save this song" and "what can you do about the weather" still match nothing.
- **Unit tests:** 66 pass, with 13 new phrasings and 3 near misses in the matcher's tables.
- **Effect on the test sets,** with balanced4: held-out 25 → **26** ("save my work"), public 157 → **158** ("What can you do?"); the other six sets are unchanged (MASSIVE 2,598). 8 test sentences now go through the fast matcher instead of the model, all of them right: "make it louder please", "save my work", "Turn up the volume", "Lower the volume", "Increase the volume", "What can you do?", MASSIVE's "raise volume" and "reduce volume". As in T-030, the phrasings were chosen after seeing the models' misses; no test sentence was copied into the catalog.
- **Still missed:** "turn the volume all the way down" (T-032), and MASSIVE's "turn off the sounds", "i can't hear you" and "do not talk", which are left to the model.

## T-032 · Values said in another unit; the refused plan named; numbers in the scorer (16–17 Dec 2026)
- **Problem:** the made-up-value check (T-029) took a number only as said. A right plan of 60 minutes for "keep my Mac awake for an hour" would be refused, and a wrong one of 2 minutes for "two hours" passed, because "two" was said.
- **Fixed:** given the command, the check reads numbers in the command's own unit (`Matcher.convertedNumbers`):
  - keep-awake counts minutes: "an hour" 60, "half an hour" 30, "an hour and a half" or "one and a half hours" 90, "two hours" 120; a number said with "hours" can't be minutes;
  - set-volume is a percentage: "max", "full" or "all the way up" 100, "all the way down" or "minimum" 0, "half" 50;
  - other commands as before.
- **What balanced4 really plans:** "an hour" → 1 minute; "half an hour" → 2; "two hours" → 2 (0.99: before this change it would have run without asking); "turn the volume all the way down" → volume 100; "set the volume to max" → 1. All are refused now. None was a right conversion, so today's gain is the refusals; the conversions are ready for a model that makes them.
- **The refused plan is named** in the "how" label, in `tellmac model` and in test results: "model, made-up value: keep-awake n=2", "model, incomplete: …".
- **Scorer:** an expected value and a planned one are compared as numbers when both are ("two" = 2), as `Runner` runs them. "Go to desktop two and open Terminal" had counted as a wrong plan in every earlier comparison, and so had OVOS's "set volume to twenty" (T-033).
- **Unit tests:** 66 pass, with 14 new value checks (9 said in another unit, 5 refused).
- **Effect on the test sets,** with balanced4: no test sentence says hours or volume words, so the check changed nothing. The scorer fix adds "Go to desktop two and open Terminal" for every model (compound2 39 → 40 for balanced4).

## T-033 · OVOS's test file as another test set (16–17 Dec 2026)
- **What:** `training/ovos_test.py` writes `~/Library/Caches/TellMac/datasets/ovos-test.tsv` (not committed) from OVOS's intents-for-eval test file (Apache 2.0, OpenVoiceOS): 1,750 requests to a voice assistant, kept out of training. Each sentence is kept once: 1,385 requests.
  - 1,137 TellMac can't do: calendar, calls and messages, weather, timers, smart home, navigation, news, questions, chit-chat.
  - 248 it can: pause, resume, skip, mute, the volume to a level, restart, shut down, plus screen brightness to a level and the language setting, where nothing counts as right too.
  - Left out: "set the brightness to 50", which OVOS files both as the screen and as the lights, and 6 "nothing fits" requests the fast matcher reads as a command.
- **Found while building it:** the fast matcher misreads some noisy requests (OVOS's speech-recognition-noise split): "kite weather" → quit the Weather app; "clock 90 seconds for me", "clock me at 8 minutes for laundry" and "click goodbye" → click a button; "play the last story again" and "read the latest messages" → click a place in a list. In BACKLOG.
- **Scores,** same build and scorer (T-032):

  | | v2 | balanced3 | balanced4 |
  |---|---|---|---|
  | right | 1,201 / 1,385 | **1,245** | 1,201 |
  | commands | **151** / 248 | 133 | 141 |
  | nothing fits | 1,050 / 1,137 | **1,112** | 1,060 |
  | wrong plans, any confidence | 145 | **58** | 129 |
  | wrong plans sure enough to run without asking | 22 | **5** | 9 |
- **Weakest for balanced3:** shutting down (2 of 31: "shutdown", "power off", "turn it off" get nothing), resuming (7 of 27: "unpause the music", "keep playing"), restarting (8 of 24: "restart", "reboot"). Nothing runs. The fast matcher knows "shut down" and "restart the computer", but not "shutdown", "reboot" or "unpause".
- **Wrong plans sure enough to run:**
  - balanced3: "kill the sound for now" and "be quiet" → mute; "snap the lock shut" → lock screen; "send me to home please" → press Enter; "send it to sleep permanently" → delete immediately, which voice can't run (keyboard-and-mouse only);
  - version 2's 22 include volume levels taken as one step ("turn the volume up to seventy" → volume up, 1.00), "make it dark please" → dark mode, "good night" → mute;
  - balanced4's 9 include "restart" → restart the front app (0.98) and "dim everything to 30" → volume 30.

## T-034 · Balanced3 as TellMac's model; two more brightness wordings (17 Dec 2026)
- **Change:** TellMac loads balanced3 (F-035). Two brightness wordings balanced3 missed go to the fast matcher: "screen's" or "display's" before "brightness", and "a bit" or "a little" after it ("turn up the brightness a bit", "Increase my screen's brightness").
- **Loaded model:** with no `TELLMAC_MODEL`, "Lock the front door." gets no plan (balanced3); balanced4 would lock the screen.
- **Unit tests:** 66 pass, with 3 new phrasings.
- **Effect,** balanced3 with the same build before and after: held-out 26 → **27** and public 166 → **167** (those two sentences, both chosen from these misses); nothing else changed. Our six sets **363** / 394 (3 wrong plans sure enough to run), nearmiss 50 / 53, MASSIVE 2,621 / 2,655 (3), OVOS 1,245 / 1,385 (5).

## T-035 · Balanced3 and the new wordings live, the user's tenth test (17 Dec 2026)
Release build of `6ef3386`, `tellmac listen --wake`, mostly in conversation mode. Recorded without the chat name or the people's names heard.
- **Worked:**
  - the fast matcher: "Turn up the volume", "Turn it down", "Can you turn the brightness up?", "What's my battery at?", "What can you do?", "Open the calculator", "Close WhatsApp, then open WhatsApp" (two steps), "Click on <a label> and then escape" (a loose name match, then Escape), "That's it, thank you";
  - balanced3, asked on the pill and confirmed: "Make it a bit quieter please?" (volume down, 88%), "Make it a little louder." (volume up, 70%), "Get me to GitHub, please." (github.com, 72%), "Exit WhatsApp" (quit, 92%);
  - balanced3, asked and rightly not confirmed: "Turn it down a little." → scroll down (65%; the user meant brightness), "Better shows me battery wow." → battery (77%);
  - **no command, rightly:** the weather, a reminder, "can you hear me?", and 7 sentences of the user talking to someone else while conversation mode was on. None of them ran anything;
  - from letting go to the command starting: 34–106 ms through the fast matcher, 330–675 ms through the model; 0.9–2.4 s from the wake word.
- **Missed (no plan, nothing done):**
  - "Can you turn the brightness up a bit?", "Turn down the brightness a little bit.", "Turn the brightness down a little." (model 49%): the fast matcher has "a bit" and "a little" only in "turn up the brightness …", not in "turn the brightness up …", and no "a little bit";
  - "Turn the brightness down, <a misheard word>.": the comma fallback tries only the last parts;
  - "A little louder?" and, from the matcher, "Make it a little louder.": "louder" and "make it louder" are phrases, but not with "a little";
  - "Pull up the calculator for me.": no "pull up {app}";
  - "Okay, that's it. thank you so much.": no "thank you so much", and the last-sentence fallback tried only "thank you so much";
  - "Exit WhatsApp" needed the model: no "exit {app}".
- **Ran from a mishearing:** "Better." → battery, through the matcher's tolerance for small mishearings. Harmless here; a one-word request matched this loosely could be another command.
- **The first model request took 1,870 ms;** later ones 100–220 ms. The model already answers one sentence when it loads, to warm it up, so the slow first request has another cause, not yet found.
- **The user's feedback, said during the test:**
  - the help answer should be written better (it prints every phrase pattern, brackets and all);
  - simple exchanges such as "are you active?", "can you hear me?", "are you working?" should get an answer;
  - "the transcript" isn't working very well (not yet clear which part).

## T-036 · The live test's missed wordings in the fast matcher; values said another way (17 Dec 2026)
- **Change:** the fast matcher takes the wordings the live test (T-035) and the large test sets (T-032, T-033) showed it missing:
  - "a bit", "a little" or "a little bit" with the volume and brightness commands ("turn the brightness down a little", "a little louder", "make it a bit quieter"), and "turn the brightness up / down";
  - "pull up / bring up / fire up {app}" and "exit {app}";
  - "that's it, thank you so much" ends conversation mode;
  - "keep my mac awake", with "for an hour", "for two hours" or "for half an hour";
  - "shutdown", "power off the mac" and "reboot" (they still ask first), "unpause", "mute the system", "show me my downloads / documents", "make this window take up the whole screen".
- **Values said another way:** a number slot takes a value said in another unit, read as the command's own: keep-awake's minutes ("an hour" → 60, "an hour and a half" → 90) and set-volume's percent ("turn the volume all the way down" → 0, "set the volume to max" → 100). It reads them as the made-up-value check does (T-032).
- **"Turn it down"** means volume, as before. D-022 makes it follow the last thing changed.
- **Checked unchanged:** "exit full screen", "exit mission control", "turn off the screen" and "turn the volume up" keep their own commands. "bring up a fresh tab" and "keep my mac awake for a while" match nothing.
- **Left to the model:** "i'd like to see my downloads".
- **Unit tests:** 66 pass, with 18 new phrasings, 5 values said another way and 2 sentences that must not match.
- **Effect on the test sets** (frozen build, same models before and after):
  - balanced3, TellMac's model: held-out 27 → **28** ("keep my mac awake for an hour"), cases 21 → **22** ("turn the volume all the way down"); our six sets 363 → **365** / 394. The other sets are unchanged in total: nearmiss 50, MASSIVE 2,621;
  - OVOS stays 1,245: "shutdown" and "power off the computer" are now right, but two requests labelled "nothing" now act. "thank you so much" ends conversation mode, and "pull up my messages" opens Messages. Both are harmless, and the second is arguably right on a Mac;
  - balanced4: held-out 26 → 27 and cases 23 → 24 (the same two), OVOS 1,201 (plus "unpause the music", minus "thank you so much");
  - as in T-031, the two test sentences were known misses (T-032) before these phrasings were written.

## T-037 · The user's answers after the live test: "it", the help answer, simple replies (D-022) (17 Dec 2026)
- **"It" follows the last thing changed:**
  - "turn it down a little" or "turn it up" with brightness changed last → brightness down / up;
  - with the volume changed last, or nothing → volume;
  - "make it louder" or "turn the volume down" stay volume, whatever changed last;
  - volume-changing commands are set-volume, mute and unmute too; brightness-changing ones are brightness up and down.
- **The help answer:** `tellmac run help` prints the pill's line, "Try “open Safari”, “turn it up”, “put it on the left”", then 16 groups of plain example sentences ("Display: a bit brighter · a bit dimmer · dark mode on · …").
- **Simple replies:** `tellmac run are-you-there` → "Yes, I'm listening."; "are you there", "can you hear me", "is this working" and "hello" match it. "hello there, how was your weekend" still matches nothing.
- **Unit tests:** 67 pass, with `itFollowsTheLastChange` and three replies. The 30-second window and `tellmac listen`'s part aren't covered by them; none of it has run live yet.

## T-038 · The listening session moved into a shared library (D-023 step 1) (17 Dec 2026)
- **Change:** `ListenSession` moved from the `tellmac` tool to a new library, `TellMacListen`. Two helpers moved with it: running a plan's steps (`StepPlans`, from `PlanCommand`) and the model's flow for a sentence (`ModelPlans`, from `ModelCommand`). `tellmac listen` keeps its options, its terminal output, and Ctrl-C. Saying "stop listening" with always-on off still quits the tool; TellMac.app will set `onStopListening` to pause instead.
- **Checked, with the release build:**
  - unit tests: 67 pass;
  - `tellmac model-test` on held-out and compound2: every line the same as the run before the move;
  - spoken files (`say -o`, `tellmac listen --file … --dry-run`): "Turn up the volume" → volume up; "Keep my Mac awake for an hour" → keep-awake, 60 minutes; "Are you there?" → the reply; "Open Safari and put it on the left" → two steps; "Make it a bit quieter, please" → volume down; "Could you make the screen a little dimmer" → nothing with `--file` (it doesn't load the model; in `listen` it goes to the model, F-037).

## T-039 · TellMac.app in the menu bar (D-023 step 2) (17 Dec 2026)
- **Built:** `scripts/make-app.sh` → `dist/TellMac.app`, 46 MB without the model, signed ad hoc with the hardened runtime. `codesign --verify --strict` passes.
- **Self-test, from inside the app:** the commands bundle and MLX's GPU library are found in `Contents/Resources`; 180 commands; the command model plans "make it a bit quieter please" → volume down (89%).
- **Runs without Xcode:** the build's links to Swift libraries inside Xcode are removed. The one Swift library it loads, `libswiftCompatibilitySpan`, is part of macOS 26 (`/usr/lib/swift`). `scripts/make-app.sh` fails if the app links any library outside macOS.
- **Signature:** ad hoc with the hardened runtime (`flags=adhoc,runtime`), entitlements for the microphone and Apple Events only, Apple silicon only (`arm64`; MLX needs it).
- **Also:** the `tellmac` tool still builds and runs (a spoken "Turn up the volume" → volume up, dry run); unit tests: 67 pass.
- **The user opened it (18 Dec 2026):** five ⌥Space commands ran (the listen log). "Hey Mac" seemed not to work: it was off, the default, and nothing said so. The menu's switch was never turned on, since `settings.json` was never written. The setup window (T-040) now turns it on at its shortcut step.

## T-040 · The first-run setup window (D-019, D-023 step 3) (18 Dec 2026)
- **Built:** `scripts/make-app.sh` passes; the self-test from inside the app is the same as T-039. The `tellmac` tool builds, and unit tests: 67 pass.
- **Pictures:** `tellmac setup-preview` draws all six steps in dark and light (docs/images/setup/). Checked by eye:
  - the layout and copy are the approved ones;
  - light mode keeps the shapes, with white cards on TellMac's white and darker green and orange for text;
  - a keycap's label wrapped and its shadow fell on the letters; fixed.
- **Read through every flow** (first launch, a later launch with a permission missing, reopening setup, Pause, "stop listening") and fixed four bugs:
  - Pause was undone within half a second: the check that retries a taken ⌥Space registered it again;
  - "Hey Mac" didn't start at the shortcut step when the setting was already on;
  - a failed speech-model install left the menu at "Getting ready…" with no Try Again;
  - the window was redrawn twice a second even when nothing changed.
- **Build time:** one release build took 627 s instead of about 80 s. The file type-checks in 7 s. This Mac has 8 GB and was using 7.7 GB of swap with TellMac and its model running. With TellMac quit, the next build took 172 s.
- **The user's first try (18 Dec 2026), stuck at the permissions step:**
  - **The window was a title bar too tall:** 680×548, not 680×520. macOS adds a title bar's height to the size asked for, even when the content runs under it. So the step dots were cut off at the top, with an empty strip at the bottom. Fixed: the frame is set after, the views ignore the title bar's safe area, and the self-test checks the size (680×520, close button 14 pt from the top).
  - **App control stayed "Open Settings":** most likely the ad-hoc signature. Each rebuild is a different app to macOS, so the TellMac already switched on in Accessibility was the previous build. Not confirmed: tccd's log isn't readable here.
    - The step now says so ("Already on? That's an older copy: remove it with −…").
    - Its button asks macOS again, which puts TellMac back in the list after the old copy is removed.
    - The self-signed certificate (D-023 step 4) ends this for rebuilds.
  - **"Menu bar icon: Hidden now" was right:** TellMac had no window in the menu bar (the window list). macOS 26+ shows a new app's icon only once it's allowed in System Settings → Menu Bar, whose page has "Allow in the Menu Bar". The button opens that page.
- **Not yet checked (the user's step, because macOS asks for permissions on screen):**
  - the window in both appearances, and that its step dots line up with the close button;
  - each permission's Allow, and the window coming back to the front;
  - the microphone test's live wave and words;
  - ⌥Space showing "Works", and the "Hey Mac" switch;
  - the try-it ticks;
  - Done turning on open at login;
  - Back, Return and ⌘W.

## T-041 · Signing, the model inside the app, and the .dmg (D-023 step 4, D-024) (18 Dec 2026)
- **The certificate** ("TellMac Self-Signed", in the user's login keychain): a test copy signed with it showed `Authority=TellMac Self-Signed`.
  - Its designated requirement is `identifier … and certificate root = H"9945…4ba9"` instead of a `cdhash`, so it's the same for every build.
  - The first signings asked for the keychain password, several times. Importing the key with `-T /usr/bin/codesign` wasn't enough, and Claude's time limits stopped attempts while the prompt waited.
  - After the user chose Always Allow, a signing took 0.2 s with no prompt.
- **TellMac.app (build 92, 350 MB):** signed by the certificate with the hardened runtime (`flags=runtime`). The self-test passes:
  - the commands and the GPU library load from inside the app;
  - the setup window is 680×520;
  - the command model loads from inside the app and plans "make it a bit quieter please" → volume down (89%).
- **The .dmg** (`dist/TellMac-0.1.0.dmg`, 290 MB, compressed with LZFSE): signed the same way. `make-dmg.sh` mounts it out of Finder's sight, checks the app's signature inside, and checks the Applications link.
- **Also:**
  - the `tellmac` tool still loads its model from `~/Library/Caches/TellMac/models` ("make the screen a little dimmer" → brightness down);
  - unit tests: 67 pass;
  - the models step's pictures say "comes with TellMac".
- **The user's run (18 Dec 2026):** after removing the old ad-hoc TellMac from Accessibility, the user opened the signed build and went through the setup: "yup working". Afterwards the app ran from `dist/`, with setup marked done and "Hey Mac" on.
- **A rebuild keeps the permissions (18 Dec 2026):**
  - the user quit TellMac and Claude rebuilt it: build 92 → 97, a new code hash (`3d59542d…`), the same certificate and designated requirement;
  - the user opened it without re-allowing anything in System Settings, and both "Hey Mac" and ⌥Space ran commands.
- **Not yet checked:**
  - opening the .dmg and dragging to Applications;
  - Gatekeeper's warning on another Mac.

## T-042 · The history, checked before going public (D-025) (18 Dec 2026)
- **Every version of every file, in all 93 commits** (`git rev-list --all | xargs git grep`), printing only commit and file names, never values:
  - no API keys or tokens: NVIDIA `nvapi-`, Hugging Face `hf_`, `sk-`, any `FREEINFERENCE`/`NVIDIA`/`HF` key with a value, private-key blocks;
  - no `.env`, `.p12`, `.pem` or `.key` file was ever committed;
  - no personal words: the user's names, the Wi-Fi name, other people's names from the live tests, home-folder paths.
- **Commit messages:** none of those words.
- **Authors:** one name, the user's GitHub username. One email, the user's personal address, in the author and committer fields only.
- **The email rewritten** to GitHub's noreply address with `git filter-repo --mailmap`, after a backup bundle of the whole history. Checked after:
  - all 94 commits keep the same files (tree hashes), dates, names and messages;
  - every author and committer email is the noreply address, and the personal address appears nowhere in the commit data;
  - this repo's `user.email` is now the noreply address, for later commits.
  - The commit hashes changed, as they must. Nothing had been pushed.

## T-043 · Releases on GitHub (18 Dec 2026)
**v0.1.0, the first release:**
- **What's published:** `v0.1.0` (an annotated tag on the README commit; the app's code is build 97's), with `TellMac-0.1.0.dmg`. The notes cover the requirements, installing, opening a self-signed app (Open Anyway), the SHA-256 and the Gemma notice.
- **Checked through the GitHub API:**
  - it's published, not a draft or a pre-release, and `releases/latest` is v0.1.0, which the README's Download link needs;
  - the uploaded .dmg is 288,185,127 bytes with SHA-256 `399f6cca…3105bdd`, the same as the local file;
  - the repository is public, and GitHub detects the GPL-3.0 licence.
- **The upload** took about four minutes, at about 1 MB/s. The first `git push` had timed out (HTTP 408); a retry with a bigger `http.postBuffer` worked.
- **Not yet checked:** downloading it on another Mac, including Gatekeeper's warning and Open Anyway, and the setup there.

**v0.1.1, the changeable talk key (D-027):**
- **Published:** the tag `v0.1.1` on the version commit, build 107, with `TellMac-0.1.1.dmg` and the same file as plain `TellMac.dmg`. The notes add "What's new" and how to update from 0.1.0. Sizes are now in decimal megabytes, as Finder shows them: the .dmg is 287 MB, and the app needs about 370 MB.
- **Signed** by "TellMac Self-Signed", with the same designated requirement as v0.1.0 (certificate root `994502fa…`), so permissions carry over to the update.
- **Checked through the GitHub API and `curl`:**
  - published, not a draft or a pre-release, and `releases/latest` is v0.1.1;
  - both files are 287,293,121 bytes with SHA-256 `8872f6b2…d4b51fe3`, the same as the local file;
  - `releases/latest/download/TellMac.dmg` leads to v0.1.1's file and serves all 287,293,121 bytes.
- **A gap, fixed in the release steps:** the plain `TellMac.dmg` was uploaded after the release was published, so for about 10 minutes the website's Download button gave a 404. From now on both files go in the one `gh release create`, which keeps the release a draft until every file is up.

**v0.1.2, the fixes from the demo rehearsal (D-028), 19 Dec 2026:**
- **Published:** the tag `v0.1.2` on the version commit, build 110, with `TellMac-0.1.2.dmg` and plain `TellMac.dmg` uploaded in one `gh release create`, as the release steps now say. The release stayed a draft until both were up, so the Download link went from 0.1.1 straight to 0.1.2.
- **Before:** 85 unit tests pass, `tellmac check` is clean, and the app's self-test passes. **Not tried on screen before the release** (the user: "go ahead", skipping the on-screen try to post on Show HN): T-046's wordings live, the new confirm text on the pill (T-047), side by side with Notes closed (T-048), and the search bar on YouTube (T-049).
- **Signed** with the same certificate root (`994502fa…`) as before.
- **Checked:** published, not a draft or a pre-release, and `releases/latest` is v0.1.2. Both files are 287,293,904 bytes with SHA-256 `55db22e3…b78a81c61`, the same as the local file. `releases/latest/download/TellMac.dmg` serves all 287,293,904 bytes.

## T-044 · The website, live (18 Dec 2026)
- **Before it went live,** in headless Chrome (pictures only, nothing kept):
  - dark and light at 1440 px wide, and true phone width: the page inside a 390 px `<iframe>`, because Chrome won't make a window narrower than about 500 px;
  - each scene held with `?frame=`.
  - Fixed along the way:
    - the light-mode headline orange, made brighter;
    - the Safety picture's pill, which touched the card's edges;
    - the Privacy band, which merged with Safety in dark mode;
    - on a phone, the pill's words were unreadable, so the screen now zooms into the pill there.
- **On https://tellmac.vercel.app:**
  - `/`, `style.css`, `main.js` and the three icons all answer 200, byte for byte the same as `site/` (SHA-256);
  - no cookies are set;
  - the page's code loads nothing from other sites. Its only outside links are to GitHub and the Gemma terms;
  - a render of the live page shows the animation running (the "Side by side" scene).
- **The Download button:** `releases/latest/download/TellMac.dmg` leads to v0.1.0's `TellMac.dmg` and serves the file. That asset is identical to `TellMac-0.1.0.dmg`: the same 288,185,127 bytes and SHA-256.
- **The link-preview picture** (`site/assets/og.png`, added the same day): 1200 × 630, checked by `make-social-card.sh`. Scaled to 500 px wide, the size many apps show it at, the pill's words are still readable. The tags: `og:image` (with its size and alt text), `og:url`, `twitter:card` = `summary_large_image`.
- **Not yet checked:** Safari and Firefox (only Chrome so far), a real phone, and how each app (Messages, Slack, X) shows the preview.

## T-045 · Changing the talk key (D-027) (18 Dec 2026)
- **Unit tests** (`tests/TellMacCoreTests/TalkKeyTests.swift`), 13 new, 80 in all, all passing:
  - ⌥Space is the default, written "⌥Space", with conversation mode "⌥⇧Space";
  - allowed: ⌃⌥T, ⌥⌘K, ⌃Space (by the fixed rules), ⌥F5, ⌃T, ⌃⌥Return;
  - refused, each for the right reason: ⌥⇧Space, T alone, ⌘Space, ⌥Return, ⌥Esc, ⌥A, ⌥2, ⌥←, ⌥Delete, a modifier on its own;
  - text: "ctrl + opt + T", "cmd+alt+k", "opt+f5", "ctrl+opt+slash" read right; "opt", "opt+banana" and two keys are rejected;
  - settings: no saved key means ⌥Space; a saved key comes back; a saved ⌥⇧Space falls back to ⌥Space; `set("talk-key", …)` takes a good key and refuses a bad one without changing the saved key;
  - the menu's Conversation Mode key for Space, F5 and T; ⌃⌘Space is refused as macOS's Emoji & Symbols.
- **From the terminal** (only refused values, so the real settings file wasn't changed):
  - `tellmac settings` lists `talk-key = ⌥Space`;
  - `tellmac settings talk-key opt+a` → "⌥ with A types a character (like é or ß). Add ⌃ or ⌘, or use Space.", exit 1;
  - `tellmac settings talk-key ctrl+cmd+space` → "macOS uses ⌃⌘Space for Emoji & Symbols. Pick another.", exit 1.
- **Pictures** (`tellmac setup-preview`): the shortcut step in dark and light, and the recorder (`5-shortcut-change`, with ⌃⌥ held after ⌥A was refused). Fixed along the way: the dashed key sat 2 points above the held keys, which show pressed.
- **`make-app.sh`:** builds, signs and passes its self-test (build 105).
- **The user's try on screen** (build 105, 18 Dec 2026): "opened it, tested and it works". What was asked:
  1. Change… in the setup's shortcut step; a refused key shows its reason; Esc and Cancel leave the key as it was;
  2. a new key works, and so does the new key plus ⇧ for conversation mode;
  3. the pill and the menu name the new key, and it's kept after quitting and opening TellMac again;
  4. Change Talk Key… in the menu;
  5. a key another app has (⌥Space with Raycast, if installed).

## T-046 · Everyday wordings the model turned down, now in the fast matcher (D-028, F-038) (19 Dec 2026)
- **Why:** the marketing session found the README's example "I want to see my downloads" turned down by the model (F-038).
- **New test set:** `tests/planner/everyday.tsv`, 26 everyday wordings for sound, brightness, battery, the desktop, Downloads, dark mode, locking, muting, screenshots and opening apps. Written on 19 Dec 2026, before the change.
- **Results, TellMac's model (balanced3)** (wrong plans sure enough to run without asking in brackets):

  | Set | Before | After |
  |---|---|---|
  | everyday (26, new) | 12 | **21** (0) |
  | held-out (32) | 28 | **29** (0) |
  | cases (29) | 22 | **23** (1) |
  | fresh (58) | 57 | 57 |
  | public (182) | 167 | 167 |
  | compound (51) | 51 | 51 |
  | compound2 (42) | 40 | 40 |
  | our six sets (394) | 365 | **367** |
  | nearmiss (53) | 50 | 50 |
  | MASSIVE test (2,655) | 2,621 (3) | 2,621 (3) |
  | OVOS test (1,385) | 1,245 (5) | 1,245 (5) |

  "Before": everyday was scored on 19 Dec with the build before the change; the other sets are T-036's scores (17 Dec), the last with this model, and nothing in the matcher changed between.
- **The fast matcher alone** (`tellmac match`): all of the reported sentences match. These still match nothing, as they should: "I want to know the weather", "let me think", "I need to go", "can I ask you something". "open my desktop" still opens the Desktop folder, and "go to the main desktop" still goes to Desktop 1.
- **Unit tests:** 82 pass, with 20 new wordings, 6 new sentences that must match nothing, and a new test that reads every example sentence on the README (41) and the website and fails if one has no plan. Checked that it fails: with one website example changed to "how much juicy charge remains overall", it reports that example.
- **All 41 examples** on the README and the website were also planned through the full path (`tellmac model-test`): all right, all from the fast path. Not checked here: what each one does on screen. "type lofi beats in the search bar" in a browser types into the address bar (BACKLOG).
- **`tellmac model`:** a sentence with no plan now prints "confidence 0.98 that nothing fits" instead of "(would run)".

## T-047 · The confirm question in plain words (D-028) (19 Dec 2026)
- **Why:** in the demo rehearsal the "Empty the Bin?" pill said "It will press the menu item Finder > Empty Bin|Empty Trash in com.apple.finder". Five of the eight confirm-level commands showed TellMac's internals: Empty the Bin, Restart, Shut Down, Log Out (`_restartNowRequested:` and so on), and Move to the Bin ("bring com.apple.finder to the front, then press ⌘⌫").
- **Change:** a command may have a `confirm` line, shown after "It will …" in the question on the pill and in the terminal, in place of the description dry runs show. The five lines:
  - Empty the Bin: "delete everything in the Bin for good";
  - Restart, Shut Down, Log Out: "restart your Mac" (and so on). "Open apps ask about unsaved work first.";
  - Move to the Bin: "move the files selected in Finder to the Bin".
  - Force Quit and the two Quit All commands are built in and already describe themselves plainly ("quit 3 apps: …").
- **A rule in `tellmac check`:** a confirm-level command that isn't built in must have a `confirm` line. It finds no problems.
- **Checked:** `tellmac show empty-trash` prints "asks: Empty the Bin? It will delete everything in the Bin for good". Not yet seen on the pill (needs TellMac.app rebuilt; nothing was emptied).

## T-048 · Side by side with an app that's closed or has no window (D-028) (19 Dec 2026)
- **Why:** in the demo rehearsal, "put Safari and Notes side by side" with Notes closed failed: "Notes has no window to move". TellMac opened Notes but moved its window before there was one.
- **Change** (`Apps.withWindow`): each app is opened if it isn't running and given up to 2.5 s for its window. An app that is running with no window, or still has none, is opened again, which asks it for a window as clicking its Dock icon does. Up to 5 s in all; otherwise "Notes didn't open a window to arrange".
- **Checked:** it builds. Not tried on screen: it opens apps and moves windows, so it waits for the user's test round (not run while the demo is being recorded).

## T-049 · "Type … in the search bar" in a browser uses the page's field (D-028) (19 Dec 2026)
- **Why:** in the demo rehearsal, in Safari on youtube.com, "type jazz piano in the search bar" typed into Safari's address bar, and the pill said "Typed it in the search bar". `Typing.field(named:)` takes the first field whose name has "search" in it, and the address bar ("Smart Search Field") comes first in the window. The README and the website show "type lofi beats in the search bar" as an example.
- **Change:** in a browser (Safari, Safari Technology Preview, Chrome, Firefox, Arc, Edge, Brave), a named field is looked for only on the web page, inside its web area. The address bar is used only when "address" or "URL" is said, by ⌘L as before. With no matching field on the page, TellMac says so instead of typing somewhere else. Other apps, including those built on Chrome's engine like VS Code, are unchanged.
- **Unit tests:** 85 pass, with 3 new ones on which fields are looked at: the page's in a browser, the address bar when named, every field in other apps.
- **Not yet tried on screen:** YouTube in Safari and in Chrome; "type … in the address bar"; a page with no search box.

## Not covered yet
- **Apps not tried:** apps that don't answer, apps with no menu bar, and apps in other languages.
- **Electron apps:** only VS Code so far.
- **Full menus:** menus that fill in only when opened. Notes had 3 empty when read.
