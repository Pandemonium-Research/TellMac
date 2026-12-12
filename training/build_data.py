#!/usr/bin/env python3
"""Builds FunctionGemma training data for TellMac's commands (DECISIONS.md D-012, FINDINGS.md F-014).

Published practice followed (ToolACE, arXiv 2409.00920; "Linguistic and Argument Diversity…", arXiv 2601.17829):
  - the command and its values first, then varied natural sentences for it (training/templates/*.tsv);
  - variety: polite words, speech filler, recognizer-style casing, number words, two-step requests;
  - explicit "no command" examples, from real people's requests (Amazon MASSIVE, CC BY 4.0) and
    Google's mobile-actions (CC BY 4.0), minus anything TellMac's own matcher recognises;
  - every example checked by TellMac's validator; near-copies of the test sentences removed.

Usage: python3 training/build_data.py   (needs `swift build` first; reads datasets from ~/Library/Caches/TellMac/datasets)
Writes train.jsonl / valid.jsonl to ~/Library/Caches/TellMac/training/data and prints statistics.
"""
import json, os, random, re, subprocess, sys, tempfile, collections

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.expanduser("~/Library/Caches/TellMac")
OUT = os.path.join(CACHE, "training", "data")
TELLMAC = os.path.join(ROOT, ".build", "debug", "tellmac")
SYSTEM = "You are a model that can do function calling with the following functions"
NO_COMMAND = "No TellMac command does that."
rng = random.Random(12122026)

# ---- values for slots (spoken forms; TellMac's validator decides which are accepted) ----
APPS = ["safari", "chrome", "google chrome", "vs code", "vscode", "the chrome window", "notes", "mail", "messages", "music", "spotify", "slack", "zoom", "terminal",
        "calendar", "photos", "preview", "textedit", "text edit", "visual studio code", "whatsapp", "discord", "app store",
        "maps", "reminders", "facetime", "keynote", "pages", "numbers", "word", "excel", "powerpoint", "figma", "notion",
        "obsidian", "firefox", "activity monitor", "calculator", "xcode", "telegram", "finder", "system settings", "podcasts"]
APP_NAMES = ["Safari", "Google Chrome", "Notes", "Mail", "Messages", "Music", "Spotify", "Slack", "zoom.us", "Terminal", "Calendar",
             "Photos", "Preview", "TextEdit", "Visual Studio Code", "WhatsApp", "Discord", "App Store", "Maps", "Reminders", "FaceTime",
             "Keynote", "Pages", "Numbers", "Microsoft Word", "Microsoft Excel", "Microsoft PowerPoint", "Figma", "Notion", "Obsidian",
             "Firefox", "Activity Monitor", "Calculator", "Xcode", "Telegram", "Finder", "System Settings", "Podcasts"]
SITES = ["google", "gmail", "youtube", "github", "wikipedia", "reddit", "linkedin", "stack overflow", "amazon", "netflix",
         "whatsapp", "icloud", "maps", "google drive", "google calendar", "google maps", "apple.com", "bbc.co.uk", "example.com"]
ENGINES = ["google", "duckduckgo", "youtube", "maps", "google maps", "wikipedia", "github", "reddit", "amazon"]
TEXTS = ["cheap flights to goa", "how to bake bread", "swift concurrency tutorial", "best noise cancelling headphones",
         "lofi hip hop", "taylor swift concerts", "python list comprehension", "weather in mumbai", "pasta recipes",
         "nearest coffee shop", "mac keyboard shortcuts", "world cup results", "black holes", "learn guitar chords",
         "budget travel tips", "electric cars 2026", "how to tie a tie", "machine learning basics", "jazz piano",
         "standup comedy", "home workout routine", "used bikes", "indian food near me", "photosynthesis",
         "rust ownership", "climate change news", "cat videos", "marathon training plan", "best sci fi books", "docker compose"]
DEVICES = ["airpods", "airpods pro", "my headphones", "macbook pro speakers", "the external speakers", "hdmi", "the tv", "studio display"]
VPNS = ["office", "work", "tailscale", "home vpn", "corporate"]
SHORTCUTS = ["morning routine", "start work", "night mode", "log water"]
FILES = ["project report", "tax return", "resume", "invoice", "meeting notes", "thesis draft", "budget", "vacation photos",
         "lecture slides", "contract", "cover letter", "bank statement", "presentation", "flight ticket", "lease agreement"]
FOLDERS = ["downloads", "documents", "desktop", "icloud drive"]
PANES = ["bluetooth", "wi-fi", "wifi", "battery", "displays", "sound", "keyboard", "trackpad", "notifications", "general",
         "appearance", "focus", "network", "accessibility", "wallpaper", "lock screen", "spotlight", "mouse", "screen time",
         "software update", "storage", "privacy & security", "desktop & dock"]
