# Same repeat detector, but each hit says which "## " section it sits in, so a
# body-to-caption echo can be told apart from a body-to-status-table one.
import io, re, sys, glob

sys.stdout.reconfigure(encoding="utf-8")

MIN = int(sys.argv[1])
PATTERNS = sys.argv[2:]

FENCE = re.compile(r"```.*?```", re.S)
FM = re.compile(r"\A---\n.*?\n---\n", re.S)
NAV = re.compile(r"<!--\s*nav.*?-->", re.S)
WORD = re.compile(r"[0-9A-Za-zА-Яа-яЁё][0-9A-Za-zА-Яа-яЁё*`'-]*")
HEAD = re.compile(r"^##+ (.+)$", re.M)

toks = []
for pat in PATTERNS:
    for path in sorted(glob.glob(pat, recursive=True)):
        if "book.md" in path:
            continue
        text = io.open(path, encoding="utf-8").read()
        text = FM.sub(lambda m: "\n" * m.group(0).count("\n"), text)
        text = NAV.sub(lambda m: "\n" * m.group(0).count("\n"), text)
        text = FENCE.sub(lambda m: "\n" * m.group(0).count("\n"), text)
        heads = [(m.start(), m.group(1)) for m in HEAD.finditer(text)]
        for m in WORD.finditer(text):
            sec = "(front)"
            for pos, name in heads:
                if pos < m.start():
                    sec = name
                else:
                    break
            toks.append((m.group(0).lower().strip("*`"), path,
                         text[:m.start()].count("\n") + 1, sec))

words = [t[0] for t in toks]
index = {}
for i in range(len(words) - MIN + 1):
    index.setdefault(tuple(words[i:i + MIN]), []).append(i)

hits = []
for key, pos in index.items():
    if len(pos) < 2:
        continue
    n = MIN
    while True:
        alive = [p for p in pos if p + n + 1 <= len(words)]
        grown = set(tuple(words[p:p + n + 1]) for p in alive)
        if len(grown) == 1 and len(alive) == len(pos):
            n += 1
        else:
            break
    hits.append((n, pos))

hits.sort(key=lambda h: -h[0])
covered = set()
for n, pos in hits:
    span = set()
    for p in pos:
        span |= set(range(p, p + n))
    if span <= covered:
        continue
    covered |= span
    if len(set(toks[p][1] for p in pos)) > 1:
        continue                      # cross-chapter: cross-references, sources
    print("\n== %d words x %d  %s"
          % (n, len(pos), toks[pos[0]][1].split("/")[-1][:34]))
    print("   " + " ".join(words[pos[0]:pos[0] + n])[:110])
    for p in pos:
        print("   line %-5d §%s" % (toks[p][2], toks[p][3][:60]))
