"""Model version 3, step 4: the training sets (D-021 part C, F-031).

From one pool:
- single-step examples per command: real labelled sentences (label_sources.py) first, then paraphrases
  (paraphrase.py), then patterns from the catalog and training/templates; capped per command;
- multi-step requests: 2–4 commands joined by "and", "then", commas, "after that"; "it" sentences; "Y after doing X";
- spoken rewrites on about a third: fillers, wake words, restarts ("open Notes, no wait, open Safari"), mishearings;
- "nothing fits" (a quarter, or 40% in balanced3 and balanced4): near misses first (near_misses.py and
  templates/5-nothing-fits.tsv, without any that are commands after all), then MASSIVE and mobile-actions requests
  TellMac can't do, and chatter; none that are plain screen-brightness or sound commands on a Mac.
Then: anything close to a test sentence is removed; TellMac's validator checks every call and writes its values the
way TellMac stores them; duplicates go. Sets are written in FunctionGemma's chat format, as for version 2 (SETS):
  balanced:  about 150 single-step examples per command, 4,000 multi-step, a quarter "nothing fits";
  large:     about 500 per command, 10,000 multi-step, a quarter "nothing fits";
  balanced3: as balanced, with 40% "nothing fits" (F-033);
  balanced4: as balanced3, built after the screen-brightness and sound filter (F-034). Built again now, the older
             sets would get that filter too.

Usage: python3 training/v3/build_data_v3.py [set ...]   (default: balanced and large; after label_sources.py,
paraphrase.py and near_misses.py; needs .build/release/tellmac)
"""
import collections
import json
import os
import random
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = os.path.expanduser("~/Library/Caches/TellMac")
V3 = os.path.join(CACHE, "training", "v3")
TELLMAC = os.path.join(ROOT, ".build", "release", "tellmac")
APPS_FILE = os.path.join(ROOT, "training", "apps.txt")
SYSTEM = "You are a model that can do function calling with the following functions"
NO_COMMAND = "No TellMac command does that."
rng = random.Random(30)

# ---- values for slots, spoken as people say them (the validator turns them into TellMac's own values) ----
APPS = ["safari", "chrome", "google chrome", "firefox", "notes", "mail", "messages", "music", "spotify", "slack", "zoom",
        "terminal", "calendar", "finder", "preview", "photos", "maps", "whatsapp", "discord", "vs code", "visual studio code",
        "xcode", "notion", "obsidian", "word", "excel", "powerpoint", "teams", "outlook", "textedit", "calculator", "reminders",
        "system settings", "app store", "activity monitor", "keynote", "pages", "numbers", "facetime", "podcasts", "books",
        "telegram", "figma", "chatgpt", "claude", "arc", "iterm", "warp", "vlc", "the app store", "quicktime player"]
SITES = ["google", "gmail", "youtube", "github", "wikipedia", "reddit", "linkedin", "amazon", "netflix", "github.com",
         "youtube.com", "wikipedia.org", "news.ycombinator.com", "apple.com", "bbc.co.uk", "stackoverflow.com", "figma.com"]
ENGINES = ["google", "duckduckgo", "youtube", "maps", "google maps", "wikipedia", "github", "reddit", "amazon"]
TEXTS = ["cheap flights to lisbon", "how to bake bread", "swift concurrency tutorial", "best noise cancelling headphones",
         "lofi beats", "weather this weekend", "python list comprehension", "cat videos", "pasta recipes", "train times to the airport",
         "how tall is everest", "the latest space news", "a good sci fi book", "used bikes", "jazz for studying", "hello world",
         "meeting notes for tuesday", "thanks, see you tomorrow", "running shoes", "how to tie a tie"]
DEVICES = ["airpods", "airpods pro", "my headphones", "macbook pro speakers", "the external speakers", "hdmi", "the tv", "studio display"]
VPNS = ["office vpn", "corp vpn", "acme vpn", "wireguard", "nordvpn"]  # not everyday words: "work" taught "save my work" → VPN
SHORTCUTS = ["morning routine", "start work", "night mode", "log water"]
FILES = ["project report", "tax return", "resume", "invoice", "meeting notes", "thesis draft", "budget", "vacation photos"]
FOLDERS = ["downloads", "documents", "desktop", "icloud drive"]
PANES = ["bluetooth", "wi-fi", "wifi", "battery", "displays", "sound", "keyboard", "trackpad", "notifications", "general",
         "privacy and security", "network", "appearance", "wallpaper"]
