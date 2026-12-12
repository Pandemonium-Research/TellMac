# Tests

Every check run on TellMac: what it checks, how to repeat it, when it last ran, and the result. Each new check gets an entry; each re-run updates its entry. The files needed to repeat a check live under [`tests/`](tests/), and what a check taught us goes in [FINDINGS.md](FINDINGS.md).

**Status key:** ✅ pass · ⚠️ partly checked · ❌ fail · ⏳ not run yet

| ID | What it checks | Kind | Last run | Result |
|---|---|---|---|---|
| T-001 | Start-up time and memory by language | Benchmark | 12 Dec 2026, 3 runs | ✅ Done; F-001 |
| T-002 | `tellmac-menus` arguments, errors and exit codes | Manual | 12 Dec 2026 | ⚠️ 9 of 10 cases checked |
| T-003 | Part 1 done-check: menus of Safari, Finder, Notes, VS Code | Scripted, manual set-up | 12 Dec 2026, 3 runs plus 1 before a fix | ✅ Pass; F-005 |
| T-004 | Probes of raw shortcut values and section headings | Exploration | 12 Dec 2026 | Found 3 decoding bugs, all fixed; F-006 |
| T-005 | Starter commands work on this Mac (D-006 done-check) | Scripted + on-screen | 12 Dec 2026 | ⚠️ 108 of 157 verified. 8 failed at first and were fixed. 4 ran without a read-back. The disruptive ones wait for your OK |
| T-006 | Unit tests: phrases, safety rules, keys, shortcut decoding, window layouts, desktop choice, the command list | Automated (Swift Testing) | 12 Dec 2026 | ✅ 33 tests pass |
| T-007 | `tellmac` dry runs, error paths and exit codes | Scripted | 12 Dec 2026 | ✅ 157 of 157 dry runs; 9 of 9 error cases |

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
- **Result, 12 Dec 2026:** 108 of 157 commands verified.

| Status | Commands | Notes |
|---|---|---|
| verified | 108 | run through `tellmac` and read back, except bluetooth-on, checked only by the F-009 probe |
| of those, failed at first and fixed | 8 (included in the 108) | next/previous/go-to desktop, show-desktop, app-windows, force-quit-window, notification-center, side-by-side. Dark mode also failed when run twice in a row, until fixed (F-010) |
| unconfirmed | 4 | stage-manager-on/off (Apple's one-time introduction), hidden-files, reload |
| needs permission | 2 | menu-bar hiding (System Events) |
| later | 8 | not built yet |
| untested | 35 | listed below |

- **Untested, waiting for a separate OK:**
  - disruptive: sleep, lock, displays-off, screen-saver, Siri, wifi-off, bluetooth-on (as a `tellmac` run);
  - would replace the clipboard: copy, cut, paste, paste-plain, clear-clipboard, screenshot-clipboard, copy-last-screenshot;
  - would start music: play-pause, next/previous track;
  - turns on the microphone: dictation.
- **Untested, nothing to act on here:** open-last-download (would open a personal file), eject-all (no disks), vpn-connect and vpn-disconnect, run-shortcut (no Shortcuts), sound-output, wifi-on (already on), next-display (one display; its refusal works).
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
- **Result, 12 Dec 2026:** ✅ 33 tests, all pass. Since the first run, desktop choice (next, previous, desktop N skipping full-screen apps) and half-screen layouts were added.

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

## Not covered yet
- **Apps not tried:** apps that don't answer, apps with no menu bar, and apps in other languages.
- **Electron apps:** only VS Code so far.
- **Full menus:** menus that fill in only when opened. Notes had 3 empty when read.
