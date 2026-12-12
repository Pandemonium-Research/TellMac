#!/usr/bin/env python3
"""Writes the fresh "nothing fits" test from MASSIVE's held-back test part (D-015, T-014).

MASSIVE's test part (2,974 en-US requests) was never used for training. The same intent groups as
training/build_data.py are used: intents TellMac has no command for become "none", and the volume
intents become TellMac's volume commands. Requests TellMac's fast matcher already matches are left out,
as in training, since their label would be unclear.

Writes ~/Library/Caches/TellMac/datasets/massive-test.tsv (CC BY 4.0, Amazon; not committed).
Usage: python3 training/massive_test.py   (needs `swift build` first)
"""
import json, os, re, subprocess, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.expanduser("~/Library/Caches/TellMac")
TELLMAC = os.path.join(ROOT, ".build", "debug", "tellmac")
NO_EQUIVALENT = re.compile(r"^(alarm|calendar|cooking|datetime|email|general|iot|lists|news|qa|recommendation|takeaway|transport|weather)_"
                           r"|^(music_dislikeness|music_likeness|music_query|play_audiobook|play_game|play_podcasts|play_radio|social_query)$")
VOLUME = {"audio_volume_up": "volume-up|set-volume", "audio_volume_down": "volume-down|set-volume", "audio_volume_mute": "mute"}


def clean(u):
    return re.sub(r"^(olly|alexa|siri|google)\s*,?\s*", "", u.strip())


def main():
    rows = []
    for line in open(os.path.join(CACHE, "datasets", "1.1", "data", "en-US.jsonl"), encoding="utf-8"):
        d = json.loads(line)
        if d["partition"] != "test":
            continue
        if d["intent"] in VOLUME and not re.search(r"\d|percent|to (low|high|max)", d["utt"]):
            rows.append((clean(d["utt"]), VOLUME[d["intent"]], d["intent"]))
        elif NO_EQUIVALENT.search(d["intent"]):
            rows.append((clean(d["utt"]), "none", d["intent"]))
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write("\n".join(r[0] for r in rows) + "\n")
    out = subprocess.run([TELLMAC, "match-file", f.name], capture_output=True, text=True, check=True).stdout
    os.unlink(f.name)
    matched = [json.loads(l)["command"] for l in out.splitlines() if l.strip()]
    kept = [r for r, m in zip(rows, matched) if not (r[1] == "none" and m)]
    path = os.path.join(CACHE, "datasets", "massive-test.tsv")
    with open(path, "w", encoding="utf-8") as f:
        f.write("# MASSIVE 1.1 en-US test part (CC BY 4.0, Amazon), never used for training. sentence<TAB>expected<TAB>intent\n")
        for r in kept:
            f.write("\t".join(r) + "\n")
    none = sum(1 for r in kept if r[1] == "none")
    print(f"{len(kept)} requests ({none} nothing-fits, {len(kept) - none} volume); left out {len(rows) - len(kept)} the fast matcher already matches -> {path}")


if __name__ == "__main__":
    main()