LABELS = ["done", "save", "cancel", "next", "search", "settings", "share", "sign in", "subscribe", "back", "continue",
          "add to cart", "reply", "submit", "ok", "menu", "new folder", "edit", "download", "play", "accept", "log in", "more"]
FIELDS = ["search bar", "address bar", "search box", "prompt box", "message box", "text box", "subject field", "name field",
          "comment box", "search field", "url bar"]
ASSISTANTS = ["chatgpt", "chat gpt", "claude", "gemini"]
KEYS = ["escape", "tab", "space", "up arrow", "down arrow", "left arrow", "right arrow", "page down", "page up", "home", "end"]
ORDINALS = ["first", "second", "third", "fourth", "last", "top"]
THINGS = ["note", "email", "result", "video", "message", "file", "chat", "item", "song", "link", "one"]
AREAS = ["left", "right", "sidebar"]
INDEXES = ["one", "two", "three", "four", "1", "2", "3", "5"]
NUMBERS = {"go-to-desktop": range(1, 6), "go-to-tab": range(1, 9), "set-volume": [0, 10, 20, 25, 30, 40, 50, 60, 70, 75, 80, 90, 100],
           "click-number": range(1, 60)}
WORDS = {0: "zero", 1: "one", 2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 10: "ten",
         20: "twenty", 25: "twenty five", 30: "thirty", 40: "forty", 50: "fifty", 60: "sixty", 70: "seventy", 75: "seventy five",
         80: "eighty", 90: "ninety", 100: "a hundred"}
POOLS = {"app": APPS, "app1": APPS, "app2": APPS, "site": SITES, "engine": ENGINES, "text": TEXTS, "device": DEVICES,
         "name": VPNS, "shortcut": SHORTCUTS, "file": FILES, "folder": FOLDERS, "pane": PANES, "label": LABELS, "field": FIELDS,
         "assistant": ASSISTANTS, "key": KEYS, "ordinal": ORDINALS, "thing": THINGS, "area": AREAS, "index": INDEXES}

# Everyday chatter, written fresh for "nothing fits" (conversation mode hears it).
CHATTER = ["it's a bit slow today", "hold on a second", "what was I doing", "that's interesting", "let me think about it",
           "I'll do that later", "can you hear me", "this is taking forever", "okay that worked", "nice", "hmm not sure",
           "where was I", "yeah that makes sense", "wait what", "no I meant the other one", "that's not what I wanted",
           "my laptop is running hot", "it lags a little", "that's the issue", "I don't know", "just a moment",
           "sorry I was talking to someone", "anyway", "let's see", "what time is the meeting again", "I need coffee",
           "that looks better", "hmm", "okay cool", "never mind that", "it's fine", "who sent that", "this song is good",
           "I forgot what I was saying", "that's weird", "why is it doing that", "good morning", "thanks for that",
           "is it working", "I think so", "maybe later", "how was your day", "this is a test", "testing one two three",
           "can I ask you something", "you know what I mean", "that took a while", "not bad", "I'll be right back"]

LISTEN_ONLY = {"keep-listening", "end-conversation", "start-listening", "stop-listening", "start-typing", "stop-typing", "cancel"}
REPEATABLE = {"next-desktop", "previous-desktop", "next-tab", "previous-tab", "volume-up", "volume-down", "brightness-up",
              "brightness-down", "scroll-down", "scroll-up", "undo", "redo", "press-key", "escape", "close-tab", "press-enter"}
GERUNDS = {"turn": "turning", "open": "opening", "close": "closing", "mute": "muting", "take": "taking", "switch": "switching",
           "lock": "locking", "quit": "quitting", "hide": "hiding", "go": "going", "play": "playing", "pause": "pausing",
           "start": "starting", "stop": "stopping", "make": "making", "move": "moving", "save": "saving", "put": "putting"}
