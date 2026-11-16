"""Save one fact to long-term memory, or look facts up. Plain text files, one fact per note.

    python kit/remember.py save "short title" "the fact, in one or two sentences"
    python kit/remember.py find "words to look for"
    python kit/remember.py list

The memory folder is the MEMORY_DIR environment variable, or ./memory next to the kit.
Saving a note whose title already exists updates that note instead of adding a second one.
Standard library only, so it works on any tier and any machine with Python.
"""
import datetime
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MEM = os.environ.get("MEMORY_DIR") or os.path.join(HERE, "..", "memory")
INDEX = os.path.join(MEM, "MEMORY.md")

# Things that must never be written to memory. Deliberately broad: a false refusal costs nothing.
SECRET = re.compile(r"(sk-[A-Za-z0-9_-]{16,}|ghp_[A-Za-z0-9]{20,}|github_pat_|hf_[A-Za-z0-9]{20,}|"
                    r"-----BEGIN [A-Z ]*PRIVATE KEY|password\s*[:=]|passwd\s*[:=]|api[_ -]?key\s*[:=])", re.I)


def slug(title):
    s = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")
    if len(s) >= 3:
        return s[:60]
    # A title with no Latin letters (Urdu script, for example) gets a stable name from its own text.
    import hashlib
    return "note-" + hashlib.sha1(title.encode("utf-8")).hexdigest()[:10]


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def save(title, fact):
    title, fact = title.strip(), fact.strip()
    if not title or not fact:
        print("NOT SAVED: give a short title and the fact."); return 2
    if SECRET.search(title) or SECRET.search(fact):
        print("NOT SAVED: this looks like a password, key or token, and those are never stored in memory."); return 1
    os.makedirs(MEM, exist_ok=True)
    if not os.path.exists(INDEX):
        with open(INDEX, "w", encoding="utf-8", newline="\n") as f:
            f.write("# Memory index\n\nOne line per note: `- [title](file.md) — what it is for`\n")
    name = slug(title) + ".md"
    path = os.path.join(MEM, name)
    today = datetime.date.today().isoformat()
    existed = os.path.exists(path)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("# %s\n\n%s\n\nSaved: %s\n" % (title, fact, today))
    hook = re.sub(r"\s+", " ", fact)[:110]
    line = "- [%s](%s) — %s" % (title, name, hook)
    lines = read(INDEX).rstrip("\n").split("\n")
    kept = [l for l in lines if "](%s)" % name not in l]
    kept.append(line)
    with open(INDEX, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(kept) + "\n")
    print("%s: %s" % ("UPDATED" if existed else "SAVED", name))
    return 0


def notes():
    if not os.path.isdir(MEM):
        return []
    return sorted(n for n in os.listdir(MEM) if n.endswith(".md") and n != "MEMORY.md")


def find(query):
    words = [w for w in re.split(r"\W+", query.lower()) if len(w) > 2]
    hits = []
    for n in notes():
        text = read(os.path.join(MEM, n))
        score = sum(text.lower().count(w) for w in words)
        if score:
            hits.append((score, n, text))
    if not hits:
        print("NOTHING FOUND for: %s. Notes in memory: %d." % (query, len(notes()))); return 1
    for score, n, text in sorted(hits, reverse=True)[:5]:
        print("== %s\n%s\n" % (n, text.strip()[:600]))
    return 0


def main():
    a = sys.argv[1:]
    if len(a) >= 3 and a[0] == "save":
        return save(a[1], " ".join(a[2:]))
    if len(a) >= 2 and a[0] == "find":
        return find(" ".join(a[1:]))
    if a[:1] == ["list"]:
        print(read(INDEX) if os.path.exists(INDEX) else "Memory is empty."); return 0
    print(__doc__); return 2


if __name__ == "__main__":
    sys.exit(main())
