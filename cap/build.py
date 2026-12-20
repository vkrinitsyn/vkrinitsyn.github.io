#!/usr/bin/env python3
# Build the book, both editions. Driven by build.sh, which documents the CLI.
#
#   cap/pN/NN-slug.md  chapter source - the only place any prose lives
#   cap/partN.md       the part's INDEX: a list of links to its chapters
#   cap/book.md        the book's INDEX: a list of links to its parts
#
# Markdown read chapter by chapter, in git, is the only form this book takes:
# nothing is joined, there is no single-page build and no site. So the two
# generated files are indexes that carry no prose at all - book.md lists the
# parts, partN.md lists that part's chapters - and every generated link is a
# RELATIVE PATH TO A .md FILE, which is the only link form that works in a git
# view and in an editor. A host-absolute permalink is dead there.
#
# Every chapter and part page carries a generated navigation trailer between
# <!-- nav --> markers: previous, up, next. Fencing it by markers is what lets
# the build refresh it in place and lets --check notice when it is stale.

import glob
import io
import os
import re
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
NAV_OPEN, NAV_CLOSE = "<!-- nav -->", "<!-- /nav -->"

# A Latin letter directly against a Cyrillic one, with no separator between
# them, is always a typo: a look-alike key struck instead of its Cyrillic twin
# ("главa" for "глава"). It is invisible when proof-reading and it
# breaks search, sorting and hyphenation. A hyphen or slash between the two
# scripts is ordinary Russian technical style ("Python-функции", "tps/ТФЛОП")
# and is not flagged.
CODE_FENCE_RE = re.compile(r"```.*?```", re.S)
CODE_SPAN_RE = re.compile(r"`[^`\n]*`")
SCRIPT_MIX_RE = re.compile(r"[Ѐ-ӿ][A-Za-z]|[A-Za-z][Ѐ-ӿ]")
# Calqued copula, unambiguous forms only: "не есть" is never right, and "суть"
# is a copula except as the noun ("по сути", "суть дела"). PLAN.md R8.
COPULA_RE = re.compile(
    r"(?<![а-яёА-ЯЁ])не\s+есть(?![а-яёА-ЯЁ])"
    r"|(?<![а-яёА-ЯЁ])суть(?!\s+(?:дела|вопроса|задачи))(?![а-яёА-ЯЁ])")
NAV_RE = re.compile(r"\n*" + NAV_OPEN + r".*?" + NAV_CLOSE + r"[ \t]*\n?", re.S)

# Bare "есть" cannot be machine-judged: as a copula it is a calque ("это место
# есть база данных"), but existence and possession need the verb ("у узла есть
# часы"). "--est" sorts every occurrence into the uses that are certainly
# Russian and leaves the rest to the eye. The discriminators, most reliable
# first: a following preposition or punctuation (a copula precedes neither), a
# following numeral (existential quantification), a clause-initial position,
# "у/в/на X есть", and the fixed idioms. PLAN.md R8.
EST_RE = re.compile(r"(?<![а-яёА-ЯЁ])есть(?![а-яёА-ЯЁ])")
EST_OK = [
    ("то есть", r"(?<![а-яёА-ЯЁ])то\s*$", None),
    ("и есть", r"(?<![а-яёА-ЯЁ])и\s*$", None),
    ("есть ли", None, r"^\s+ли(?![а-яёА-ЯЁ])"),
    ("есть что", None, r"^\s+что(?![а-яёА-ЯЁ])"),
    ("как он есть", r"(?<![а-яёА-ЯЁ])как(?:\s+(?:он|она|оно|они))?\s*$", None),
    ("то, что есть", r"(?<![а-яёА-ЯЁ])[Тт]о,\s+что\s*$", None),
    ("у X есть", r"(?<![а-яёА-ЯЁ])[Уу]\s+(?:\S+\s+){1,4}$", None),
    ("в/на X есть", r"(?<![а-яёА-ЯЁ])(?:[Вв]о?|[Нн]а)\s+\S+\s+$", None),
    ("clause-initial",
     r"(?:^|[,;:(«]|[-–—]|(?<![а-яёА-ЯЁ])(?:[Ее]сли|[Гг]де|[Кк]огда"
     r"|[Пп]ока|[Зз]начит|[Ии]так|[Тт]еперь|[Зз]десь|[Тт]ам|[Тт]огда|или"
     r"|либо|[Пп]отому\s+что|[Тт]ак\s+как|[Пп]оскольку))\s*$", None),
    ("+ preposition", None,
     r"^\s+(?:в|во|на|у|с|со|из|под|за|к|ко|по|о|об|при|для|между|внутри"
     r"|через|против)(?![а-яёА-ЯЁ])"),
    ("+ punctuation", None, r"^\s*[.,;:!?)»|]"),
    ("+ numeral", None,
     r"^\s+(?:один|одна|одно|одни|два|две|три|четыре|пять|шесть|семь|восемь"
     r"|девять|десять)(?![а-яёА-ЯЁ])"),
]
EST_OK = [(k, re.compile(b) if b else None, re.compile(a) if a else None)
          for k, b, a in EST_OK]


