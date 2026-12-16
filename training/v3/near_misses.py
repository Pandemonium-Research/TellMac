"""Model version 3, step 3b: "near misses", Mac-like requests TellMac has no command for, written by open models on
FreeInference (D-021 part C).

Why: the first balanced model (15 Dec 2026) was better than version 2 at real commands but worse at saying "nothing
fits" to requests that sound like Mac commands ("how much storage do I have" → battery, "close the garage" → quit
app). Version 2 repeated its 116 hand-written near misses (templates/5-nothing-fits.tsv) three times, about 7% of its
data; in the first version-3 sets they were about 0.3%, among "nothing fits" examples that were mostly weather and
alarms from MASSIVE, which are easy to tell apart. These are written by the same categories as that file, plus
actions inside apps and file searches. A third round added six sharper categories (F-033): room lights, opinions
about music, files by date or content, "is X on?" questions, news, and accessibility features.

Each request gives the model TellMac's full command list (what it CAN do) and one category, and asks for 20 short
spoken requests in that category that none of the commands does. Only TellMac's command list is sent. One request
at a time; the key goes to curl in a private file. build_data_v3.py drops any the matcher reads as a command and any
close to a test sentence.

Output: ~/Library/Caches/TellMac/training/v3/near-misses.jsonl, one {"category", "model", "text"} per line.
"""
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paraphrase import ROOT, TELLMAC, ask, header_file, key  # noqa: E402

OUT = os.path.expanduser("~/Library/Caches/TellMac/training/v3/near-misses.jsonl")
MODELS = ["deepseek-v4-flash", "deepseek-v4-flash", "qwen4-35b-a3b"]
CATEGORIES = {
    "mac-questions": "questions about the Mac itself: its hardware, storage, memory, battery health, versions, what's installed, whether something is on or connected, network details",
    "media": "playing particular songs, artists, albums, genres, playlists, radio, podcasts or audiobooks, liking or rating music, music in other rooms",
    "people": "calling, FaceTiming or messaging particular people, writing or reading emails and messages, reminders, timers, alarms, calendar events, contacts",
    "home": "smart home and the world outside the Mac: lights, thermostat and temperature, locks, garage, alarm system, vacuum, car, TV, deliveries",
    "in-app": "doing things inside apps: editing photos, adding to albums, formatting or rewriting text, renaming, sorting, filtering, exporting, changing one specific setting to a specific value",
    "files": "finding files by date, kind, size or content, recent files, file details, sharing or syncing files",
    "pointer": "pointer and gestures: dragging, dropping, double-clicking, right-clicking, moving the mouse, zooming, pinching, rotating, selecting a range of text",
    "knowledge": "general knowledge, maths, translations, definitions, facts, the date and time, opinions, without asking for a web search",
    "chatter": "things people say aloud while working that aren't requests: comments, reactions, thinking aloud, talking to someone else in the room",
    # Round 3 (16 Dec 2026), after the retrained balanced model (F-033) took these for commands: sharper versions of
    # the categories above.
    "room-lights": "the lights, lamps and light colours of rooms and the house, and how bright or dark a room is (never the Mac's screen)",
    "music-taste": "reactions to and opinions about the song, artist or show that is playing, asking what is playing or who sings it, wanting more or less of some kind of music, never playing something again",
    "files-when": "showing or finding particular photos, pictures, videos, documents, downloads or files by when they were made, what is in them, what kind they are or who sent them",
    "status": "asking whether a Mac setting or device is on, off, enabled, connected or set: Bluetooth, dark mode, Do Not Disturb, Night Shift, the microphone, the camera, AirPods, Focus, notifications (not Wi-Fi or the battery)",
    "news-info": "news, headlines, top stories, sports scores, stock prices, weather, traffic, and updates from particular apps, people or topics",
    "accessibility": "accessibility and system features: VoiceOver and the screen reader, Voice Control, zooming the screen, pointer size, captions, text size, keyboard and trackpad settings",
}
PER_CATEGORY = 12  # requests of 20 each: about 2,000 sentences


def main():
    headers = header_file(key())
    try:
        generate(headers)
    finally:
        if os.path.exists(headers):
            os.unlink(headers)  # the key file goes even if something fails


def generate(headers):
    functions = json.loads(subprocess.run([TELLMAC, "functions"], capture_output=True, text=True, check=True).stdout)
    can = "; ".join(sorted({f["description"].split(" (e.g.")[0] for f in functions}))
    done = {}
    if os.path.exists(OUT):
        for line in open(OUT, encoding="utf-8"):
            d = json.loads(line)
            done[d["category"]] = done.get(d["category"], 0) + 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    n = 0
    with open(OUT, "a", encoding="utf-8") as out:
        for cat, what in CATEGORIES.items():
            for round_ in range(max(0, PER_CATEGORY - int(done.get(cat, 0) / 13.5 + 0.5))):  # about 13.5 kept a round
                prompt = (f"A Mac voice assistant can do only these things: {can}.\n\n"
                          f"Write 20 different short things a Mac user might say out loud to it about {what}, which NONE of"
                          f" those things does. Make them sound like real speech: casual, varied wording, 2 to 12 words, some"
                          f" questions, some requests. Don't ask to open an app or to search the web. Variation {round_ + 1}:"
                          f" use different wording from the obvious. One per line. No numbering, no quotes, no explanations.")
                model = MODELS[n % len(MODELS)]
                n += 1
                reply = ask(headers, model, prompt)
                if reply is None:
                    print(f"{cat}: no answer, stopping (rerun to continue)", flush=True)
                    return
                kept = 0
                for line in reply.splitlines():
                    t = re.sub(r"^\s*([-*•]|\d+[.)])\s*", "", line).strip().strip('"“”').strip()
                    if t and 2 <= len(t.split()) <= 14 and "{" not in t:
                        out.write(json.dumps({"category": cat, "model": model, "text": t}, ensure_ascii=False) + "\n")
                        kept += 1
                out.flush()
                print(f"{cat} {round_ + 1}/{PER_CATEGORY}: {kept} kept ({model})", flush=True)


if __name__ == "__main__":
    main()
