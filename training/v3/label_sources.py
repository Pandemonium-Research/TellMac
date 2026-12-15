"""Model version 3, step 2: label the real sentences from the public sources (D-021 part C, F-031).

Precision over quantity: a sentence gets a label only from TellMac's own matcher (with a fixed list of common Mac
apps, training/apps.txt) or from a source's own action plus a simple rule; anything else is dropped, never guessed.
Requests TellMac can't do (from MASSIVE and mobile-actions) become "nothing fits" examples.

Input: ~/Library/Caches/TellMac/datasets/ (training/sources/). Output: ~/Library/Caches/TellMac/training/v3/labelled.jsonl,
one {"sentence", "calls": [[command, slots], ...] or null, "source", "how"} per line, plus a summary.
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
DATA = os.path.join(CACHE, "datasets")
OUT = os.path.join(CACHE, "training", "v3")
TELLMAC = os.path.join(ROOT, ".build", "release", "tellmac")  # release: about 10× faster than debug for bulk matching
APPS_FILE = os.path.join(ROOT, "training", "apps.txt")
APPS = [l.strip() for l in open(APPS_FILE, encoding="utf-8") if l.strip() and not l.startswith("#")]
rng = random.Random(3)

# Privacy: nothing with an email address, a phone-like number or a link (the sources use made-up ones, but the
# model shouldn't learn to produce them).
PRIVATE = re.compile(r"@|\b\d[\d\s().-]{6,}\d\b|https?://|www\.", re.I)


def words(s):
    return len(s.split())


def clean(s):
    return " ".join(s.replace("’", "'").split()).strip(" .")


def match_file(sentences):
    """TellMac's matcher on many sentences at once, with the fixed app list: one result per sentence, in order.
    Results are paired by the sentence match-file echoes, never by position: it skips empty lines, and one skipped
    line once shifted every later label (MASSIVE, first run)."""
    unique = list(dict.fromkeys(" ".join(t.split()) for t in sentences if t.strip()))
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write("\n".join(unique) + "\n")
        path = f.name
    try:
        out = subprocess.run([TELLMAC, "match-file", path, APPS_FILE], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(path)
    results = {r["sentence"]: r for r in (json.loads(l) for l in out.splitlines() if l.strip())}
    missing = sum(1 for t in unique if t not in results)
    if missing:
        print(f"  match-file gave no result for {missing} of {len(unique)} sentences (treated as no match)", flush=True)
    return [results.get(" ".join(t.split()), {"command": None}) for t in sentences]


def norm(s):
    return " ".join(re.sub(r"[^a-z0-9' ]", " ", s.lower()).split())


PURPOSE = re.compile(r"\s+(to|in order to)\s+(view|access|set|see|open|select|check|go|change|enable|disable|proceed|continue|"
                     r"confirm|save|search|get|enter|choose|start|show|play|read|know|apply|filter|sort|book|buy|edit|create|find|"
                     r"use|make|send|add|remove|display|move|close|return|explore|watch|listen|share|download|upload|turn)\b.*$")
RELATIONAL = re.compile(r"\b(next to|outside|beside|below|above|under|near|behind|between|left of|right of|of the)\b")
PLACE = re.compile(r"\b(in|on|within|into|inside|at)\s+(the\s+|a\s+|this\s+|my\s+)?(\w+\s+)?(bar|box|field|button|document|"
                   r"page|section|area|tab|book|app|website|site|file|screen|list|menu|top|bottom|left|right)\b|^the term\b")
APP_COMMANDS = {"open-app", "switch-to-app", "quit-app", "hide-app", "force-quit-app"}


def plausible(sentence, cid, slots, how="matcher"):
    """A matcher label that reads true: its words are in the sentence, and it hasn't swallowed a place or a purpose.
    Returns the (cleaned) slots, or None to drop the sentence."""
    if how != "matcher":
        return slots
    said = norm(sentence)
    slots = dict(slots)
    for k in ("label", "text", "field", "thing"):
        if k in slots and norm(str(slots[k])) not in said:
            return None  # not from this sentence
    if cid == "click-named":
        label = re.sub(r"^text\s+", "", PURPOSE.sub("", " ".join(str(slots["label"]).split()))).strip()
        if not label or len(label.split()) > 4 or RELATIONAL.search(norm(label)) or " for " in f" {norm(label)} ":
            return None
        slots["label"] = label
    elif cid == "click-position":
        if "index" in slots or len(norm(slots.get("thing", "")).split()) > 3:
            return None
    elif cid in ("type-text", "web-search", "search-site"):
        if PLACE.search(norm(slots.get("text", ""))) or len(norm(slots.get("text", "")).split()) > 8:
            return None
    elif cid == "type-in-field":
        f = norm(slots.get("field", ""))
        if len(f.split()) > 4 or re.search(r"\b(and|then|press|proceed|to)\b", f) or len(norm(slots.get("text", "")).split()) > 8:
            return None
    elif cid in APP_COMMANDS:
        if norm(slots.get("app", "")) not in said:
            return None  # "open book" is not Font Book
    return slots


# ---- AndroidControl ----------------------------------------------------------------------------------------------

LOCATION = re.compile(r"\s+(at|on|in|from|near|under|above|below|beside|next to|to the)\s+(the\s+)?"
                      r"(top|bottom|left|right|middle|center|centre|corner|upper|lower|screen|page|side|end|beginning)\b.*$", re.I)
PHONE_WORDS = re.compile(r"\b(tap|swipe|long press|double tap)\b", re.I)


def as_click(instruction):
    """Phone wording as a Mac click sentence for the matcher: "Tap on the share option at the bottom" → "click on the share option"."""
    s = LOCATION.sub("", instruction)
    s = re.sub(r"^(tap|select|choose|press|hit)\b", "click", s, flags=re.I)
    return s


SIDE_APPS = {  # phone apps whose Mac equivalent has another name
    "chrome": "Google Chrome", "google chrome": "Google Chrome", "settings": "System Settings", "files": "Finder",
    "file manager": "Finder", "play store": "App Store", "google play store": "App Store", "camera": "Photo Booth",
    "gallery": "Photos", "google photos": "Photos", "clock": "Clock", "calculator": "Calculator", "calendar": "Calendar",
    "google calendar": "Calendar", "contacts": "Contacts", "messages": "Messages", "maps": "Maps", "google maps": "Maps",
    "notes": "Notes", "keep notes": "Notes", "google keep": "Notes", "spotify": "Spotify", "whatsapp": "WhatsApp",
    "telegram": "Telegram", "zoom": "zoom.us", "slack": "Slack", "microsoft teams": "Microsoft Teams", "teams": "Microsoft Teams",
    "outlook": "Microsoft Outlook", "microsoft outlook": "Microsoft Outlook", "word": "Microsoft Word", "excel": "Microsoft Excel",
    "notion": "Notion", "discord": "Discord", "vlc": "VLC", "evernote": "Evernote", "trello": "Trello", "dropbox": "Dropbox",
    "google drive": "Google Drive", "drive": "Google Drive", "onedrive": "OneDrive", "kindle": "Kindle", "audible": "Audible",
    "skype": "Skype", "signal": "Signal", "firefox": "Firefox", "opera": "Opera", "microsoft edge": "Microsoft Edge", "edge": "Microsoft Edge",
    "todoist": "Todoist", "asana": "Asana", "1password": "1Password", "bitwarden": "Bitwarden", "chatgpt": "ChatGPT",
    "perplexity": "Perplexity", "podcasts": "Podcasts", "google podcasts": "Podcasts", "music": "Music", "youtube music": "Music",
}
SITE_APPS = {"youtube": "youtube", "gmail": "gmail", "reddit": "reddit", "amazon": "amazon", "netflix": "netflix",
             "linkedin": "linkedin", "wikipedia": "wikipedia", "github": "github", "twitter": "twitter", "x": "twitter",
             "facebook": "facebook", "instagram": "instagram", "pinterest": "pinterest", "quora": "quora", "ebay": "ebay"}
FIELD = re.compile(r"\b(search (bar|box|field)|address bar|text (box|field)|input (box|field)|message (box|field)|"
                   r"comment (box|section)|(name|title|email|subject|note|description|url|location) (field|box))\b", re.I)


def label_android_control(rows):
    """[(sentence, calls, how)] for AndroidControl's step instructions."""
    steps = []
    seen = set()
    for line in rows:
        e = json.loads(line)
        for s in e["steps"]:
            text = clean(s["instruction"])
            key = text.lower()
            if not text or key in seen or words(text) > 14 or PRIVATE.search(text):
                continue
            seen.add(key)
            steps.append((text, s["action"]))
    # TellMac's matcher: the instruction as it is, then as a Mac click sentence.
    direct = match_file([t for t, _ in steps])
    # Click wording only where it can help: click steps the matcher didn't read as they are.
    retry = [i for i, ((t, a), m) in enumerate(zip(steps, direct)) if not m["command"] and a.get("action_type") == "click"
             and as_click(t) != t]
    clicky = dict(zip(retry, match_file([as_click(steps[i][0]) for i in retry])))
    out = []
    for i, (text, action) in enumerate(steps):
        kind = action.get("action_type")
        m1, m2 = direct[i], clicky.get(i, {"command": None})
        m = m1 if m1["command"] else (m2 if m2["command"] else None)
        if m:
            slots = plausible(text, m["command"], m["slots"])
            if slots is not None:
                out.append((text, [(m["command"], slots)], "matcher"))
            continue
        low = text.lower()
        if kind == "input_text":
            typed = clean(action.get("text", ""))
            if typed and typed.lower() in low and words(typed) <= 8 and not PRIVATE.search(typed):
                f = FIELD.search(low)
                if f:
                    out.append((text, [("type-in-field", {"text": typed, "field": f.group(0)})], "rule"))
                elif re.match(r"^(type|enter|write|input)\b", low):
                    out.append((text, [("type-text", {"text": typed})], "rule"))
        elif kind == "scroll":
            d = re.search(r"\bscroll(ing)?\s+(up|down)\b", low)
            if d:
                out.append((text, [("scroll-" + d.group(2), {})], "rule"))
        elif kind == "navigate_back" and re.match(r"^(go|navigate|move|return)\s+back\b", low) and words(text) <= 8:
            out.append((text, [("go-back", {})], "rule"))
        elif kind == "open_app" and re.match(r"^(open|launch|start|go to)\b", low):
            app = action.get("app_name", "").strip().lower()
            if app in SITE_APPS:
                out.append((text, [("open-site", {"site": SITE_APPS[app]})], "rule"))
            elif app in SIDE_APPS:
                out.append((text, [("open-app", {"app": SIDE_APPS[app]})], "rule"))
    return out, len(steps)