def est_audit(lang):
    """Every bare "есть" in one edition, sorted by the use it looks like."""
    try:  # the lines printed are Cyrillic; a cp1252 console dies on them
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    groups, judged = {}, []
    root = os.path.join(ROOT, L[lang]["root"])
    for dirpath, dirnames, names in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in ("img", "ex", ".git")]
        if lang == "en" and os.path.basename(dirpath) == "ru":
            dirnames[:] = []
            continue
        for name in sorted(names):
            if not name.endswith(".md") or name == "book.md":
                continue
            path = os.path.join(dirpath, name)
            rel = os.path.relpath(path, ROOT).replace("\\", "/")
            text = read(path)
            for m in EST_RE.finditer(text):
                before, after = text[:m.start()], text[m.end():]
                flat_b = re.sub(r"\s+", " ", before[-70:])
                flat_a = re.sub(r"\s+", " ", after[:70])
                kind = None
                for k, b_re, a_re in EST_OK:
                    if ((b_re is not None and b_re.search(flat_b))
                            or (a_re is not None and a_re.match(flat_a))):
                        kind = k
                        break
                if kind:
                    groups[kind] = groups.get(kind, 0) + 1
                else:
                    judged.append("%s:%d | ...%s [ЕСТЬ] %s..."
                                  % (rel, before.count("\n") + 1,
                                     flat_b[-55:].strip(), flat_a[:45].strip()))
    for k in sorted(groups, key=lambda x: -groups[x]):
        sys.stdout.write("  %-16s %d\n" % (k, groups[k]))
    sys.stdout.write("  %-16s %d\n" % ("TO JUDGE", len(judged)))
    for line in judged:
        sys.stdout.write("    " + line + "\n")
    return len(judged)


L = {
    "en": {
        "root": ".", "author": "Vladimir Krinitsyn",
        "contents": "Contents", "chapter": "Chapter",
        "up": "up:", "part": "Part", "front": "Front page",
        "bookpage": "the book index", "other": "Русский",
        "chapter_n": ("chapter", "chapters"),
        "annotation": "the part page and its annotation",
        "cols": ["Text", "Examples", "Figures", "Sources", "RU"],
        "full": "full", "stub": "stub", "yes": "yes", "no": "no",
        "exlegend": "Examples: written / tested / total. Tested is run "
                    "against the thing it is about - a check that runs in "
                    "CI, or a run on a real cluster. An example written for "
                    "a lab nobody has is written and not tested. Figures: "
                    "drawn / total.",
    },
    "ru": {
        "root": "ru", "author": "Владимир Криницын",
        "contents": "Содержание", "chapter": "Глава",
        "up": "вверх:", "part": "Часть", "front": "Титул",
        "bookpage": "указатель книги", "other": "English",
        "chapter_n": ("глава", "главы", "глав"),
        "annotation": "страница части и её аннотация",
        "cols": ["Текст", "Примеры", "Рисунки", "Источники", "EN"],
        "full": "готово", "stub": "набросок", "yes": "да", "no": "нет",
        "exlegend": "Примеры: написано / проверено / всего. Проверено - "
                    "запускалось на том, о чём пример: проверка в CI или "
                    "запуск на реальном кластере. Пример, написанный для "
                    "стенда, которого ни у кого нет, написан, но не "
                    "проверен. Рисунки: нарисовано / всего.",
    },
}


