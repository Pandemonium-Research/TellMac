# Language startup benchmark

Kept so the language decision (see [DECISIONS.md](../../DECISIONS.md), D-003) can be traced and repeated.

## What it measures

The same tiny program in each language: load the macOS Accessibility library and ask one question, `AXIsProcessTrusted()`. For each, `bench.py` records the time from process start to exit and the peak memory. The "+ AppKit" versions also load AppKit, the library every Mac menu-bar app needs.

It measures start-up and baseline memory only. It does **not** measure the parts of TellMac that take the time: speech recognition, intent matching, and waiting for other apps to answer Accessibility or AppleScript requests.

## How to run

```sh
tests/language-benchmark/build.sh            # compiles into build/ (ignored by git)
python3 tests/language-benchmark/bench.py 20 # 20 runs per case
```

A missing compiler skips that language. The Python cases use whichever `python3` runs `bench.py`.

## Files

| File | What it is |
|---|---|
| `src/ax.c` | C |
| `src/ax.rs` | Rust (links the framework directly, no crates) |
| `src/go/` | Go, through cgo |
| `src/ax_plain.swift` | Swift |
| `src/ax_plain.py` | Python; calls the library through `ctypes` |
| `src/ax_objc.m` | Objective-C + AppKit |
| `src/ax_appkit.swift` | Swift + AppKit |
| `src/ax_appkit.py` | Python + AppKit through PyObjC |
| `src/first-run/` | The first rough versions, timed with `/usr/bin/time`; superseded |
| `build.sh` | Compiles everything into `build/` and records tool versions |
| `bench.py` | Runs each case and prints median time and peak memory |
| `results/2026-12-12.txt` | The runs reported on 12 December 2026 |

## Caveats

- Node is measured doing nothing (`node -e 0`). It has no built-in way to call the Accessibility library.
- Python makes the Accessibility call through `ctypes` because `pyobjc-framework-ApplicationServices` is not installed on the test Mac. The usual PyObjC route would load more code, so Python's real cost is, if anything, a little higher.
- The test Mac was busy (load average about 6 on 8 cores). Times vary by several ms between runs; memory repeats within 0.3 MB.