# ---- OmniACT -----------------------------------------------------------------------------------------------------

HOTKEYS = {("command", "t"): "new-tab", ("command", "w"): "close-tab", ("command", "n"): "new-window", ("command", "c"): "copy",
           ("command", "v"): "paste", ("command", "x"): "cut", ("command", "z"): "undo", ("command", "shift", "z"): "redo",
           ("command", "a"): "select-all", ("command", "s"): "save", ("command", "p"): "print", ("command", "r"): "reload",
           ("command", "m"): "minimize-window", ("command", "h"): "hide-front-app", ("command", "q"): "quit-front-app",
           ("command", "shift", "t"): "reopen-tab", ("command", "["): "go-back", ("command", "]"): "go-forward"}
PRESSES = {"enter": "press-enter", "return": "press-enter", "esc": "escape", "escape": "escape"}


def label_omniact(tasks):
    items = []
    for path, body in tasks.items():
        m = re.search(r"Task:\s*(.*)", body)
        if not m:
            continue
        text = clean(m.group(1))
        script = [l.strip() for l in body.split("\n") if l.strip().startswith("pyautogui.")]
        if text and words(text) <= 14 and not PRIVATE.search(text):
            items.append((text, script))
    items = list({t.lower(): (t, s) for t, s in items}.values())
    matched = match_file([t for t, _ in items])
    out = []
    for (text, script), m in zip(items, matched):
        if m["command"]:
            slots = plausible(text, m["command"], m["slots"])
            if slots is not None:
                out.append((text, [(m["command"], slots)], "matcher"))
            continue
        if len(script) != 1:
            continue
        line = script[0]
        hk = re.match(r"pyautogui\.hotkey\((.*)\)", line)
        pr = re.match(r"pyautogui\.press\(['\"](\w+)['\"]\)", line)
        sc = re.match(r"pyautogui\.scroll\((-?\d+)", line)
        if hk:
            keys = tuple(k.strip(" '\"").lower().replace("cmd", "command") for k in hk.group(1).split(","))
            if keys in HOTKEYS:
                out.append((text, [(HOTKEYS[keys], {})], "rule"))
        elif pr and pr.group(1).lower() in PRESSES:
            out.append((text, [(PRESSES[pr.group(1).lower()], {})], "rule"))
        elif sc and re.search(r"\bscroll\b", text, re.I):
            out.append((text, [("scroll-down" if int(sc.group(1)) < 0 else "scroll-up", {})], "rule"))
    return out, len(items)


