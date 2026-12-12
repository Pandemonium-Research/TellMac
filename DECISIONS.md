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
- **Scope and done-check:** not agreed yet. The proposed starting point is the comparison in BACKLOG.md.

## Open, not decided
- **Speech-to-text engine.** Apple's built-in recognizers, Parakeet, Whisper, or something else. Published comparisons conflict and none tests short commands (F-004). Proposed: measure on our own command phrases first (BACKLOG).
- **Architecture.** [docs/research.md §3](docs/research.md#3-architecture-sketch-proposal-not-decided) is a proposal only.
- **Name of the menu-lister command.**