def read(path):
    return io.open(path, encoding="utf-8").read()


# The example classes of ex/README.md, and which of them mean the example has
# actually been RUN against the thing it is about. Verified comes from a check
# that runs in CI; Reproduced was run against a real cluster. Simulated ran
# too, and ex/README.md is explicit about what that is worth - it "models a
# mechanism rather than exercising the product, so it is evidence about an
# argument and never about the code" - so it counts as written and not as
# tested. Illustrative was not run at all and shows no output.
EX_TESTED = ("verified", "reproduced")
EX_CLASS_RE = re.compile(r"^\*\*Class:\s*([A-Za-z]+)", re.M)


def ex_class(rel):
    """An example directory's declared class, lower case, or None when the
    directory has no README or its README declares nothing."""
    p = os.path.join(ROOT, rel, "README.md")
    if not os.path.isfile(p):
        return None
    m = EX_CLASS_RE.search(read(p))
    return m.group(1).lower() if m else None


def ex_tested(rel):
    return ex_class(rel) in EX_TESTED


def write_if_changed(path, text):
    try:
        if read(path) == text:
            return False
    except OSError:
        pass
    d = os.path.dirname(path)
    if d:
        os.makedirs(d, exist_ok=True)
    io.open(path, "w", encoding="utf-8", newline="\n").write(text)
    return True


def split_fm(text):
    m = re.match(r"---\r?\n(.*?)\r?\n---\r?\n?", text, re.S)
    if not m:
        return {}, text
    fm = {}
    for line in m.group(1).split("\n"):
        if ":" in line:
            k, v = line.split(":", 1)
            fm[k.strip()] = v.strip().strip('"')
    return fm, text[m.end():]


class Page(object):
    def __init__(self, path, lang):
        self.path = path
        self.lang = lang
        self.text = read(path)
        self.fm, self.body = split_fm(self.text)
        self.kind = self.fm.get("kind", "")
        self.part = self.fm.get("part", "")
        self.chapter = self.fm.get("chapter", "")
        self.url = self.fm.get("permalink", "")
        # the link target: a path relative to cap/, forward slashes, which
        # link_to() turns into a relative link from any other file
        self.rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        self.title = self.fm.get("title", "")
        self.short = self.fm.get("short_title", self.title)
        h1 = re.search(r"^# (.+)$", self.body, re.M)
        self.h1 = h1.group(1).strip() if h1 else ""

    # body with the generated nav trailer removed
    def clean_body(self):
        return NAV_RE.sub("\n", self.body).strip() + "\n"

    def num(self):
        if self.kind == "chapter":
            return "%s.%s" % (self.part, self.chapter)
        return ""

    # ---- production state, derived from the files and never hand-set ----
    #
    # The part index used to print a `status:` tag from the front matter. It
    # said `mixed` on 29 of part 1's 30 chapters, because almost every chapter
    # makes claims of more than one evidence class - so the column carried one
    # value and informed nobody. The evidence tags live in `NN_status.md` now
    # (not book content), and what an index can usefully say is how far each
    # chapter has got, which is a question the tree answers by itself.

    def ex_refs(self):
        return sorted(set(re.findall(r"ex/p\d/[A-Za-z0-9_.-]+/", self.body)))

    def img_refs(self):
        return sorted(set(re.findall(r"img/[A-Za-z0-9_.-]+\.svg", self.body)))

    def written(self):
        """Has step 2 reached this chapter? Stubs run under 2 K characters and
        written chapters over 15 K, so the threshold sits between two clusters
        rather than inside either."""
        return len(self.clean_body()) >= 6000

    def has_sources(self):
        want = "## Sources" if self.lang == "en" else "## Источники"
        m = re.search(re.escape(want) + r"\s*\n(.*?)(?=\n## |\Z)",
                      self.body, re.S)
        return bool(m and m.group(1).strip())

    def counterpart(self):
        """The same chapter in the other edition. The two editions share
        filenames, so this is the standing instruction to keep them in step,
        enforced by a column."""
        base = os.path.basename(self.path)
        part = os.path.basename(os.path.dirname(self.path))
        if self.lang == "en":
            return os.path.join(ROOT, "ru", part, base)
        return os.path.join(ROOT, part, base)

    def status_file(self):
        """`pN/NN_status.md` - the evidence table, beside the chapter and
        linked from nowhere."""
        return os.path.join(os.path.dirname(self.path),
                            "%s_status.md" % os.path.basename(self.path)[:2])

    def nav_label(self):
        d = L[self.lang]
        if self.kind == "front":
            return "Solving CAP"
        if self.kind == "part":
            return "%s %s" % (d["part"], self.part)
        return "%s %s" % (self.num(), self.title)


