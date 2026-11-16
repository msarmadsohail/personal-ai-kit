"""Measure offline speech recognition on public test recordings, in Urdu and English.

    python tests/speech-bench.py --n 15

Recordings and their reference transcripts come from public test sets:
  Urdu     google/fleurs, config ur_pk, test split (read speech)
  English  hf-internal-testing/librispeech_asr_dummy, clean, validation split (read speech)

For every model file under speech/models/ it reports, per language:
  word error rate and character error rate (total errors over total reference length),
  how many times slower or faster than real time it ran,
and, for Urdu with automatic language detection, which language the model thought it heard and whether
any Hindi (Devanagari) script came out. Urdu and Hindi sound alike, so this is the check that matters.

Standard library only. Needs the speech program fetched by kit/get-kit.sh.
"""
import argparse, glob, json, os, re, subprocess, sys, time, unicodedata, urllib.parse, urllib.request, wave

KIT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT = os.path.join(KIT, "results", "speech")
API = "https://datasets-server.huggingface.co/rows?"
SETS = {
    "ur": dict(dataset="google/fleurs", config="ur_pk", split="test", text="transcription"),
    "en": dict(dataset="hf-internal-testing/librispeech_asr_dummy", config="clean", split="validation", text="text"),
}


def get(url, binary=False, timeout=90):
    req = urllib.request.Request(url, headers={"User-Agent": "speech-bench"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        data = r.read()
    return data if binary else json.loads(data.decode("utf-8"))


def fetch(lang, n):
    """Download n recordings and reference texts once; reuse them on later runs."""
    d = os.path.join(OUT, lang); os.makedirs(d, exist_ok=True)
    refs_path = os.path.join(d, "refs.json")
    if os.path.exists(refs_path):
        refs = json.load(open(refs_path, encoding="utf-8"))
        if len(refs) >= n:
            return refs[:n]
    s = SETS[lang]
    q = urllib.parse.urlencode(dict(dataset=s["dataset"], config=s["config"], split=s["split"], offset=0, length=n))
    rows = get(API + q)["rows"]
    refs = []
    for i, item in enumerate(rows):
        row = item["row"]
        raw = get(row["audio"][0]["src"], binary=True)
        path = os.path.join(d, "%03d%s" % (i, ".flac" if raw[:4] == b"fLaC" else ".wav"))
        open(path, "wb").write(to_pcm16(raw))
        refs.append({"file": path, "ref": row[s["text"]]})
    json.dump(refs, open(refs_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return refs


def to_pcm16(raw):
    """The Urdu test set is served as 32-bit float WAV. Rewrite that as plain 16-bit WAV, which every tool reads.
    Anything else (FLAC, or WAV that is already 16-bit) is returned unchanged."""
    import array, io, struct
    if raw[:4] != b"RIFF" or raw[8:12] != b"WAVE":
        return raw
    i, fmt, data = 12, None, None
    while i + 8 <= len(raw):
        cid, size = raw[i:i + 4], struct.unpack("<I", raw[i + 4:i + 8])[0]
        if cid == b"fmt ":
            fmt = struct.unpack("<HHIIHH", raw[i + 8:i + 24])
        elif cid == b"data":
            data = raw[i + 8:i + 8 + size]; break
        i += 8 + size + (size & 1)
    if not fmt or data is None or fmt[0] != 3 or fmt[5] != 32:
        return raw
    floats = array.array("f"); floats.frombytes(data[: len(data) // 4 * 4])
    ints = array.array("h", (max(-32768, min(32767, int(x * 32767.0))) for x in floats))
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(fmt[1]); w.setsampwidth(2); w.setframerate(fmt[2]); w.writeframes(ints.tobytes())
    return out.getvalue()


def seconds(path):
    try:
        if path.endswith(".flac"):
            b = open(path, "rb").read(64)
            if b[:4] != b"fLaC":
                return 0.0
            info = b[8:42]                                  # STREAMINFO block
            rate = (info[10] << 12) | (info[11] << 4) | (info[12] >> 4)
            total = ((info[13] & 0x0F) << 32) | int.from_bytes(info[14:18], "big")
            return total / float(rate) if rate else 0.0
        with wave.open(path, "rb") as w:
            return w.getnframes() / float(w.getframerate())
    except Exception:
        return 0.0


def norm(text, lang):
    text = unicodedata.normalize("NFC", text or "")
    text = "".join(c for c in text if unicodedata.category(c) not in ("Mn", "Cf"))      # diacritics, zero-width marks
    if lang == "ur":
        for a, b in (("ي", "ی"), ("ك", "ک"), ("ه", "ہ"), ("ۃ", "ہ"), ("أ", "ا"), ("إ", "ا"), ("ؤ", "و"), ("ئ", "ی"), ("ۓ", "ے")):
            text = text.replace(a, b)
    text = "".join(" " if unicodedata.category(c)[0] in ("P", "S") else c for c in text).lower()
    return " ".join(text.split())


def edits(a, b):
    """Levenshtein distance between two sequences."""
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x != y)))
        prev = cur
    return prev[-1]


def has_devanagari(text):
    return any(0x0900 <= ord(c) <= 0x097F for c in text)


def transcribe(cli, model, wav, lang, threads):
    prefix = os.path.splitext(wav)[0] + ".out"
    cmd = [cli, "-m", model, "-f", wav, "-l", lang, "-nt", "-t", str(threads), "-otxt", "-of", prefix]
    t0 = time.time()
    p = subprocess.run(cmd, capture_output=True, timeout=1800)
    took = time.time() - t0
    err = p.stderr.decode("utf-8", errors="replace")
    text = ""
    if os.path.exists(prefix + ".txt"):
        text = open(prefix + ".txt", encoding="utf-8", errors="replace").read().strip()
        os.remove(prefix + ".txt")
    m = re.search(r"auto-detected language:\s*(\w+)", err)
    return text, took, (m.group(1) if m else None), p.returncode


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=15, help="recordings per language")
    ap.add_argument("--auto", type=int, default=8, help="Urdu recordings also run with automatic language detection")
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--models", nargs="*", help="model file names under speech/models (default: all)")
    a = ap.parse_args()
    found = glob.glob(os.path.join(KIT, "speech", "**", "whisper-cli.exe"), recursive=True) + glob.glob(os.path.join(KIT, "speech", "**", "whisper-cli"), recursive=True)
    if not found:
        print("speech program not found: run  bash kit/get-kit.sh"); return 1
    cli = found[0]
    models = sorted(glob.glob(os.path.join(KIT, "speech", "models", "*.bin")))
    if a.models:
        models = [m for m in models if os.path.basename(m) in a.models]
    data = {}
    for lang in ("ur", "en"):
        try:
            data[lang] = fetch(lang, a.n)
            print("%s: %d recordings, %.0f s of audio" % (lang, len(data[lang]), sum(seconds(r["file"]) for r in data[lang])), flush=True)
        except Exception as e:
            print("%s: could not fetch test recordings (%s); skipped" % (lang, e), flush=True)
    summary = []
    for model in models:
        name = os.path.basename(model)
        for lang, refs in data.items():
            we = wn = ce = cn = 0; took = audio = 0.0; fails = 0; rows = []
            for r in refs:
                hyp, t, _, rc = transcribe(cli, model, r["file"], lang, a.threads)
                if rc != 0 or not hyp:
                    fails += 1
                ref_n, hyp_n = norm(r["ref"], lang), norm(hyp, lang)
                rw, hw = ref_n.split(), hyp_n.split()
                we += edits(rw, hw); wn += len(rw)
                ce += edits(ref_n.replace(" ", ""), hyp_n.replace(" ", "")); cn += len(ref_n.replace(" ", ""))
                took += t; audio += seconds(r["file"])
                rows.append({"file": os.path.basename(r["file"]), "ref": r["ref"], "hyp": hyp})
            res = {"model": name, "lang": lang, "recordings": len(refs), "failed": fails,
                   "wer": round(100.0 * we / max(wn, 1), 1), "cer": round(100.0 * ce / max(cn, 1), 1),
                   "ref_words": wn, "audio_s": round(audio), "wall_s": round(took),
                   "times_real_time": round(took / audio, 2) if audio else None}
            summary.append(res)
            json.dump(rows, open(os.path.join(OUT, "%s.%s.json" % (name, lang)), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
            print("%-30s %s  WER %5.1f%%  CER %5.1f%%  over %d words in %d recordings (%d failed)  %.2fx real time"
                  % (name, lang, res["wer"], res["cer"], wn, len(refs), fails, res["times_real_time"] or 0), flush=True)
        if "ur" in data and a.auto:
            seen = {}; deva = 0
            for r in data["ur"][: a.auto]:
                hyp, _, detected, _ = transcribe(cli, model, r["file"], "auto", a.threads)
                seen[detected or "unknown"] = seen.get(detected or "unknown", 0) + 1
                deva += has_devanagari(hyp)
            summary.append({"model": name, "lang": "ur-auto", "recordings": min(a.auto, len(data["ur"])), "detected": seen, "hindi_script_outputs": deva})
            print("%-30s Urdu with automatic detection, %d recordings: detected %s; Hindi-script outputs: %d"
                  % (name, min(a.auto, len(data["ur"])), seen, deva), flush=True)
    json.dump(summary, open(os.path.join(OUT, "summary.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("Saved to", os.path.join("results", "speech", "summary.json"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