# ---- MASSIVE and mobile-actions -----------------------------------------------------------------------------------

NO_EQUIVALENT = re.compile(r"^(alarm|calendar|cooking|datetime|email|general|iot|lists|news|qa|recommendation|takeaway|transport|weather)_"
                           r"|^(music_dislikeness|music_likeness|music_query|play_audiobook|play_game|play_podcasts|play_radio|social_query)$")


MASSIVE_KEEP = {"mute", "unmute", "volume-up", "volume-down", "play-pause", "next-track", "previous-track", "open-app",
                "web-search", "search-site", "open-settings-pane", "brightness-up", "brightness-down"}


def label_massive():
    rows = [json.loads(l) for l in open(os.path.join(DATA, "1.1", "data", "en-US.jsonl"), encoding="utf-8")]
    rows = [r for r in rows if r["partition"] != "test"]  # MASSIVE's test part is the "nothing fits" test (D-015)
    utts = [clean(re.sub(r"^(olly|alexa|siri|google)\s*,?\s*", "", r["utt"])) for r in rows]
    matched = match_file(utts)
    pos, neg = [], []
    for r, u, m in zip(rows, utts, matched):
        if not u or PRIVATE.search(u):
            continue
        if m["command"]:
            # A voice assistant's requests: on a Mac they mean volume, media, apps, searches, settings; never clicks.
            if m["command"] in MASSIVE_KEEP and not re.match(r"^(ok|okay|hey)\s+google\b", u):
                slots = plausible(u, m["command"], m["slots"])
                if slots is not None:
                    pos.append((u, [(m["command"], slots)], "matcher"))
        elif r["intent"] in ("audio_volume_up", "audio_volume_down", "audio_volume_mute") and not re.search(r"\d|percent|to (low|high|max)", u):
            pos.append((u, [({"audio_volume_up": "volume-up", "audio_volume_down": "volume-down", "audio_volume_mute": "mute"}[r["intent"]], {})], "rule"))
        elif NO_EQUIVALENT.search(r["intent"]):
            neg.append((u, None, "massive-none"))
    return pos, neg


