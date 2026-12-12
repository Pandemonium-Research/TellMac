#!/usr/bin/env python3
"""Startup time and peak memory of the same Accessibility check in several languages.

Run build.sh first. Usage:  python3 bench.py [runs]   (default 20 runs per case)

Each case is started as a new process; the time is wall-clock from start to exit,
measured here (so it includes the cost of starting a process from Python, which is
the same for every case). Peak memory is the child's maximum resident set size.
The Python cases use the interpreter that runs this script.
"""
import os
import shutil
import statistics
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.join(HERE, "build")
SRC = os.path.join(HERE, "src")
PY = sys.executable
N = int(sys.argv[1]) if len(sys.argv) > 1 else 20

CASES = [
    ("C",                    [os.path.join(BUILD, "c")]),
    ("Rust",                 [os.path.join(BUILD, "rust")]),
    ("Go",                   [os.path.join(BUILD, "go")]),
    ("Swift",                [os.path.join(BUILD, "swift")]),
    ("Python",               [PY, os.path.join(SRC, "ax_plain.py")]),
    ("Node (bare, no AX)",   ["node", "-e", "0"]),
    ("Objective-C + AppKit", [os.path.join(BUILD, "objc_appkit")]),
    ("Swift + AppKit",       [os.path.join(BUILD, "swift_appkit")]),
    ("Python + AppKit",      [PY, os.path.join(SRC, "ax_appkit.py")]),
]


def available(cmd):
    exe = cmd[0]
    return os.path.isfile(exe) if os.path.isabs(exe) else shutil.which(exe) is not None


versions = os.path.join(BUILD, "versions.txt")
if os.path.exists(versions):
    print(open(versions).read().rstrip())
print(f"python: {sys.version.split()[0]} ({PY})")
print(f"runs per case: {N}\n")

for name, cmd in CASES:
    if not available(cmd):
        print(f"{name:22s} skipped: {cmd[0]} not found (run build.sh?)")
        continue
    subprocess.run(cmd, stdout=subprocess.DEVNULL)  # warm-up, not counted
    times, rss = [], []
    for _ in range(N):
        t0 = time.perf_counter()
        p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL)
        _, _, usage = os.wait4(p.pid, 0)
        times.append((time.perf_counter() - t0) * 1000)
        rss.append(usage.ru_maxrss / 1048576)  # bytes on macOS
    print(f"{name:22s} median {statistics.median(times):6.1f} ms  "
          f"(min {min(times):5.1f}, max {max(times):5.1f})   "
          f"peak mem {statistics.median(rss):5.1f} MB")
