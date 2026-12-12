#!/usr/bin/env python3
"""Scores the trained FunctionGemma adapter on the frozen test sentences (T-010, D-012).

Same scoring as `tellmac plan-test`: a plan is right when it has the expected commands in order
("a|b" alternatives, "none" = nothing should run). Calls go through TellMac's validator, as at run time.
Two ways: the model alone, and TellMac's flow (fast matcher first, the model only when it finds nothing).

Usage: ~/Library/Caches/TellMac/venv/bin/python training/eval.py [adapter folder]
"""
import json, os, re, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.expanduser("~/Library/Caches/TellMac")
TELLMAC = os.path.join(ROOT, ".build", "debug", "tellmac")
MODEL = os.path.join(CACHE, "models", "functiongemma-270m-it-bf16")
SYSTEM = "You are a model that can do function calling with the following functions"
CALL = re.compile(r"<start_function_call>call:([a-z0-9_]+)\{(.*?)\}<end_function_call>", re.S)
ARG = re.compile(r"([a-z0-9_]+):(?:<escape>(.*?)<escape>|([^,}]+))")


def tellmac(verb, lines):
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write("\n".join(lines) + "\n")
    try:
        out = subprocess.run([TELLMAC, verb, f.name], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(f.name)
    return [json.loads(l) for l in out.splitlines() if l.strip()]


def parse(text):
    calls = []
    for name, body in CALL.findall(text):
        args = {k: (a if a else b).strip() for k, a, b in ARG.findall(body)}
        calls.append((name.replace("_", "-"), args))
    return calls


JOINS = [["and", "then"], ["and"], ["then"]]


def normalize(text):
    return re.sub(r"[^a-z0-9.' ]", " ", text.lower().replace("’", "'")).split()


def parts(words):
    """The sentence split at "and" / "then", as TellMac's Planner.parts does."""
    out, i = [[]], 0
    while i < len(words):
        j = next((j for j in JOINS if words[i:i + len(j)] == j), None)
        if j:
            if out[-1]:
                out.append([])
            i += len(j)
            continue
        out[-1].append(words[i]); i += 1
    return [p for p in out if p]


def main():
    import math
    from mlx_lm import load, stream_generate
    args = sys.argv[1:]
    sets = [a for a in args if a.endswith(".tsv")] or ["heldout.tsv", "cases.tsv"]
    others = [a for a in args if not a.endswith(".tsv")]
    adapter = others[0] if others else os.path.join(CACHE, "training", "adapters")
    # A merged model folder (no separate adapter) can be scored with TELLMAC_MODEL=<folder>.
    merged = os.environ.get("TELLMAC_MODEL")
    model, tok = load(merged) if merged else load(MODEL, adapter_path=adapter)
    def ask(sentence):
        """The model's calls, after TellMac's validator, with the lowest probability of any token it wrote."""
        prompt = tok.apply_chat_template([{"role": "developer", "content": SYSTEM}, {"role": "user", "content": sentence}],
                                         tokenize=False, add_generation_prompt=True)
        start = time.perf_counter()
        text, lowest = "", 0.0
        for r in stream_generate(model, tok, prompt=prompt, max_tokens=80):
            text += r.text
            lowest = min(lowest, r.logprobs[r.token].item())
        ms = (time.perf_counter() - start) * 1000
        calls = parse(text)
        if calls:
            verdicts = tellmac("validate", [json.dumps({"command": c, "slots": s}) for c, s in calls])
            if not all(v["ok"] for v in verdicts):
                calls = []
        return [c for c, _ in calls], math.exp(lowest), ms
    ask("open safari")  # warm-up, not counted

    report = []
    all_results = {}
    for fname in sets:
        rows = [l.rstrip("\n").split("\t") for l in open(os.path.join(ROOT, "tests", "planner", fname), encoding="utf-8")
                if not l.startswith("#") and l.strip()]
        sentences = [r[0] for r in rows]
        fast = tellmac("match-file", sentences)
        results = {"model": [], "flow": []}
        times = []
        for (sentence, expected, *_), f in zip(rows, fast):
            model_plan, confidence, ms = ask(sentence)
            times.append(ms)
            # TellMac's flow (Planner.understand): fast matcher; else split at and/then when a part is a
            # command by itself, each part by the matcher or the model; else the whole sentence to the model.
            how = "model"
            flow_plan, flow_conf = model_plan, confidence
            if f["command"]:
                flow_plan, flow_conf, how = [f["command"]], 1.0, "fast"
            else:
                ps = [" ".join(p) for p in parts(normalize(sentence))]
                if len(ps) > 1:
                    pm = tellmac("match-file", ps)
                    if any(m["command"] for m in pm):
                        steps, conf = [], 1.0
                        for p, m in zip(ps, pm):
                            if m["command"]:
                                steps.append(m["command"])
                            elif len(p.split()) < 2:  # as in Swift: a one-word part never goes to the model alone
                                steps = []
                                break
                            else:
                                sub, c, _ = ask(p)
                                if not sub:
                                    steps = []
                                    break
                                steps += sub; conf = min(conf, c)
                        if steps:
                            flow_plan, flow_conf, how = steps, conf, "parts"
            want = [] if expected == "none" else [set(step.split("|")) for step in expected.split(" > ")]
            nothing_ok = not want or (len(want) == 1 and "none" in want[0])  # "x|none": x or nothing are both fine
            for kind, plan, conf in (("model", model_plan, confidence), ("flow", flow_plan, flow_conf)):
                ok = (not plan and nothing_ok) or (len(plan) == len(want) and all(c in w for c, w in zip(plan, want)))
                wrong = bool(plan) and not ok
                results[kind].append((sentence, expected, plan, ok, wrong, ms, conf, how))
        all_results[fname] = results["flow"]
        times.sort()
        median, p90 = times[len(times) // 2], times[min(len(times) - 1, int(len(times) * 0.9))]
        report.append(f"## {fname} ({len(rows)} sentences)")
        for kind, label in (("model", "model alone"), ("flow", "TellMac's flow: fast matcher, then the model")):
            res = results[kind]
            right = sum(r[3] for r in res); wrong = sum(r[4] for r in res); empty = sum(1 for r in res if not r[2])
            report.append(f"{label}: {right} of {len(res)} right, {wrong} would run something not asked for, {empty} no plan")
        report.append(f"model time per sentence: median {median:.0f} ms, 90th percentile {p90:.0f} ms")
        for sentence, expected, plan, ok, wrong, ms, conf, how in results["flow"]:
            mark = "✓" if ok else ("✗ WRONG ACTION" if wrong else "✗ no plan")
            report.append(f"{mark}  {sentence}  →  {' > '.join(plan) or 'nothing'}   [{how}, confidence {conf:.2f}]   (expected {expected})")
        report.append("")
    # Does the model's confidence separate its right plans from its wrong ones?
    report.append("## confidence of plans the model made (lowest token probability), flow results")
    for fname, res in all_results.items():
        made = [r for r in res if r[2] and r[7] != "fast"]
        right = sorted(round(r[6], 2) for r in made if r[3]); wrong = sorted(round(r[6], 2) for r in made if r[4])
        report.append(f"{fname}: right {right}")
        report.append(f"{fname}: wrong {wrong}")
        # The 95% rule (D-013): model plans below 0.95 are shown and wait for a key press instead of running.
        report.append(f"{fname}: with the 95% rule, {sum(1 for c in wrong if c >= 0.95)} of {len(wrong)} wrong model plans would run without asking; "
                      f"{sum(1 for c in right if c < 0.95)} of {len(right)} right ones would be asked about")
    print("\n".join(report))


if __name__ == "__main__":
    main()