def label_mobile_actions():
    pos, neg = [], []
    texts, fns = [], []
    for line in open(os.path.join(DATA, "mobile-actions.jsonl"), encoding="utf-8"):
        d = json.loads(line)
        user = next((m["content"] for m in d["messages"] if m["role"] == "user"), "")
        calls = [c["function"]["name"] for m in d["messages"] if m["role"] == "assistant" for c in (m.get("tool_calls") or [])]
        if user and words(user) <= 25 and not PRIVATE.search(user):
            texts.append(clean(user))
            fns.append(calls)
    matched = match_file(texts)
    for u, calls, m in zip(texts, fns, matched):
        if m["command"]:
            slots = plausible(u, m["command"], m["slots"])
            if slots is not None:
                pos.append((u, [(m["command"], slots)], "matcher"))
        elif calls == ["open_wifi_settings"]:
            pos.append((u, [("open-settings-pane", {"pane": "Wi-Fi"})], "rule"))
        elif calls and "open_wifi_settings" not in calls:
            neg.append((u, None, "mobile-none"))
    return pos, neg


def main():
    os.makedirs(OUT, exist_ok=True)
    report = {}
    everything = []
    ac_rows = open(os.path.join(DATA, "android_control", "android_control_text.jsonl"), encoding="utf-8").readlines()
    ac, ac_total = label_android_control(ac_rows)
    report["androidcontrol"] = {"step sentences": ac_total, "labelled": len(ac)}
    everything += [(s, c, "androidcontrol", h) for s, c, h in ac]
    omni, omni_total = label_omniact(json.load(open(os.path.join(DATA, "omniact", "tasks.json"), encoding="utf-8")))
    report["omniact"] = {"tasks": omni_total, "labelled": len(omni)}
    everything += [(s, c, "omniact", h) for s, c, h in omni]
    mpos, mneg = label_massive()
    report["massive"] = {"labelled": len(mpos), "nothing fits": len(mneg)}
    everything += [(s, c, "massive", h) for s, c, h in mpos + mneg]
    apos, aneg = label_mobile_actions()
    report["mobile-actions"] = {"labelled": len(apos), "nothing fits": len(aneg)}
    everything += [(s, c, "mobile-actions", h) for s, c, h in apos + aneg]
    with open(os.path.join(OUT, "labelled.jsonl"), "w", encoding="utf-8") as f:
        for s, c, src, how in everything:
            f.write(json.dumps({"sentence": s, "calls": c, "source": src, "how": how}, ensure_ascii=False) + "\n")
    per_command = collections.Counter(c[0][0] for _, c, _, _ in everything if c)
    report["commands covered"] = len(per_command)
    report["top commands"] = per_command.most_common(15)
    report["how"] = dict(collections.Counter(h for *_, h in everything))
    json.dump(report, open(os.path.join(OUT, "labelled-summary.json"), "w"), indent=1)
    print(json.dumps(report, indent=1))
    print("\nSamples:")
    for src in ("androidcontrol", "omniact", "massive", "mobile-actions"):
        pool = [e for e in everything if e[2] == src and e[1]]
        for s, c, _, how in rng.sample(pool, min(6, len(pool))):
            print(f"  [{src}/{how}] {s!r} → {c}")


if __name__ == "__main__":
    main()