def pages(lang):
    root = os.path.join(ROOT, L[lang]["root"])
    out = []
    front = os.path.join(root, "README.md")
    if os.path.exists(front):
        out.append(Page(front, lang))
    for n in range(1, 10):
        d = os.path.join(root, "p%d" % n)
        pp = os.path.join(d, "00-part.md")
        if os.path.exists(pp):
            out.append(Page(pp, lang))
        for f in sorted(glob.glob(os.path.join(d, "[0-9][0-9]-*.md"))):
            if os.path.basename(f) != "00-part.md":
                out.append(Page(f, lang))
    return out


def up_of(chain, i):
    p = chain[i]
    if p.kind == "chapter":
        for q in chain:
            if q.kind == "part" and q.part == p.part:
                return q
    if p.kind == "part":
        for q in chain:
            if q.kind == "front":
                return q
    return None


def nav_block(chain, i):
    d = L[chain[i].lang]
    bits = []
    up = up_of(chain, i)
    # on the first page of a part, previous and up are the same link - print it
    # once, as up, rather than twice side by side
    here = chain[i].rel
    if i > 0 and (up is None or chain[i - 1].rel != up.rel):
        q = chain[i - 1]
        bits.append("[&larr; %s](%s)" % (q.nav_label(), link_to(here, q.rel)))
    if up is not None:
        bits.append("[%s %s](%s)"
                    % (d["up"], up.nav_label(), link_to(here, up.rel)))
    if i < len(chain) - 1:
        q = chain[i + 1]
        bits.append("[%s &rarr;](%s)"
                    % (q.nav_label(), link_to(here, q.rel)))
    if not bits:
        return ""
    return "%s\n*%s*\n%s\n" % (NAV_OPEN, " &middot; ".join(bits), NAV_CLOSE)


def with_nav(page, block):
    """The page's text with its nav trailer replaced by block."""
    t = NAV_RE.sub("\n", page.text).rstrip() + "\n"
    if block:
        t += "\n" + block
    return t


def link_to(src, dst):
    """A relative link from one file to another, both named relative to cap/.

    The book is read as markdown in git, so this is the only link form it
    uses: `20-next-chapter.md` between siblings, `../README.md` out of a part
    directory, `p1/01-first.md` down from an index. An absolute path would
    need a host, and there is not going to be one.
    """
    d = os.path.dirname(src)
    r = os.path.relpath(dst, d) if d else dst
    return r.replace(os.sep, "/")