NUMBERS = {"go-to-desktop": range(1, 5), "go-to-tab": range(1, 9), "set-volume": [0, 10, 20, 25, 30, 40, 50, 60, 70, 75, 80, 90, 100],
           "keep-awake": [5, 10, 15, 20, 30, 45, 60, 90, 120]}
WORDS = {0: "zero", 1: "one", 2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 10: "ten",
         15: "fifteen", 20: "twenty", 25: "twenty five", 30: "thirty", 40: "forty", 45: "forty five", 50: "fifty",
         60: "sixty", 70: "seventy", 75: "seventy five", 80: "eighty", 90: "ninety", 100: "a hundred", 120: "a hundred and twenty"}

PREFIXES = [""] * 10 + ["please ", "can you ", "could you ", "hey ", "um ", "okay ", "tellmac ", "hey tellmac, ", "uh ", "quickly "]
SUFFIXES = [""] * 10 + [" please", " for me", " now", " thanks", " right now"]


def name(cid):
    return cid.replace("-", "_")


def load_templates():
    out = collections.defaultdict(list)
    folder = os.path.join(ROOT, "training", "templates")
    for f in sorted(os.listdir(folder)):
        for line in open(os.path.join(folder, f), encoding="utf-8"):
            if line.startswith("#") or not line.strip():
                continue
            cid, text = line.rstrip("\n").split("\t")
            out[cid].append(text)
    return out


def fill(cid, template):
    """Fills a pattern's slots; returns (sentence, slots as the model should output them)."""
    slots = {}
    text = template
    for slot in re.findall(r"\{(\w+)\}", template):
        if slot in ("app", "app1", "app2"):
            value = rng.choice(APPS)
            if slot == "app2":
                while value == slots.get("app1"):
                    value = rng.choice(APPS)
            spoken, target = value, value
        elif slot == "n":
            n = rng.choice(list(NUMBERS[cid]))
            spoken = WORDS[n] if (n in WORDS and rng.random() < 0.35) else str(n)
            target = str(n)
        else:
            pool = {"site": SITES, "engine": ENGINES, "text": TEXTS, "device": DEVICES, "name": VPNS,
                    "shortcut": SHORTCUTS, "file": FILES, "folder": FOLDERS, "pane": PANES}[slot]
            spoken = target = rng.choice(pool)
        slots[slot] = target
        text = text.replace("{" + slot + "}", spoken, 1)
    return text, slots


def speechify(text):
    """Variety like real speech and the recognizer's output."""
    text = rng.choice(PREFIXES) + text + rng.choice(SUFFIXES)
    r = rng.random()
    if r < 0.35:  # recognizer style: capitalised with a full stop
        text = text[:1].upper() + text[1:] + ("?" if text.split()[0] in ("can", "could", "what", "where", "how", "is", "am") else ".")
    return text


def norm(text):
    return " ".join(re.sub(r"[^a-z0-9' ]", " ", text.lower()).split())


