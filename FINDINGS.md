# Findings

Facts gathered while building TellMac, each with its date, its source and how far to trust it:
- **Measured:** we ran it ourselves; the files to repeat it are linked.
- **Published:** someone else's numbers or statements, not checked by us.
- **Unverified:** a single or interested source.

The survey from before the project started is in [docs/research.md](docs/research.md).

## F-001 · Start-up time and memory by language (measured, 12 Dec 2026)
The same program in each language loads the Accessibility library and makes one call. 20 runs each, median, on an Apple M3 with 8 GB running macOS 27.2.1. Full data: [tests/language-benchmark/results/2026-12-12.txt](tests/language-benchmark/results/2026-12-12.txt).

| | Start-up, 3 runs (ms) | Peak memory (MB) |
|---|---|---|
| C | 24.2 / 26.6 / 27.3 | 7.0–7.1 |
| Rust | 24.2 / 34.1 / 25.7 | 7.1–7.2 |
| Go | 26.2 / 44.1 / 29.7 | 9.3–9.4 |
| Swift | 27.5 / 30.7 / 33.4 | 7.0–7.2 |
| Python (ctypes) | 38.8 / 43.4 / 44.1 | 14.6–14.7 |
| Node, doing nothing | 32.0 / 34.4 / 36.1 | 36.1 |
| Objective-C + AppKit | 77.7 / 81.2 / 84.6 | 28.2–28.4 |
| Swift + AppKit | 76.3 / 128.9 / 103.4 | 28.4–28.5 |
| Python + AppKit | 177.1 / 191.9 / 230.1 | 48.7–49.0 |

- C, Rust and Swift differ by less than the noise between runs. Memory repeats within 0.3 MB.
- AppKit, which any menu-bar app loads, costs about 50 ms and 21 MB in every language.
- **Not resolved:** Swift + AppKit started 20–45 ms slower than Objective-C + AppKit in runs 2 and 3, but not in run 1. The machine was busy (load average about 6), so this is unresolved. It happens once per launch, so it doesn't affect a resident app.

## F-002 · What similar tools are built with (published, 12 Dec 2026)
- **Raycast 1:** native Swift and AppKit. Extensions are React and TypeScript running in Node.
- **Raycast 2.0** (public beta 14 May 2026; out of beta by Aug 2026):
  - a Swift/AppKit shell on Mac and a C#/WPF shell on Windows;
  - a React interface in the system web view and a Node backend;
  - Rust "where performance or portability matter more than convenience": the file indexer, a data layer shared with iOS, and sync.
  - **Main reason for the change:** Windows support.
  - **Memory:** about 200–300 MB before, about 350–450 MB after; the Swift shell itself is about 40 MB.
  - Source: [Raycast technical deep dive](https://www.raycast.com/blog/a-technical-deep-dive-into-the-new-raycast).
- **Atticus:** GitHub counts about 2.4 MB of Python source and 0.86 MB of Swift (GitHub languages API, `repos/SaarthurR/atticus-mac/languages`).
- **Talon:** scripted in an embedded Python 3. Talon's own pages don't state the core's language; a third-party site says Rust (unverified).

## F-003 · The development Mac (measured, 12 Dec 2026)
- **Toolchains:**
  - Swift 6.4.2 through the Command Line Tools; full Xcode is not installed.
  - Rust 1.87.0, Go 1.23.4, Node 26.8.2.
  - Python 3.12.5 with PyObjC 10.3.2: Cocoa only, without `pyobjc-framework-ApplicationServices`.
- **Hardware and OS:** Mac15,3, Apple M3, 8 GB, macOS 27.2.1.
- **The app that needs permission:** Claude Code runs in VS Code's built-in terminal, so VS Code is the app that needs the Accessibility permission. `AXIsProcessTrusted()` returned `false` on 12 Dec.

## F-005 · Size of the menu catalog (pending)
To be filled in by the D-004 check.