def in_edition(lang, leaf):
    """A file at the top of this edition, named relative to cap/."""
    r = L[lang]["root"]
    return leaf if r == "." else "%s/%s" % (r, leaf)


def other_edition(lang, leaf):
    """The same file in the other language, named relative to cap/."""
    return in_edition("ru" if lang == "en" else "en", leaf)


def counted(lang, k):
    """`30 chapters`, `21 глава`, `19 глав` - the count and its own word."""
    w = L[lang]["chapter_n"]
    if len(w) == 2:
        return "%d %s" % (k, w[0] if k == 1 else w[1])
    tens, ones = k % 100, k % 10
    if 11 <= tens <= 14:
        return "%d %s" % (k, w[2])
    if ones == 1:
        return "%d %s" % (k, w[0])
    if ones in (2, 3, 4):
        return "%d %s" % (k, w[1])
    return "%d %s" % (k, w[2])


def ratio(refs, exists):
    """`4/4`, `0/8`, or `-` when the chapter references none."""
    if not refs:
        return "-"
    return "%d/%d" % (sum(1 for r in refs if exists(r)), len(refs))


def ratio3(refs, exists, tested):
    """`4/0/4` - written, tested, referenced - or `-` for a chapter that
    references none.

    Two numbers were not enough for the Examples column. A directory exists
    as soon as somebody writes it, and whether it has been RUN is a separate
    fact that only the directory can report, through the class on the first
    line of its README. An example written against a lab nobody has is honest
    work and is not evidence, and a column that cannot tell those apart reads
    as though the step were finished.
    """
    if not refs:
        return "-"
    written = [r for r in refs if exists(r)]
    return "%d/%d/%d" % (len(written),
                         sum(1 for r in written if tested(r)),
                         len(refs))


def contents_table(lang, chapters, src):
    d = L[lang]
    cols = d["cols"]
    rows = ["| | %s | %s |" % (d["chapter"], " | ".join(cols)),
            "|---|---|" + "---|" * len(cols)]
    for c in chapters:
        cells = [
            d["full"] if c.written() else d["stub"],
            ratio3(c.ex_refs(),
                   lambda r: os.path.isdir(os.path.join(ROOT, r)),
                   ex_tested),
            ratio(c.img_refs(),
                  lambda r: os.path.exists(os.path.join(ROOT, r))),
            d["yes"] if c.has_sources() else d["no"],
            d["yes"] if os.path.exists(c.counterpart()) else d["no"],
        ]
        rows.append("| %s | [%s](%s) | %s |"
                    % (c.num(), c.title, link_to(src, c.rel),
                       " | ".join(cells)))
    return "\n".join(rows) + "\n"


def build_part_index(lang, n, part_page, chapters):
    """The part's index: a list of links to its chapters, and no prose.

    Not even the part annotation, which stays on the part page where it was
    written - this file exists to be navigated through, and a second copy of
    a sentence is a second thing to keep correct.
    """
    d = L[lang]
    title = part_page.fm.get("onepage_title") or "%s %s" % (d["part"], n)
    src = in_edition(lang, "part%d.md" % n)
    nav = "*[%s](%s) &middot; [%s](%s) &middot; [%s](%s)*" % (
        d["annotation"], link_to(src, part_page.rel),
        d["bookpage"], link_to(src, in_edition(lang, "book.md")),
        d["other"], link_to(src, other_edition(lang, "part%d.md" % n)))
    out = ["# %s" % (part_page.h1 or title), "", nav, ""]
    if chapters:
        out += ["## %s" % d["contents"], "",
                contents_table(lang, chapters, src).rstrip(), "",
                "*%s*" % d["exlegend"], ""]
    return "\n".join(out) + "\n"