def run_tellmac(args, lines):
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write("\n".join(lines) + "\n")
        path = f.name
    try:
        out = subprocess.run([TELLMAC] + args[:1] + [path] + args[1:], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(path)
    return [json.loads(l) for l in out.splitlines() if l.strip()]


def main():
    templates = load_templates()
    functions = json.load(open(sys.argv[1])) if len(sys.argv) > 1 else json.loads(subprocess.run([TELLMAC, "functions"], capture_output=True, text=True).stdout)
    usable = {f["id"] for f in functions}
    missing = sorted(usable - set(templates))
    if missing:
        print("commands without patterns:", missing)

    # Test sentences, to keep out of training.
    tests = []
    for f in ("heldout.tsv", "cases.tsv", "public.tsv"):
        for line in open(os.path.join(ROOT, "tests", "planner", f), encoding="utf-8"):
            if not line.startswith("#") and line.strip():
                tests.append(set(norm(line.split("\t")[0]).split()))

    def too_close(sentence):
        words = set(norm(sentence).split())
        return any(len(words & t) / max(1, len(words | t)) >= 0.75 for t in tests)

    examples = []  # (sentence, [(command, slots)] or None, source)
    # 0. Sentences TellMac has no command for, written by category (templates/5-nothing-fits.tsv, D-015).
    for text in templates.get("none", []):
        for _ in range(3):
            examples.append((speechify(text), None, "no-command-written"))
    # 1. TellMac sentences, command first.
    for cid, pats in templates.items():
        if cid not in usable:
            continue
        has_slots = any("{" in p for p in pats)
        for _ in range(45 if has_slots else 28):
            sentence, slots = fill(cid, rng.choice(pats))
            examples.append((speechify(sentence), [(cid, slots)], "tellmac"))
    # 2. Two-step requests from two different commands.
    joins = [" and ", " and then ", ", then ", " then ", " and also "]
    single = [(c, p) for c, ps in templates.items() if c in usable for p in ps]
    for _ in range(900):
        (c1, p1), (c2, p2) = rng.sample(single, 2)
        if c1 == c2:
            continue
        s1, v1 = fill(c1, p1)
        s2, v2 = fill(c2, p2)
        examples.append((speechify(s1 + rng.choice(joins) + s2), [(c1, v1), (c2, v2)], "two-step"))

    # 3. MASSIVE (real people's requests).
    # The test part of MASSIVE stays out of training: it is the fresh "nothing fits" test (D-015).
    massive = [d for d in (json.loads(l) for l in open(os.path.join(CACHE, "datasets", "1.1", "data", "en-US.jsonl"), encoding="utf-8"))
               if d["partition"] != "test"]
    def clean(u):
        return re.sub(r"^(olly|alexa|siri|google)\s*,?\s*", "", u.strip())
    no_equivalent = re.compile(r"^(alarm|calendar|cooking|datetime|email|general|iot|lists|news|qa|recommendation|takeaway|transport|weather)_"
                               r"|^(music_dislikeness|music_likeness|music_query|play_audiobook|play_game|play_podcasts|play_radio|social_query)$")
    negatives = [clean(d["utt"]) for d in massive if no_equivalent.search(d["intent"])]
    rng.shuffle(negatives)
    negatives = negatives[:3000]
    positives = {"audio_volume_up": "volume-up", "audio_volume_down": "volume-down", "audio_volume_mute": "mute"}
    for d in massive:
        cid = positives.get(d["intent"])
        if cid and not re.search(r"\d|percent|to (low|high|max)", d["utt"]):
            examples.append((clean(d["utt"]), [(cid, {})], "massive-positive"))
    # 4. mobile-actions requests (phone actions TellMac doesn't have).
    for line in open(os.path.join(CACHE, "datasets", "mobile-actions.jsonl"), encoding="utf-8"):
        d = json.loads(line)
        user = next((m["content"] for m in d["messages"] if m["role"] == "user"), "")
        if user and not re.search(r"wi-?fi|flashlight", user, re.I) and len(user) < 160:
            negatives.append(user)
    negatives = list(dict.fromkeys(negatives))[:3600]
    # Drop "no command" sentences TellMac's own matcher recognises ("go back", "pause"…).
    matched = run_tellmac(["match-file"], negatives)
    kept = [m["sentence"] for m in matched if m["command"] is None]
    print(f"no-command candidates: {len(negatives)}, matched a TellMac command (dropped): {len(negatives) - len(kept)}")
    for s in kept:
        examples.append((s, None, "no-command"))

    # Remove near-copies of the test sentences, duplicates, and anything TellMac's validator refuses.
    before = len(examples)
    examples = [e for e in examples if not too_close(e[0])]
    print(f"removed as too close to a test sentence: {before - len(examples)}")
    seen = set()
    examples = [e for e in examples if not (norm(e[0]) in seen or seen.add(norm(e[0])))]
    calls = [(i, c, s) for i, e in enumerate(examples) if e[1] for (c, s) in e[1] if c != "run-shortcut"]
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as apps_file:
        apps_file.write("\n".join(APP_NAMES) + "\n")
    verdicts = run_tellmac(["validate", apps_file.name], [json.dumps({"command": c, "slots": s}) for (_, c, s) in calls])
    os.unlink(apps_file.name)
    refused = {calls[k][0] for k, v in enumerate(verdicts) if not v["ok"]}
    reasons = collections.Counter(v.get("error", "")[:60] for v in verdicts if not v["ok"])
    examples = [e for i, e in enumerate(examples) if i not in refused]
    print(f"refused by TellMac's validator: {len(refused)} ({reasons.most_common(4)})")

    # Write FunctionGemma chat format (no declarations; the model learns the commands themselves).
    rng.shuffle(examples)
    def record(e):
        sentence, calls, _ = e
        if calls is None:
            assistant = {"role": "assistant", "content": NO_COMMAND}
        else:
            assistant = {"role": "assistant", "tool_calls": [{"type": "function", "function": {"name": name(c), "arguments": s}} for c, s in calls]}
        return {"messages": [{"role": "developer", "content": SYSTEM}, {"role": "user", "content": sentence}, assistant]}
    os.makedirs(OUT, exist_ok=True)
    cut = int(len(examples) * 0.9)
    for fname, part in (("train.jsonl", examples[:cut]), ("valid.jsonl", examples[cut:])):
        with open(os.path.join(OUT, fname), "w", encoding="utf-8") as f:
            for e in part:
                f.write(json.dumps(record(e), ensure_ascii=False) + "\n")
    counts = collections.Counter(e[2] for e in examples)
    per_command = collections.Counter(c for e in examples if e[1] for c, _ in e[1])
    print(f"examples: {len(examples)} (train {cut}, valid {len(examples) - cut}); by source: {dict(counts)}")
    print(f"commands covered: {len(per_command)} of {len(usable)}; fewest examples: {per_command.most_common()[-3:]}")
    print("written to", OUT)


if __name__ == "__main__":
    main()
