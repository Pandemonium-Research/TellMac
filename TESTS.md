# Tests

Every check run on TellMac: what it checks, how to repeat it, when it last ran, and the result. Each new check gets an entry; each re-run updates its entry. The files needed to repeat a check live under [`tests/`](tests/), and what a check taught us goes in [FINDINGS.md](FINDINGS.md).

**Status key:** ✅ pass · ⚠️ partly checked · ❌ fail · ⏳ not run yet

| ID | What it checks | Kind | Last run | Result |
|---|---|---|---|---|
| T-001 | Start-up time and memory by language | Benchmark | 12 Dec 2026, 3 runs | ✅ Done; F-001 |
| T-002 | `tellmac-menus` arguments, errors and exit codes | Manual | 12 Dec 2026 | ⚠️ 9 of 10 cases checked |
| T-003 | Part 1 done-check: menus of Safari, Finder, Notes, VS Code | Scripted, manual set-up | 12 Dec 2026, 3 runs plus 1 before a fix | ✅ Pass; F-005 |
| T-004 | Probes of raw shortcut values and section headings | Exploration | 12 Dec 2026 | Found 3 decoding bugs, all fixed; F-006 |
| T-005 | Starter command list: run-level commands work on this Mac | Scripted, planned | — | ⏳ Waiting for the list to be approved (D-006) |

**Automated tests: none yet.** The Command Line Tools on the development Mac include Swift Testing (`Testing.framework`) but not XCTest. So `swift test` with Swift Testing should work without Xcode; that hasn't been tried yet. See BACKLOG.md.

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

## T-005 · Starter command list (planned)
- **Proposed:** every run-level command in the approved list is run on this Mac and its effect checked. Volume, appearance and similar settings are read back. Disruptive ones (sleep, lock, displays off) run only with the user's OK. Confirm-level commands are tested with `--dry-run`, plus one confirm-then-cancel test.
- **Status:** not agreed or run yet.

## Not covered yet
- **No automated tests** for shortcut decoding (`Shortcut.format`, the glyph and key-code tables).
- **Apps not tried:** apps that don't answer, apps with no menu bar, and apps in other languages.
- **Electron apps:** only VS Code so far.
- **Full menus:** menus that fill in only when opened. Notes had 3 empty when read.