def build_book(lang, chain):
    """The book's index: a list of links to its parts, and nothing else.

    Nothing is joined here. Markdown read chapter by chapter in git is the
    only form the book takes, so this file is the top of the link tree -
    book.md lists the parts, partN.md lists that part's chapters, and a
    chapter links to its neighbours and up to its part.
    """
    d = L[lang]
    src = in_edition(lang, "book.md")
    front = next((q for q in chain if q.kind == "front"), None)
    bits = []
    if front is not None:
        bits.append("[%s](%s)" % (d["front"], link_to(src, front.rel)))
    bits.append("[%s](%s)" % (d["other"],
                              link_to(src, other_edition(lang, "book.md"))))
    out = ["# Solving CAP", "", "*%s*" % " &middot; ".join(bits), "",
           "## %s" % d["contents"], ""]
    for q in chain:
        if q.kind != "part":
            continue
        k = sum(1 for r in chain
                if r.kind == "chapter" and r.part == q.part)
        out.append("- **[%s](%s)** - %s"
                   % (q.h1 or q.title,
                      link_to(src, in_edition(lang, "part%s.md" % q.part)),
                      counted(lang, k)))
    return "\n".join(out) + "\n"


# ---------------------------------------------------------------- checks

# A path into a repository that is not public, or a link to one: the book and this repository are
# public, so --check refuses either anywhere under cap/. Repository-prefixed only (`ytserv/src/...`),
# as a bare file name names no repository. More names: BOOK_PRIVATE_REPOS, space-separated.
PRIVATE_REPOS = ["yt-cluster", "ytserv", "ytctl", "ytproxy", "ytcluster_ui"]
PRIVATE_SCAN = (".md", ".py", ".sh", ".sql", ".yml", ".yaml", ".txt")


def private_re(extra=None):
    names = PRIVATE_REPOS + (extra if extra is not None else os.environ.get("BOOK_PRIVATE_REPOS", "").split())
    alt = "|".join(re.escape(n) for n in names)
    return re.compile(r"(?<![A-Za-z0-9_.@/-])(?:%s)/[^\s`'\"),;\]]*"
                      r"|github\.com/[A-Za-z0-9_.-]+/(?:%s)(?![A-Za-z0-9_.-])" % (alt, alt), re.I)


def private_paths(text, rx=None):
    """(line number, the path) of each private repository's path or link in text"""
    rx = rx or private_re()
    return [(n, m.group(0)) for n, line in enumerate(text.split("\n"), 1) for m in rx.finditer(line)]