CONFUSIONS = [("claude", "cloud"), ("textedit", "texted it"), ("text edit", "texted it"), ("mission control", "machine control"),
              ("wifi", "wi-fi"), ("two", "to"), ("four", "for"), ("safari", "safari"), ("finder", "find her")]
PREFIXES = [""] * 12 + ["uh ", "um ", "so ", "okay ", "okay so ", "hey mac ", "hey mac, ", "tellmac, ", "can you ", "could you ",
                        "please ", "wait, ", "alright, ", "yeah ", "hey ", "uh, "]
SUFFIXES = [""] * 12 + [" please", " for me", " now", " thanks", " right now", " thank you"]


ORDINAL_WORDS = {"1": "first", "2": "second", "3": "third", "4": "fourth", "5": "fifth", "6": "sixth", "7": "seventh",
                 "8": "eighth", "9": "ninth", "10": "tenth"}


def step_text(s, first):
    """A sentence as one step of a longer one: no full stop, and lower case after a join (speech never has ". then")."""
    s = s.strip().rstrip(".!?,;").strip()
    if not first and s[:1].isupper() and not re.match(r"^(I|I'm|I'd|I'll)\b", s):
        s = s[:1].lower() + s[1:]
    return s


def name(cid):
    return cid.replace("-", "_")


def norm(text):
    return " ".join(re.sub(r"[^a-z0-9' ]", " ", text.lower()).split())


