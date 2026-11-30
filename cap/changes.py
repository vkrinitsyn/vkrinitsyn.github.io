#!/usr/bin/env python3
# Keep cap/changes.md current - the record dbinvent.com/book/ follows (changes.md says how).
#
#   python3 cap/changes.py           the commit being made: each chapter, part page or front page it
#                                    stages gets a line under today's date in changes.md, which is
#                                    staged with it (the pre-commit hook, .githooks/pre-commit)
#   python3 cap/changes.py --check   the same, written nowhere: what it would add; status 1 if anything
#
# A line names the edition and the page: "- en 1.14 The write path, statement by statement"; more than
# MANY pages of one part in one commit are one line for the part ("- en: Part 2, 21 chapters and the
# part page"). A page already named under today's date is not named again; a status file (NN_status.md)
# and a working document (PLAN.md, VERIFY.md, ...) are not book content and are not named at all.

import datetime
import os
import re
import subprocess
import sys

if hasattr(sys.stdout, "reconfigure"):       # Russian titles on a cp1252 console
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(ROOT)
CHANGES = os.path.join(ROOT, "changes.md")
MANY = 5
PAGE_RE = re.compile(r"^cap/(?:(ru)/)?(?:(p(\d+))/(00-part|\d\d-[^/]+)\.md|README\.md)$")


def staged():
    # -z: every path as it is, a non-ASCII one too (not quoted, as git prints it otherwise)
    out = subprocess.run(["git", "-C", REPO, "diff", "--cached", "--name-only", "-z", "--diff-filter=ACMR"],
                         capture_output=True, text=True, check=True,
                         encoding="utf-8", errors="replace").stdout
    return [p for p in out.split("\0") if p]


def title_of(path):
    """the page's title, from its front matter (as in the git index: the version being committed)"""
    text = subprocess.run(["git", "-C", REPO, "show", f":{path}"], capture_output=True, text=True,
                          encoding="utf-8", errors="replace").stdout
    m = re.search(r'^title:\s*(.*?)\s*$', text.split("\n---", 1)[0], re.M)
    if not m:
        return os.path.basename(path)
    t = m.group(1)
    # a YAML string's quotes, double or single, are not part of the title (build.mjs splitFront alike)
    return t[1:-1] if len(t) > 1 and t[0] == t[-1] and t[0] in "\"'" else t


def line_for(path):
    m = PAGE_RE.match(path)
    if not m:
        return None
    ed = m.group(1) or "en"
    part, name = m.group(3), m.group(4)
    if part is None:
        return f"- {ed}: the front page"
    if name == "00-part":
        return f"- {ed}: Part {part}, the part page"
    return f"- {ed} {part}.{name[:2]} {title_of(path)}"


def group_of(path):
    """(edition, part) of a book page - the front page's part is 0 - or None"""
    m = PAGE_RE.match(path)
    return (m.group(1) or "en", int(m.group(3) or 0)) if m else None


def lines_for(paths):
    """the lines for these paths, a part with more than MANY of them as one line"""
    groups = {}
    for p in paths:
        g = group_of(p)
        if g:
            groups.setdefault(g, []).append(p)
    out = []
    for (ed, part), ps in groups.items():
        if part and len(ps) > MANY:
            chapters = sum(1 for p in ps if not p.endswith("/00-part.md"))
            page = " and the part page" if len(ps) > chapters else ""
            out.append(f"- {ed}: Part {part}, {chapters} chapters{page}")
        else:
            out.extend(l for l in (line_for(p) for p in ps) if l and l not in out)
    return out


def add(text, lines, day):
    """`lines` under `## <day>`, the newest section first after "## On the site"; those already there kept once"""
    head = f"## {day}"
    if not text.endswith("\n"):
        text += "\n"
    if head not in text.splitlines():
        m = re.search(r"^## On the site\s*\n.*?(?=^## |\Z)", text, re.M | re.S)
        at = m.end() if m else len(text)
        block = f"{head}\n\n" + "".join(f"{l}\n" for l in lines) + "\n"
        return text[:at].rstrip("\n") + "\n\n" + block + text[at:].lstrip("\n"), lines
    start = text.index(head + "\n")
    nxt = re.search(r"^## ", text[start + len(head):], re.M)
    end = start + len(head) + (nxt.start() if nxt else len(text) - start - len(head))
    section = text[start:end]
    new = [l for l in lines if l not in section.splitlines()]
    if not new:
        return text, []
    section = section.rstrip("\n") + "\n" + "".join(f"{l}\n" for l in new) + "\n"
    return text[:start] + section + text[end:].lstrip("\n"), new


def main(argv):
    check = "--check" in argv
    lines = lines_for(staged())
    if not lines:
        return 0
    text = open(CHANGES, encoding="utf-8").read()
    day = datetime.date.today().isoformat()
    text, new = add(text, lines, day)
    if not new:
        return 0
    if check:
        print("cap/changes.md would get:\n" + "\n".join(new))
        return 1
    with open(CHANGES, "w", encoding="utf-8") as f:
        f.write(text)
    subprocess.run(["git", "-C", REPO, "add", "cap/changes.md"], check=True)
    print(f"cap/changes.md: {len(new)} line(s) under {day}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
