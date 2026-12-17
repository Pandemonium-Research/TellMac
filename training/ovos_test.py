#!/usr/bin/env python3
"""Writes a test set from OVOS's intents-for-eval test file (D-021 part C, T-033).

OVOS's test file (1,750 en-US requests to a voice assistant, Apache 2.0, OpenVoiceOS) is kept out of training
(build_data_v3.py); its other files were a training source. As for MASSIVE (massive_test.py), intents TellMac has no
command for become "none", and the rest become TellMac's commands:
- pausing or resuming playback: play-pause; skipping a track: next-track; muting: mute;
- setting the volume: set-volume at the level said;
- restarting and shutting down: restart-mac and shut-down (both ask first when run);
- screen brightness to a level: a step up or down, or nothing (TellMac can't set a level);
- changing the language: its Settings pane, or nothing.
Each sentence is kept once; a sentence OVOS files under two intents ("set the brightness to 50": the screen and the
lights) is left out, and so is a "none" sentence TellMac's fast matcher reads as a command, since its label is unclear.

Writes ~/Library/Caches/TellMac/datasets/ovos-test.tsv (not committed).
Usage: python3 training/ovos_test.py   (needs `swift build -c release` first)
"""
import json, os, subprocess, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.expanduser("~/Library/Caches/TellMac")
TELLMAC = os.path.join(ROOT, ".build", "release", "tellmac")
FIXED = {
    "media:pause_playback": "play-pause",
    "media:resume_playback": "play-pause",
    "media:skip_track": "next-track",
    "system_control:mute_system": "mute",
    "system_control:restart": "restart-mac",
    "system_control:shutdown": "shut-down",
    "system_control:set_brightness_screen": "brightness-up|brightness-down|none",
    "system_control:change_language": "open-settings-pane|none",
}


def expected(row):
    intent = row["expected_intent"]
    if intent in FIXED:
        return FIXED[intent]
    if intent == "media:set_volume":
        level = (row.get("expected_slots") or {}).get("level", "")
        return f"set-volume{{n={level}}}" if level.isdigit() else "volume-up|volume-down|set-volume"
    return "none"


def main():
    labels = {}
    for line in open(os.path.join(CACHE, "datasets", "ovos", "test.jsonl"), encoding="utf-8"):
        row = json.loads(line)
        labels.setdefault(row["utterance"].strip(), set()).add((expected(row), str(row["expected_intent"])))
    rows = [(u, *next(iter(l))) for u, l in labels.items() if len({e for e, _ in l}) == 1]
    two = len(labels) - len(rows)
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write("\n".join(r[0] for r in rows) + "\n")
    out = subprocess.run([TELLMAC, "match-file", f.name], capture_output=True, text=True, check=True).stdout
    os.unlink(f.name)
    matched = {json.loads(l)["sentence"]: json.loads(l)["command"] for l in out.splitlines() if l.strip()}
    kept = [r for r in rows if not (r[1] == "none" and matched.get(" ".join(r[0].split())))]
    path = os.path.join(CACHE, "datasets", "ovos-test.tsv")
    with open(path, "w", encoding="utf-8") as f:
        f.write("# OVOS intents-for-eval en-US test file (Apache 2.0, OpenVoiceOS), never used for training. "
                "sentence<TAB>expected<TAB>intent\n")
        for r in kept:
            f.write("\t".join(r) + "\n")
    none = sum(1 for r in kept if r[1] == "none")
    print(f"{len(kept)} requests ({none} nothing-fits, {len(kept) - none} commands); left out {two} filed under two "
          f"intents and {len(rows) - len(kept)} the fast matcher already reads -> {path}")


if __name__ == "__main__":
    main()
