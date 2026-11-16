"""Keyless web search for the agent: prints the top results as short text.

    python kit/search.py "ngspice latest stable release"
    python kit/search.py --n 8 "query"

Standard library only. It reads DuckDuckGo's plain HTML results page, which needs no account or key.
That page can change or refuse automated requests at any time; when it does, this prints a clear
"no results" line so the caller knows the search failed rather than that nothing exists.
"""
import html
import re
import sys
import urllib.parse
import urllib.request

UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36"


def clean(fragment):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", "", fragment))).strip()


def real_url(href):
    href = html.unescape(href)
    if href.startswith("//"):
        href = "https:" + href
    target = urllib.parse.parse_qs(urllib.parse.urlparse(href).query).get("uddg")
    return target[0] if target else href


def search(query, n=5, timeout=20):
    url = "https://html.duckduckgo.com/html/?q=" + urllib.parse.quote_plus(query)
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept-Language": "en"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        page = r.read().decode("utf-8", errors="replace")
    results = []
    # Each result is an <a ... class="result__a" ... href="...">title</a>; attribute order varies.
    for m in re.finditer(r"<a\b([^>]*\bclass=\"[^\"]*\bresult__a\b[^\"]*\"[^>]*)>(.*?)</a>", page, flags=re.S):
        href = re.search(r"\bhref=\"([^\"]+)\"", m.group(1))
        if not href:
            continue
        tail = page[m.end(): m.end() + 3000]
        snip = re.search(r"class=\"[^\"]*\bresult__snippet\b[^\"]*\"[^>]*>(.*?)</a>", tail, flags=re.S)
        results.append((clean(m.group(2)), real_url(href.group(1)), clean(snip.group(1)) if snip else ""))
        if len(results) >= n:
            break
    return results


def main():
    args = sys.argv[1:]
    n = 5
    if len(args) >= 2 and args[0] == "--n":
        n = int(args[1]); args = args[2:]
    query = " ".join(args).strip()
    if not query:
        print("usage: python search.py [--n 5] \"query\""); return 2
    try:
        results = search(query, n)
    except Exception as e:  # network down, blocked, timeout: say so plainly
        print("SEARCH FAILED: %s" % e); return 1
    if not results:
        print("NO RESULTS: the search page returned nothing usable (it may be refusing automated requests)."); return 1
    for i, (title, url, snippet) in enumerate(results, 1):
        print("%d. %s\n   %s\n   %s" % (i, title[:120], url, snippet[:240]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
