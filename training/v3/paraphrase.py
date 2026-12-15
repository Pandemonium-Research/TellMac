"""Model version 3, step 3a: spoken paraphrases of every command, written by an open model on FreeInference
(D-021 part C, F-031).

One request per command, one at a time (FreeInference's free tier; a 429 means wait). Each asks for 15 casual
spoken ways to say the command, with placeholders like {app} where a value goes; real values are filled in later.
Only TellMac's own command list goes into the prompts: never anything personal (FreeInference logs prompts).
Needs FREEINFERENCE_API_KEY in TellMac's .env (git-ignored). Sent with curl: Python's default user agent gets 403.

Output: ~/Library/Caches/TellMac/training/v3/paraphrases.jsonl, one {"command", "model", "text"} per line. A rerun
skips commands already done, so it can continue the next day if the daily quota runs out.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.expanduser("~/Library/Caches/TellMac/training/v3/paraphrases.jsonl")
TELLMAC = os.path.join(ROOT, ".build", "release", "tellmac")
CATALOG = os.path.join(ROOT, "Sources", "TellMacCore", "Resources", "commands.json")
API = "https://freeinference.org/v1/chat/completions"
MODELS = ["deepseek-v4-flash", "deepseek-v4-flash", "qwen4-35b-a3b"]  # mostly DeepSeek: more like real speech (F-031)


def key():
    for line in open(os.path.join(ROOT, ".env"), encoding="utf-8"):
        if line.startswith("FREEINFERENCE_API_KEY="):
            return line.split("=", 1)[1].strip()
    sys.exit("FREEINFERENCE_API_KEY is not in .env")


def readable(pattern):
    """A catalog phrase as an example: "(open|launch) [the] {app} [app]" → "open {app}"."""
    s = re.sub(r"\[[^\]]*\]", "", pattern)
    s = re.sub(r"\(([^|)]*)[^)]*\)", r"\1", s)
    return " ".join(s.split())


def header_file(api_key):
    """The key in a private file for curl (-H @file), never on the command line, where the process list shows it."""
    fd, path = tempfile.mkstemp(suffix=".headers")
    os.fchmod(fd, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(f"Authorization: Bearer {api_key}\nContent-Type: application/json\n")
    return path


def ask(headers, model, prompt):
    body = {"model": model, "temperature": 0.95, "max_tokens": 700, "messages": [{"role": "user", "content": prompt}]}
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
        json.dump(body, f)
        path = f.name
    try:
        for attempt in range(6):
            r = subprocess.run(["curl", "-s", "-m", "120", "-w", "\n%{http_code}", "-H", f"@{headers}", "-d", f"@{path}", API],
                               capture_output=True, text=True)
            text, _, code = r.stdout.rpartition("\n")
            if code == "200":
                try:
                    return json.loads(text)["choices"][0]["message"]["content"] or ""
                except (ValueError, KeyError, IndexError, TypeError):  # an "OK" that isn't an answer: try again
                    print(f"  unreadable answer: {text[:80]!r}", flush=True)
                    time.sleep(5)
                    continue
            if code == "429":
                time.sleep(20 * (attempt + 1))  # busy, or the daily quota: wait, then try again
                continue
            print(f"  HTTP {code}: {text[:160]}", flush=True)
            time.sleep(5)
        return None
    finally:
        os.unlink(path)


def main():
    headers = header_file(key())
    try:
        run(headers)
    finally:
        if os.path.exists(headers):
            os.unlink(headers)  # the key file goes even if something fails


def run(headers):
    functions = json.loads(subprocess.run([TELLMAC, "functions"], capture_output=True, text=True, check=True).stdout)
    catalog = {c["id"]: c for c in json.load(open(CATALOG, encoding="utf-8"))["commands"]}
    done = set()
    if os.path.exists(OUT):
        done = {json.loads(l)["command"] for l in open(OUT, encoding="utf-8")}
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    todo = [f for f in functions if f["id"] not in done]
    print(f"{len(functions)} commands, {len(done)} done before, {len(todo)} to do", flush=True)
    with open(OUT, "a", encoding="utf-8") as out:
        for n, f in enumerate(todo):
            c = catalog.get(f["id"], {})
            slots = sorted(f.get("parameters", {}).get("properties", {}))
            required = sorted(f.get("parameters", {}).get("required", slots))  # optional ones ({area}) may be left out
            examples = [readable(p) for p in c.get("say", [])[:3]]
            place = (f" Write the placeholder{'s' if len(required) > 1 else ''} " + ", ".join("{" + s + "}" for s in required) +
                     " exactly as written, where the value goes, in every line." +
                     (" You may also use " + ", ".join("{" + s + "}" for s in slots if s not in required) + "." if set(slots) - set(required) else "")
                     ) if slots else ""
            prompt = (f"People talk to their Mac with a voice assistant. One thing it can do: {c.get('title', f['id'])}"
                      f" ({f['description']}). Some ways to say it: {'; '.join(examples)}.\n"
                      f"Write 15 different short ways a person might say this out loud. Casual spoken English, varied wording"
                      f" and length (2 to 12 words), some terse, some polite.{place} One per line. No numbering, no quotes,"
                      f" no explanations.")
            model = MODELS[n % len(MODELS)]
            reply = ask(headers, model, prompt)
            if reply is None:
                print(f"{f['id']}: no answer, stopping (try again later; done ones are kept)", flush=True)
                break
            kept = 0
            for line in reply.splitlines():
                t = re.sub(r"^\s*([-*•]|\d+[.)])\s*", "", line).strip().strip('"“”').strip()
                if not t or not (2 <= len(t.split()) <= 14) or any("{" + s + "}" not in t for s in required):
                    continue
                if re.search(r"\{(?!" + "|".join(map(re.escape, slots or ["-"])) + r")\w+\}", t):  # a placeholder we didn't ask for
                    continue
                out.write(json.dumps({"command": f["id"], "model": model, "text": t}, ensure_ascii=False) + "\n")
                kept += 1
            out.flush()
            print(f"[{n + 1}/{len(todo)}] {f['id']}: {kept} kept ({model})", flush=True)


if __name__ == "__main__":
    main()