class Checker(object):
    def __init__(self):
        self.problems = 0
        self.pending = 0
        self.ex_pending = 0
        self.stale = 0
        self.img_seen = set()
        self.ex_seen = set()
        # A set rather than a counter: every example is referenced from both
        # editions, so a tally would report each one twice.
        self.ex_untested = set()

    def note(self, msg):
        print("  ! %s" % msg)
        self.problems += 1

    def soon(self, msg):
        print("  . %s" % msg)
        self.pending += 1

    def ex_soon(self, msg):
        print("  . %s" % msg)
        self.ex_pending += 1

    def orphans(self):
        """Files in img/ and ex/ that no chapter references (PLAN.md §7)."""
        img = os.path.join(ROOT, "img")
        if os.path.isdir(img):
            for f in sorted(os.listdir(img)):
                if f.endswith(".svg") and ("img/" + f) not in self.img_seen:
                    self.note("img/%s: drawn but referenced by no chapter" % f)
        ex = os.path.join(ROOT, "ex")
        if os.path.isdir(ex):
            for part in sorted(os.listdir(ex)):
                pdir = os.path.join(ex, part)
                if not os.path.isdir(pdir):
                    continue
                for d in sorted(os.listdir(pdir)):
                    here = os.path.join(pdir, d)
                    if not os.path.isdir(here):
                        continue
                    rel = "ex/%s/%s/" % (part, d)
                    if rel not in self.ex_seen:
                        self.note("%s: built but referenced by no chapter" % rel)
                    if not os.path.exists(os.path.join(here, "README.md")):
                        self.note("%s: no README.md - step 3 requires one, "
                                  "saying how it was run and on what" % rel)

    def private(self):
        """No file under cap/ names a private repository's path or links to one"""
        rx = private_re()
        for d, dirs, files in os.walk(ROOT):
            dirs[:] = sorted(x for x in dirs if not x.startswith((".", "__")))
            for f in sorted(files):
                if not f.endswith(PRIVATE_SCAN):
                    continue
                path = os.path.join(d, f)
                rel = os.path.relpath(path, ROOT).replace("\\", "/")
                if rel in ("build.py", "test_build.py"):
                    continue  # the rule's own names
                for n, hit in private_paths(read(path), rx):
                    self.note("%s:%d: a private repository's path - %s" % (rel, n, hit))

    def chapter(self, c, lang):
        rel = os.path.relpath(c.path, ROOT).replace("\\", "/")
        if "layout" not in c.fm:
            self.note("%s: no front matter" % rel)
        if not c.h1:
            self.note("%s: no H1" % rel)
        want = "## Sources" if lang == "en" else "## Источники"
        if want not in c.body:
            self.note("%s: no %s section" % (rel, want[3:]))
        # The evidence table is not book content: it lives beside the
        # chapter in `NN_status.md`, it is linked from nowhere, and the
        # chapter must not have grown one back.
        if not os.path.exists(c.status_file()):
            self.note("%s: no %s" % (rel, os.path.relpath(
                c.status_file(), ROOT).replace("\\", "/")))
        for h in ("## Status", "## Состояние", "## Статус"):
            if re.search(r"(?m)^" + re.escape(h) + r"\s*$", c.body):
                self.note("%s: %s section in the chapter - it belongs in "
                          "%s" % (rel, h[3:], os.path.basename(
                              c.status_file())))
        if re.search(r"\d\d_status(\.md)?", c.body):
            self.note("%s: links to its status file - the chapter must not"
                      % rel)
        for img in sorted(set(re.findall(r"img/[A-Za-z0-9_.-]+\.svg", c.body))):
            self.img_seen.add(img)
            if not os.path.exists(os.path.join(ROOT, img)):
                self.soon("%s: figure not drawn yet, %s" % (rel, img))
        for ex in sorted(set(re.findall(r"ex/p\d/[A-Za-z0-9_.-]+/", c.body))):
            self.ex_seen.add(ex)
            if not os.path.isdir(os.path.join(ROOT, ex)):
                self.ex_soon("%s: example not built yet, %s" % (rel, ex))
            elif not ex_tested(ex):
                self.ex_untested.add(ex)
                if ex_class(ex) is None:
                    self.note("%s: example %s declares no Class on the first "
                              "line of its README - the index cannot tell "
                              "whether it was run" % (rel, ex))
        if lang == "ru":
            body = CODE_SPAN_RE.sub("", CODE_FENCE_RE.sub("", c.body))
            for m in SCRIPT_MIX_RE.finditer(body):
                line = body[:m.start()].count("\n") + 1
                word = re.search(r"\S*" + re.escape(m.group(0)) + r"\S*", body)
                self.note("%s: Latin letter inside a Russian word, near line %d: %s"
                          % (rel, line,
                             (word.group(0) if word else m.group(0))
                             .encode("ascii", "backslashreplace").decode()))
            # The calqued copula. Russian has no present-tense copula: "X есть Y"
            # and the plural "X суть Y" read as a translation. Only the two
            # unambiguous forms are flagged here - "не есть", which is never
            # right, and "суть" outside its noun uses. Bare "есть" is left to
            # the eye, because existence and possession need it (PLAN.md R8).
            for m in COPULA_RE.finditer(body):
                line = body[:m.start()].count("\n") + 1
                self.note("%s: calqued copula near line %d: %s - use the dash "
                          "forms, see PLAN.md R8"
                          % (rel, line,
                             " ".join(m.group(0).split())
                             .encode("ascii", "backslashreplace").decode()))
        base = os.path.basename(c.path)
        pdir = os.path.basename(os.path.dirname(c.path))
        if lang == "en":
            other = os.path.join(ROOT, "ru", pdir, base)
        else:
            other = os.path.join(ROOT, pdir, base)
        if not os.path.exists(other):
            self.note("%s: no counterpart at %s"
                      % (rel, os.path.relpath(other, ROOT).replace("\\", "/")))