def run_tellmac(args, lines):
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
        path = f.name
    try:
        out = subprocess.run([TELLMAC] + args[:1] + [path] + args[1:], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(path)
    return [json.loads(l) for l in out.splitlines() if l.strip()]


def expand(pattern):
    """One random way to say a catalog phrase: "(open|launch) [the] {app}" → "launch the {app}"."""
    def choice(m):
        return rng.choice(m.group(1).split("|"))
    def optional(m):
        return rng.choice(m.group(1).split("|")) if rng.random() < 0.5 else ""
    for _ in range(4):  # nested groups
        pattern = re.sub(r"\(([^()\[\]]*)\)", choice, pattern)
        pattern = re.sub(r"\[([^()\[\]]*)\]", optional, pattern)
    return " ".join(pattern.split())


def fill(cid, template):
    """Fills a pattern's slots with spoken values: (sentence, slots as spoken)."""
    slots, text = {}, template
    for slot in re.findall(r"\{(\w+)\}", template):
        if slot == "n":
            n = rng.choice(list(NUMBERS.get(cid, range(1, 10))))
            spoken, value = (WORDS[n] if (n in WORDS and rng.random() < 0.35) else str(n)), str(n)
        elif slot in POOLS:
            spoken = value = rng.choice(POOLS[slot])
            if slot == "app2":
                while spoken == slots.get("app1"):
                    spoken = value = rng.choice(POOLS[slot])
        else:
            return None, None
        slots[slot] = value
        text = text.replace("{" + slot + "}", spoken, 1)
    return text, slots


def speechify(text):
    """Spoken style: fillers, wake words, politeness, the recognizer's capitals and full stops, a mishearing."""
    text = rng.choice(PREFIXES) + text + rng.choice(SUFFIXES)
    if rng.random() < 0.06:
        for a, b in CONFUSIONS:
            if a in text.lower() and a != b:
                text = re.sub(re.escape(a), b, text, flags=re.I)
                break
    if rng.random() < 0.4:
        first = text.split()[0].strip(",").lower() if text.split() else ""
        text = text[:1].upper() + text[1:] + ("?" if first in ("can", "could", "what", "where", "how", "is") else ".")
    return text


# label: per-command cap, multi-step requests, spoken forms of each near miss, share of "nothing fits".
# balanced3 (F-033): version 2 was 44% "nothing fits" and said nothing to home-assistant requests far more often than
# the first two version-3 sets, which were 25%.
SETS = {
    "balanced": (150, 4000, 1, 0.25),
    "large": (500, 10000, 2, 0.25),
    "balanced3": (150, 4000, 1, 0.40),
    "balanced4": (150, 4000, 1, 0.40),  # as balanced3, after the screen-brightness and sound filter (F-034)
}


def main():
    functions = json.loads(subprocess.run([TELLMAC, "functions"], capture_output=True, text=True, check=True).stdout)
    usable = {f["id"] for f in functions} - LISTEN_ONLY
    catalog = {c["id"]: c for c in json.load(open(os.path.join(ROOT, "Sources", "TellMacCore", "Resources", "commands.json")))["commands"]}

    # ---- the single-step pool, by command and source ----
    pool = collections.defaultdict(lambda: collections.defaultdict(list))  # cid -> source -> [(sentence, slots)]
    negatives = []
    for line in open(os.path.join(V3, "labelled.jsonl"), encoding="utf-8"):
        d = json.loads(line)
        if d["calls"] is None:
            negatives.append((d["sentence"], d["source"]))
        elif len(d["calls"]) == 1 and d["calls"][0][0] in usable:
            slots = dict(d["calls"][0][1])
            if slots.get("ordinal") in ORDINAL_WORDS:  # the matcher writes "1"; the validator takes "first"
                slots["ordinal"] = ORDINAL_WORDS[slots["ordinal"]]
            pool[d["calls"][0][0]]["real"].append((d["sentence"], slots))
    if os.path.exists(os.path.join(V3, "paraphrases.jsonl")):
        for line in open(os.path.join(V3, "paraphrases.jsonl"), encoding="utf-8"):
            d = json.loads(line)
            if d["command"] in usable:
                for _ in range(2):  # each paraphrase with two different fillings
                    s, slots = fill(d["command"], d["text"])
                    if s:
                        pool[d["command"]]["paraphrase"].append((s, slots))
    templates = collections.defaultdict(list)
    for f in sorted(os.listdir(os.path.join(ROOT, "training", "templates"))):
        for line in open(os.path.join(ROOT, "training", "templates", f), encoding="utf-8"):
            if line.strip() and not line.startswith("#"):
                cid, text = line.rstrip("\n").split("\t")
                if cid == "none":
                    negatives.append((text, "near-miss"))
                else:
                    templates[cid].append(text)
    for cid in usable:
        pats = templates.get(cid, []) + [p for p in catalog.get(cid, {}).get("say", []) for _ in range(2)]
        for _ in range(600):
            if not pats:
                break
            p = rng.choice(pats)
            s, slots = fill(cid, expand(p) if ("(" in p or "[" in p) else p)
            if s:
                pool[cid]["pattern"].append((s, slots))
    negatives += [(c, "chatter") for c in CHATTER for _ in range(3)]
    near_file = os.path.join(V3, "near-misses.jsonl")
    if os.path.exists(near_file):  # near_misses.py: Mac-like requests TellMac can't do
        negatives += [(json.loads(l)["text"], "near-miss") for l in open(near_file, encoding="utf-8")]
    # Questions TellMac's info commands answer aren't near misses: "battery" reads pmset (charge and time left),
    # "network-info" the Wi-Fi network and IP address.
    answered = re.compile(r"\b(battery|batteries|charge left|wi-?fi network|which network|what network|ip address|"
                          r"is (my |the )?wi-?fi|wi-?fi (on|off|connected|working)|connected to (the )?(internet|wi-?fi))\b", re.I)
    # Near misses that are TellMac commands after all ("skip this song, I hate it", "undo that last edit", "show me the
    # keyboard settings"): the matcher guard below misses them when they have extra words, so they go by their words.
    # 47 such lines were in the first two rounds' data as "nothing fits" (F-033).
    commandlike = re.compile(r"^(please |hey siri,? )?(undo|redo|paste|copy|select all|go back|go forward|save|print|skip|pause|"
                             r"mute|unmute|scroll|refresh|reload)\b|\b(turn (it|this|that|the (music|volume|sound|song)) (up|down|off)|"
                             r"pause|skip|next (song|track)|previous (song|track)|last (song|track)|mute|unmute|volume|louder|quieter|"
                             r"softer|settings?|preferences|options?)\b", re.I)
    dropped = sum(1 for t, src in negatives if src == "near-miss" and commandlike.search(t))
    negatives = [(t, src) for t, src in negatives if not (src == "near-miss" and (answered.search(t) or commandlike.search(t)))]
    print(f"near misses that are commands after all (dropped): {dropped}")
    # "Nothing fits" lines that are plain screen-brightness or sound commands on a Mac ("decrease brightness", "this is
    # too bright", "a little brighter thanks"): MASSIVE files them as smart-light requests, and balanced3 then said
    # nothing to "Increase my screen brightness" (F-034). Lines about lights, rooms, other devices or colours stay.
    screen_or_sound = re.compile(r"\b(bright(ness|er|en)?|dim(mer)?|darker|too dark|volume|louder|quieter|softer|mute|unmute|"
                                 r"can'?t hear|barely hear|turn (it|this|that) (up|down))\b", re.I)
    elsewhere = re.compile(r"\b(lights?|lamps?|bulbs?|chandelier|flashlight|torch|rooms?|kitchen|bedroom|bathroom|bed|"
                           r"hall(way)?|nook|living|dining|house|home|office|porch|garage|den|study|entr(ance|yway)|garden|pendant|"
                           r"yard|patio|basement|attic|lounge|floor|downstairs|upstairs|stairs|in here|outside|tv|"
                           r"television|car|phone|iphone|ipad|watch|alexa|google|hue|siri|weather|sun|sky|stars?|"
                           r"colou?rs?|red|blue|green|yellow|orange|purple|pink|white|photo|picture|image|video|clip|radio|"
                           r"song|station|podcast|alarm|ringtone|wallpaper|keyboard|font|text|brighton|future|day|"
                           r"volume (one|two|three|four|five|\d+))\b", re.I)
    plain = lambda t: bool(screen_or_sound.search(t)) and not elsewhere.search(t)
    print(f"\"nothing fits\" lines that are screen-brightness or sound commands (dropped): {sum(plain(t) for t, _ in negatives)}")
    negatives = [(t, src) for t, src in negatives if not plain(t)]
    # A "nothing fits" sentence TellMac's matcher reads as a command can't be "nothing" ("scroll down a bit" once was).
    # Listen's own words ("thank you", "never mind") are fine: listen handles them before the model runs.
    asked = list(dict.fromkeys(" ".join(t.split()) for t, _ in negatives))
    readings = {r["sentence"]: r["command"] for r in run_tellmac(["match-file", APPS_FILE], asked)}
    before = len(negatives)
    negatives = [(t, src) for t, src in negatives if readings.get(" ".join(t.split())) in (None, *LISTEN_ONLY)]
    print(f"\"nothing fits\" candidates: {before}, read by TellMac as a command (dropped): {before - len(negatives)}, "
          f"near misses: {sum(1 for _, src in negatives if src == 'near-miss')}")

    # ---- test sentences, to keep out ----
    tests = []
    for f in ("heldout.tsv", "cases.tsv", "public.tsv", "fresh.tsv", "compound.tsv", "compound2.tsv", "nearmiss.tsv"):
        for line in open(os.path.join(ROOT, "tests", "planner", f), encoding="utf-8"):
            if line.strip() and not line.startswith("#"):
                tests.append(set(norm(line.split("\t")[0]).split()))
    for line in open(os.path.join(CACHE, "datasets", "ovos", "test.jsonl"), encoding="utf-8"):
        tests.append(set(norm(json.loads(line)["utterance"]).split()))
    test_exact = {" ".join(sorted(t)) for t in tests}

    close_cache = {}

    def too_close(sentence):
        key = norm(sentence)
        if key not in close_cache:
            close_cache[key] = is_close(key)
        return close_cache[key]

    by_word = collections.defaultdict(set)
    for i, t in enumerate(tests):
        for word in t:
            by_word[word].add(i)

    def is_close(key):
        w = set(key.split())
        if " ".join(sorted(w)) in test_exact:
            return True
        near = set().union(*(by_word.get(x, set()) for x in w)) if w else set()
        return any(len(w & tests[i]) / max(1, len(w | tests[i])) >= 0.75 for i in near if abs(len(tests[i]) - len(w)) <= 3)

    def unused(key):
        w = set(key.split())
        if " ".join(sorted(w)) in test_exact:
            return True
        return any(len(w & t) / max(1, len(w | t)) >= 0.75 for t in tests if abs(len(t) - len(w)) <= 3)

    # ---- check every call once with TellMac's validator; keep its values ----
    flat = [(cid, src, s, slots) for cid, by in pool.items() for src, items in by.items() for s, slots in items]
    flat = [x for x in flat if x[0] != "run-shortcut"]
    # "Click on the first note" needs a position; one without ("click the note") can't run.
    flat = [x for x in flat if x[0] != "click-position" or ("ordinal" in x[3] or "index" in x[3])]
    # A generated sentence (paraphrase or pattern) that TellMac's matcher reads as a *different* command is dropped:
    # "search for {text}" written for "find on this page" is a web search to TellMac.
    generated = [i for i, x in enumerate(flat) if x[1] in ("paraphrase", "pattern")]
    asked = list(dict.fromkeys(" ".join(flat[i][2].split()) for i in generated))
    readings = {r["sentence"]: r for r in run_tellmac(["match-file", APPS_FILE], asked)}  # by sentence, never by position
    clash = {i for i in generated if (readings.get(" ".join(flat[i][2].split())) or {}).get("command") not in (None, flat[i][0])}
    print(f"generated sentences: {len(generated)}, read by TellMac as another command (dropped): {len(clash)}")
    flat = [x for i, x in enumerate(flat) if i not in clash]
    verdicts = run_tellmac(["validate", APPS_FILE], [json.dumps({"command": c, "slots": sl}) for c, _, _, sl in flat])
    checked = collections.defaultdict(lambda: collections.defaultdict(list))
    refused = collections.Counter()
    for (cid, src, s, _), v in zip(flat, verdicts):
        if v.get("ok"):
            checked[cid][src].append((s, v.get("slots", {})))
        else:
            refused[v.get("error", "")[:50]] += 1
    print(f"single-step candidates: {len(flat)}, refused by the validator: {sum(refused.values())} {refused.most_common(3)}")

    def build(cap, multi_count, label, near_copies, none_share):
        out = []  # (sentence, [(cid, slots)] or None, kind)
        seen = set()
        def add(sentence, calls, kind):
            k = norm(sentence)
            if k and k not in seen and not too_close(sentence):
                seen.add(k)
                out.append((sentence, calls, kind))
                return True
            return False
        singles = collections.defaultdict(list)
        for cid in usable:
            by = checked.get(cid, {})
            real = list({s: (s, v) for s, v in by.get("real", [])}.values())
            para = by.get("paraphrase", [])
            pat = by.get("pattern", [])
            rng.shuffle(real); rng.shuffle(para); rng.shuffle(pat)
            # Real wording first (up to 60% of the cap), then paraphrases, then patterns.
            order = real[:int(cap * 0.6)] + para + pat + real[int(cap * 0.6):]
            n = 0
            for s, slots in order:
                if n >= cap:
                    break
                spoken = speechify(s) if rng.random() < 0.33 else s
                if add(spoken, [(cid, slots)], "single"):
                    singles[cid].append((s, slots))
                    n += 1
        # Restarts: "open Notes, no wait, open Safari" means Safari.
        cids = [c for c in singles if singles[c]]
        for _ in range(int(multi_count * 0.08)):
            a, b = rng.sample(cids, 2)
            (sa, _), (sb, vb) = rng.choice(singles[a]), rng.choice(singles[b])
            add(f"{step_text(sa, True)}, {rng.choice(['no wait', 'no', 'actually', 'sorry'])}, {step_text(sb, False)}", [(b, vb)], "restart")
        # Multi-step: 2-4 short steps, with "it" sentences and "after".
        short = {c: [(s, v) for s, v in singles[c] if len(s.split()) <= 7] for c in cids}
        short = {c: v for c, v in short.items() if v}
        joins = [" and ", " and then ", ", then ", " then ", ", ", " and also ", ", after that ", " and after that "]
        it_steps = [("put it on the left", "left-half"), ("put it on the right", "right-half"), ("make it full screen", "full-screen"),
                    ("maximize it", "fill-screen"), ("snap it left", "left-half"), ("move it to the right", "right-half"),
                    ("minimize it", "minimize-window"), ("make it bigger", "window-bigger")]
        made = 0
        while made < multi_count:
            r = rng.random()
            if r < 0.15 and "open-app" in short:
                s1, v1 = rng.choice(short["open-app"])
                s2, c2 = rng.choice(it_steps)
                ok = add(step_text(s1, True) + rng.choice([" and ", " then ", ", then ", " and then "]) + s2, [("open-app", v1), (c2, {})], "multi-it")
            elif r < 0.22:
                a, b = rng.sample(list(short), 2)
                (sa, va), (sb, vb) = rng.choice(short[a]), rng.choice(short[b])
                verb = sa.split()[0].lower()
                if verb not in GERUNDS:
                    continue
                ok = add(f"{step_text(sb, True)} after {GERUNDS[verb]} {step_text(' '.join(sa.split()[1:]), False)}", [(a, va), (b, vb)], "multi-after")
            else:
                k = rng.choices([2, 3, 4], weights=[70, 22, 8])[0]
                chosen = rng.sample(list(short), k)
                steps = [rng.choice(short[c]) for c in chosen]
                text = step_text(steps[0][0], True)
                for s, _ in steps[1:]:
                    text += rng.choice(joins) + step_text(s, False)
                ok = add(speechify(text) if rng.random() < 0.3 else text, [(c, v) for c, (_, v) in zip(chosen, steps)], f"multi-{k}")
            made += 1 if ok else 0
        # "Nothing fits": `none_share` of everything. Near misses first, each in `near_copies` spoken forms (they teach
        # where TellMac's commands end, F-032); then real requests from MASSIVE and mobile-actions, and chatter.
        positives = len(out)
        want = int(positives * none_share / (1 - none_share))
        near = [s for s, src in negatives if src == "near-miss"]
        rest = [s for s, src in negatives if src != "near-miss"]
        rng.shuffle(near); rng.shuffle(rest)
        n = 0
        for copy in range(near_copies):
            for s in near:
                if add(s if copy == 0 and rng.random() < 0.7 else speechify(s), None, "near-miss"):
                    n += 1
        for s in rest:
            if n >= want:
                break
            if add(speechify(s) if rng.random() < 0.25 else s, None, "none"):
                n += 1
        rng.shuffle(out)
        folder = os.path.join(V3, label)
        os.makedirs(folder, exist_ok=True)
        def record(e):
            sentence, calls, _ = e
            if calls is None:
                assistant = {"role": "assistant", "content": NO_COMMAND}
            else:
                assistant = {"role": "assistant", "tool_calls": [{"type": "function", "function": {"name": name(c), "arguments": s}} for c, s in calls]}
            return {"messages": [{"role": "developer", "content": SYSTEM}, {"role": "user", "content": sentence}, assistant]}
        cut = int(len(out) * 0.95)
        for fname, part in (("train.jsonl", out[:cut]), ("valid.jsonl", out[cut:])):
            with open(os.path.join(folder, fname), "w", encoding="utf-8") as f:
                for e in part:
                    f.write(json.dumps(record(e), ensure_ascii=False) + "\n")
        kinds = collections.Counter(e[2] for e in out)
        per = collections.Counter(c for e in out if e[1] and len(e[1]) == 1 for c, _ in e[1])
        thin = sorted(per.items(), key=lambda x: x[1])[:8]
        summary = {"examples": len(out), "train": cut, "valid": len(out) - cut, "kinds": dict(kinds),
                   "commands": len(per), "fewest": thin, "missing": sorted(usable - set(per))}
        json.dump(summary, open(os.path.join(folder, "summary.json"), "w"), indent=1)
        print(label, json.dumps(summary))

    for label in sys.argv[1:] or ["balanced", "large"]:
        build(*SETS[label][:2], label, *SETS[label][2:])


if __name__ == "__main__":
    main()
