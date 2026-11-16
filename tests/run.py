"""Run tests/tasks.json against any OpenAI-style chat address and score the answers.

    python tests/run.py --base http://127.0.0.1:8080 --label qwen3.5-4b-q4

Standard library only. Writes results/<label>.json and prints a summary.
The automatic checks are deliberately simple; every answer is saved so a person can read it.
"""
import argparse, json, os, re, subprocess, sys, tempfile, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = [{"type": "function", "function": {
    "name": "get_weather", "description": "Get the current weather for a city.",
    "parameters": {"type": "object", "properties": {"city": {"type": "string"}}, "required": ["city"]}}}]


def call(base, prompt, tools, timeout, key):
    body = {"model": "local", "messages": [{"role": "user", "content": prompt}], "temperature": 0, "max_tokens": 1024}
    if tools:
        body["tools"] = TOOLS
    headers = {"Content-Type": "application/json"}
    if key:
        headers["Authorization"] = "Bearer " + key
    req = urllib.request.Request(base.rstrip("/") + "/v1/chat/completions", json.dumps(body).encode("utf-8"), headers)
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        data = json.loads(r.read().decode("utf-8"))
    return data, time.time() - t0


def has_script(text, script):
    lo, hi = {"arabic": (0x0600, 0x06FF), "devanagari": (0x0900, 0x097F)}[script]
    return any(lo <= ord(c) <= hi for c in text)


def strip_thinking(text):
    return re.sub(r"<think>.*?</think>", "", text or "", flags=re.S).strip()


def extract_code(text):
    m = re.findall(r"```(?:python)?\s*\n(.*?)```", text, flags=re.S)
    return (m[0] if m else text).strip()


def run_python(code, tests, timeout=20):
    src = code + "\n\n" + "\n".join(tests) + "\nprint('TESTS_OK')\n"
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "t.py")
        with open(path, "w", encoding="utf-8") as f:
            f.write(src)
        try:
            p = subprocess.run([sys.executable, "-I", path], capture_output=True, text=True, timeout=timeout, cwd=d)
        except subprocess.TimeoutExpired:
            return False, "timeout"
    ok = "TESTS_OK" in p.stdout
    return ok, "" if ok else (p.stderr.strip().splitlines() or ["no output"])[-1]


def check(task, msg):
    c = task["check"]
    text = strip_thinking(msg.get("content") or "")
    low = text.lower()
    calls = msg.get("tool_calls") or []
    kind = c["type"]
    if "forbid_script" in c and has_script(text, c["forbid_script"]):
        return False, "contains " + c["forbid_script"] + " script"
    if kind == "all_any":
        for group in c["groups"]:
            if not any(g.lower() in low for g in group):
                return False, "missing one of " + "/".join(group)
        return True, ""
    if kind == "script":
        return (True, "") if has_script(text, c["require_script"]) else (False, "no " + c["require_script"] + " script")
    if kind == "python":
        return run_python(extract_code(text), c["tests"])
    if kind == "tool":
        for tc in calls:
            fn = tc.get("function", {})
            if fn.get("name") != c["name"]:
                continue
            try:
                args = json.loads(fn.get("arguments") or "{}")
            except ValueError:
                return False, "tool arguments are not valid JSON"
            val = str(args.get(c["arg"], "")).lower()
            if any(x.lower() in val for x in c["contains"]):
                return True, ""
            return False, "wrong argument: " + val
        return False, "no call to " + c["name"]
    if kind == "no_tool":
        if calls:
            return False, "called a tool when none was needed"
        return (True, "") if any(x in low for x in c["contains"]) else (False, "wrong answer")
    return False, "unknown check"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="http://127.0.0.1:8080")
    ap.add_argument("--label", required=True)
    ap.add_argument("--timeout", type=int, default=600)
    ap.add_argument("--key-env", default="", help="name of an environment variable holding an API key, if the address needs one")
    a = ap.parse_args()
    key = os.environ.get(a.key_env, "") if a.key_env else ""
    tasks = json.load(open(os.path.join(HERE, "tasks.json"), encoding="utf-8"))
    rows = []
    for t in tasks:
        try:
            data, secs = call(a.base, t["prompt"], t.get("tools"), a.timeout, key)
            msg = data["choices"][0]["message"]
            ok, why = check(t, msg)
            out_tokens = (data.get("usage") or {}).get("completion_tokens", 0)
            row = {"id": t["id"], "group": t["group"], "lang": t["lang"], "pass": ok, "why": why,
                   "seconds": round(secs, 1), "tokens": out_tokens,
                   "tokens_per_second": round(out_tokens / secs, 1) if secs > 0 else 0,
                   "answer": msg.get("content"), "tool_calls": msg.get("tool_calls")}
        except Exception as e:  # a failed request is a failed task, recorded as such
            row = {"id": t["id"], "group": t["group"], "lang": t["lang"], "pass": False, "why": "request failed: %s" % e,
                   "seconds": 0, "tokens": 0, "tokens_per_second": 0, "answer": None, "tool_calls": None}
        rows.append(row)
        print("%-4s %-16s %-9s %6.1fs  %s" % ("PASS" if row["pass"] else "FAIL", row["id"], row["lang"], row["seconds"], row["why"]), flush=True)
    os.makedirs(os.path.join(HERE, "..", "results"), exist_ok=True)
    out = os.path.join(HERE, "..", "results", a.label + ".json")
    json.dump(rows, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("\nBy language:")
    for lang in ("en", "ur", "roman-ur"):
        sub = [r for r in rows if r["lang"] == lang]
        print("  %-9s %d of %d passed" % (lang, sum(r["pass"] for r in sub), len(sub)))
    print("By group:")
    for g in sorted({r["group"] for r in rows}):
        sub = [r for r in rows if r["group"] == g]
        print("  %-10s %d of %d passed" % (g, sum(r["pass"] for r in sub), len(sub)))
    speeds = [r["tokens_per_second"] for r in rows if r["tokens_per_second"]]
    if speeds:
        print("Median speed: %.1f tokens per second" % sorted(speeds)[len(speeds) // 2])
    print("Total: %d of %d passed. Answers saved to %s" % (sum(r["pass"] for r in rows), len(rows), os.path.normpath(out)))


if __name__ == "__main__":
    main()