# ---------------------------------------------------------------- main

def main(argv):
    check = est = False
    langs, parts = [], []
    for a in argv:
        if a == "--check":
            check = True
        elif a == "--est":
            est = True
        elif a == "--en":
            langs.append("en")
        elif a == "--ru":
            langs.append("ru")
        elif re.match(r"^[1-9]$", a):
            parts.append(int(a))
        else:
            sys.stderr.write("build.py: unknown argument '%s'\n" % a)
            return 2
    if not langs:
        langs = ["en", "ru"]
    if not parts:
        parts = [1, 2, 3, 4, 5]

    if est:
        # Advisory only: it never fails the build, because what is left after
        # the groups above has to be judged by a person.
        for lang in langs:
            if lang == "ru":
                sys.stdout.write("est audit (%s):\n" % lang)
                est_audit(lang)
        return 0

    ck = Checker()
    for lang in langs:
        chain = pages(lang)
        root = os.path.join(ROOT, L[lang]["root"])
        by_part = {}
        for p in chain:
            if p.kind == "chapter":
                by_part.setdefault(p.part, []).append(p)

        for n in parts:
            part_page = next((p for p in chain
                              if p.kind == "part" and p.part == str(n)), None)
            if part_page is None:
                print("[%s] part %s: no p%s/00-part.md, skipped" % (lang, n, n))
                continue
            chs = by_part.get(str(n), [])

            if check:
                print("[%s] part %s: %s chapter(s)" % (lang, n, len(chs)))
                for c in chs:
                    ck.chapter(c, lang)
                for p in [part_page] + chs:
                    i = chain.index(p)
                    if with_nav(p, nav_block(chain, i)) != p.text:
                        ck.stale += 1
                continue

            # the nav trailer is generated into the source pages
            for p in [part_page] + chs:
                i = chain.index(p)
                if write_if_changed(p.path, with_nav(p, nav_block(chain, i))):
                    p.text = read(p.path)
                    p.fm, p.body = split_fm(p.text)

            idx = build_part_index(lang, n, part_page, chs)
            write_if_changed(os.path.join(root, "part%d.md" % n), idx)
            chars = sum(len(c.clean_body()) for c in chs)
            print("[%s] part %s: %s chapter(s) -> part%s.md"
                  " (index, %s lines; the chapters are %s K chars)"
                  % (lang, n, len(chs), n, len(idx.split("\n")), chars // 1024))

        if not check:
            chain = pages(lang)          # re-read: trailers just changed
            book = build_book(lang, chain)
            write_if_changed(os.path.join(root, "book.md"), book)
            print("[%s] book.md (index of %s part(s), %s lines)"
                  % (lang, sum(1 for q in chain if q.kind == "part"),
                     len(book.rstrip().split("\n"))))

    if check:
        print("")
        ck.orphans()
        ck.private()
        if ck.ex_pending:
            print("%d example reference(s) pending (step 3)" % ck.ex_pending)
        if ck.ex_untested:
            print("%d example(s) written but not run - no Verified or "
                  "Reproduced output" % len(ck.ex_untested))
        if ck.pending:
            print("%d figure(s) pending (step 4)" % ck.pending)
        if ck.stale:
            print("%d nav trailer(s) out of date - run the build to refresh"
                  % ck.stale)
        if ck.problems:
            print("%d problem(s)" % ck.problems)
            return 1
        print("ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
