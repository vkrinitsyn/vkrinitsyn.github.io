#!/usr/bin/env python3
# 10-plan-page - the plan page's grammar, ported and run.
#
# This is a port of five functions and one locale file, and of nothing else:
#
#   render()      sge/src/dbm_digest.rs   the title, the summary, the caveat line,
#                                         the ticket headings and their order
#   group()       sge/src/dbm_digest.rs   the tables, their script lines, the
#                                         `other` bucket
#   label()       sge/src/dbm_digest.rs   a source as its file, or as sge's
#                                         history table, with an after_each count
#   describe()    sge/src/dbm_digest.rs   one script's changes to one table
#   esc(), code() sge/src/dbm_digest.rs   Markdown marks in a name, a file name
#                                         in a backtick fence
#   ticket_key()  sge/src/dbm_digest.rs   PROJ-12 after PROJ-2
#   STR           sge/locales/digest.yml  the seven English strings
#
# It does NOT port the reading of SQL. Every Change below was handed to it, taken
# from the assertion in the sge test named beside it, so this program is evidence
# about how a page is assembled out of changes - headings, order, escaping, the
# bucket, the words - and never about how the changes were arrived at.
#
# It ends by comparing what it rendered with the strings sge's own tests assert,
# character for character. Where the two disagree, this port is wrong and is to
# be corrected against the crate.
#
#   python3 page.py
#
# No database, no arguments, nothing written.

import re

# ---------------------------------------------------------------------------
# sge/locales/digest.yml, the `en` line of each key
# ---------------------------------------------------------------------------
STR = {
    "title":      "sge plan: {target}",
    "summary":    "tables: {tables}, scripts: {files}",
    "counts":     "dml: rows counted in the database as it is now; N statements: "
                  "their rows not counted - on a table the plan creates, or a "
                  "statement that cannot be counted",
    "no_ticket":  "No ticket",
    "other":      "other",
    "not_parsed": "statements not read: {count}",
    "not_read":   "not read: {err}",
    "history":    "sge's history table",
}

OTHER = ""          # const OTHER: &str = "";
DML = ["insert", "update", "delete", "truncate", "merge"]


# ---------------------------------------------------------------------------
# esc / code
# ---------------------------------------------------------------------------
def esc(s):
    """text for md: its marks as text, an _ only where it could start or end
    emphasis."""
    c = list(s)
    out = []
    for i, ch in enumerate(c):
        def edge(j):
            return j is None or not j.isalnum()
        prev = None if i == 0 else c[i - 1]
        nxt = c[i + 1] if i + 1 < len(c) else None
        mark = ch in "\\*`|<>[]" or (ch == "_" and (edge(prev) or edge(nxt)))
        if mark:
            out.append("\\")
        out.append(ch)
    return "".join(out)


def code(s):
    """a file name as code: in a fence of more backticks than it holds."""
    longest = max((len(r) for r in re.findall(r"`+", s)), default=0)
    fence = "`" * (longest + 1)
    if longest > 0:
        return "{} {} {}".format(fence, s, fence)
    return "{}{}{}".format(fence, s, fence)


def ticket_key(t):
    """PROJ-12 after PROJ-2."""
    if "-" in t:
        p, n = t.rsplit("-", 1)
        try:
            return (p, int(n))
        except ValueError:
            return (p, 0)
    return (t, 0)


# ---------------------------------------------------------------------------
# the data render() is given
# ---------------------------------------------------------------------------
class Change:
    def __init__(self, ddl=(), inserts=0, updates=0, deletes=0, truncates=0,
                 uncounted=None):
        self.ddl = list(ddl)
        self.inserts = inserts
        self.updates = updates
        self.deletes = deletes
        self.truncates = truncates
        # Dml -> how many statements whose rows are not counted
        self.uncounted = dict(uncounted or {})

    def n(self, word):
        return {"insert": self.inserts, "update": self.updates,
                "delete": self.deletes, "truncate": self.truncates,
                "merge": 0}[word]


class Entry:
    def __init__(self, kind, version, file, tickets=(), changes=None,
                 unread=0, error=None, runs=1):
        self.kind = kind
        self.version = version
        self.file = file
        self.tickets = list(tickets)
        self.changes = dict(changes or {})
        self.unread = unread
        self.error = error
        self.runs = runs

    def has_any(self):
        return bool(self.changes) or self.unread > 0 or self.error is not None


# ---------------------------------------------------------------------------
# describe / label / group / render
# ---------------------------------------------------------------------------
def describe(c):
    """ddl and its columns; dml and its rows - none that is 0 - and the
    statements whose rows are not counted."""
    parts = []
    if c.ddl:
        parts.append("ddl " + esc("; ".join(c.ddl)))

    def statements(n):
        return "{} statement{}".format(n, "" if n == 1 else "s")

    dml = []
    for w in DML:
        n = c.n(w)
        s = c.uncounted.get(w, 0)
        if n == 0 and s == 0:
            continue
        if s == 0:
            dml.append("{} {}".format(w, n))
        elif n == 0:
            dml.append("{} {}".format(w, statements(s)))
        else:
            dml.append("{} {} + {}".format(w, n, statements(s)))
    if dml:
        parts.append("dml " + ", ".join(dml))
    return " | ".join(parts)


def label(e):
    """the source: its file - which carries its version, 1_2 for 1.2 - or sge's
    history table; an after_each script with the times it runs."""
    if e.kind == "B":
        l = STR["history"]
    elif (e.version == "" or e.version in e.file
          or e.version.replace(".", "_") in e.file):
        l = code(e.file)
    else:
        l = "{} {}".format(code(e.file), esc(e.version))
    if e.runs > 1:
        l += " ×{}".format(e.runs)
    return l


def group(entries):
    """the tables, other last: under each, its scripts' changes - and what was
    not read."""
    md = "\n"
    keys = sorted({k for e in entries for k in e.changes if k != OTHER})
    for k in keys:
        md += "- **{}**\n".format(esc(k))
        for e in entries:
            if k in e.changes:
                md += "  - {}: {}\n".format(label(e), describe(e.changes[k]))
    other = []
    for e in entries:
        parts = []
        if OTHER in e.changes:
            parts.append(describe(e.changes[OTHER]))
        if e.unread > 0:
            parts.append(STR["not_parsed"].format(count=e.unread))
        if e.error is not None:
            parts.append(esc(STR["not_read"].format(err=e.error)))
        if parts:
            other.append("  - {}: {}\n".format(label(e), " | ".join(parts)))
    if other:
        md += "- **{}**\n".format(STR["other"])
        md += "".join(other)
    return md


def render(entries, target, jira):
    """the target, then by ticket - with --jira_prefix - the tables, and under
    each table the scripts that change it and how."""
    entries = [e for e in entries if e.has_any()]
    tables = {k for e in entries for k in e.changes if k != OTHER}
    files = sum(1 for e in entries if e.kind != "B")
    md = "## {}\n{}\n".format(esc(STR["title"].format(target=target)),
                              STR["summary"].format(tables=len(tables),
                                                    files=files))
    if any(c.uncounted for e in entries for c in e.changes.values()):
        md += "\n{}\n".format(STR["counts"])
    if jira:
        allt = sorted({t for e in entries for t in e.tickets}, key=ticket_key)
        for t in allt:
            md += "\n### {}\n".format(t)
            md += group([e for e in entries if t in e.tickets])
        none = [e for e in entries if not e.tickets]
        if none:
            md += "\n### {}\n".format(STR["no_ticket"])
            md += group(none)
    else:
        md += group(entries)
    return md


# ---------------------------------------------------------------------------
# The cases. Every Change is taken from the assertion named beside it.
# ---------------------------------------------------------------------------
def bar(t):
    print("=" * 78)
    print(t)
    print("=" * 78)


def verdict(name, got, want):
    if got == want:
        print("  {}: as the test asserts".format(name))
    else:
        print("  {}: DIFFERS".format(name))
        print("    want: {!r}".format(want))
        print("    got:  {!r}".format(got))
    return got == want


ok = True

# --- Case 1: the whole page, both groupings -------------------------------
# sge/src/dbm_digest.rs, the_digest_is_grouped_by_ticket_then_table. The four
# entries are the test's; the changes are the ones its expected string holds.
case1 = [
    Entry("S", "1", "S1__schema.yaml", ["PROJ-2"],
          {"app.users": Change(ddl=["create (id, name)"])}),
    Entry("V", "1_2", "V1_2__orders.sql", ["PROJ-2", "PROJ-10"],
          {"app.orders": Change(ddl=["create (id)", "index o_u (id)"]),
           "app.users": Change(inserts=2)}),
    Entry("R", "1", "R1__fix.sql", [],
          {"app.users": Change(uncounted={"update": 1})}, unread=1),
    # "SELECT 1;" - no change, nothing unread: render() drops it, and with it
    # its ticket PROJ-3
    Entry("V", "1_3", "V1_3__look.sql", ["PROJ-3"], {}),
]

bar("Part 1 - the whole page, with --jira_prefix")
page = render(case1, "app@db", True)
print(page)

want1 = (
    "## {}\n{}\n\n{}\n"
    "\n### PROJ-2\n\n"
    "- **app.orders**\n  - `V1_2__orders.sql`: ddl create (id); index o_u (id)\n"
    "- **app.users**\n  - `S1__schema.yaml`: ddl create (id, name)\n"
    "  - `V1_2__orders.sql`: dml insert 2\n"
    "\n### PROJ-10\n\n"
    "- **app.orders**\n  - `V1_2__orders.sql`: ddl create (id); index o_u (id)\n"
    "- **app.users**\n  - `V1_2__orders.sql`: dml insert 2\n"
    "\n### {}\n\n"
    "- **app.users**\n  - `R1__fix.sql`: dml update 1 statement\n"
    "- **{}**\n  - `R1__fix.sql`: {}\n"
).format(STR["title"].format(target="app@db"),
         STR["summary"].format(tables=2, files=3),
         STR["counts"], STR["no_ticket"], STR["other"],
         STR["not_parsed"].format(count=1))
print("-" * 78)
ok &= verdict("the page, by ticket", page, want1)

bar("Part 2 - the same run without --jira_prefix")
plain = render(case1[:1], "app@db", False)
print(plain)
print("-" * 78)
ok &= verdict("ends with the table alone",
              plain.endswith("\n\n- **app.users**\n"
                             "  - `S1__schema.yaml`: ddl create (id, name)\n"),
              True)
ok &= verdict("no ticket heading", "###" not in plain, True)
ok &= verdict("no caveat line", STR["counts"] not in plain, True)

# --- Case 3: marks in names ----------------------------------------------
bar("Part 3 - a name and a file name with Markdown marks in them")
marks = render([Entry("V", "1", "V1__a`b.sql", [],
                      {'app.My*Table|x': Change(ddl=["create (_c_)"])})],
               "x", False)
print(marks)
print("-" * 78)
ok &= verdict("marks are text",
              "- **app.My\\*Table\\|x**\n  - `` V1__a`b.sql ``: "
              "ddl create (\\_c\\_)" in marks, True)

# --- Case 4: label() ------------------------------------------------------
# sge/src/dbm_digest.rs, a_source_is_its_file: its five assertions, verbatim.
bar("Part 4 - what a line is labelled by")
labels = [
    (Entry("V", "1_2", "V1_2__a.sql"), "`V1_2__a.sql`"),
    (Entry("V", "1.2", "V1_2__a.sql"), "`V1_2__a.sql`"),
    (Entry("D", "3", "data/users.csv"), "`data/users.csv` 3"),
    (Entry("B", "", "baseline"), STR["history"]),
    (Entry(" ", "after_each", "after_each.sql", runs=3),
     "`after_each.sql` ×3"),
]
for e, want in labels:
    got = label(e)
    print("  kind {!r} version {!r:14} file {!r:20} -> {}".format(
        e.kind, e.version, e.file, got))
    ok &= verdict("    label", got, want)

# --- Case 5: describe() ---------------------------------------------------
# Three assertions, from three tests, each naming its own.
bar("Part 5 - one script's changes to one table, in words")
describes = [
    (Change(ddl=["alter: add b", "index t_a (a)", "drop trigger trg"],
            inserts=1, updates=6, deletes=5, uncounted={"insert": 1}),
     "ddl alter: add b; index t_a (a); drop trigger trg | "
     "dml insert 1 + 1 statement, update 6, delete 5",
     "conditions_hold_and_rows_are_counted"),
    (Change(deletes=1, truncates=7), "dml delete 1, truncate 7",
     "a_truncate_is_its_tables_rows"),
    (Change(truncates=2), "dml truncate 2", "a_truncate_is_its_tables_rows"),
    (Change(uncounted={"truncate": 1}), "dml truncate 1 statement",
     "a_truncate_is_its_tables_rows"),
]
for c, want, test in describes:
    got = describe(c)
    print("  {}".format(got))
    print("    asserted by {}".format(test))
    ok &= verdict("    describe", got, want)

# --- Case 6: the body of a real plan, against a real server ---------------
# sge/src/lib.rs, plan_asks_the_database: the contiguous PROJ-7 block its
# assertion holds. The changes are that assertion read backwards into Change
# values; the heading, the order and the bucket are this port's work.
bar("Part 6 - the PROJ-7 block of a plan made against a real PostgreSQL")
smart = Entry("V", "1_1", "V1_1__smart.sql", ["PROJ-7"], {
    "public.a": Change(updates=1),
    "public.e": Change(uncounted={"update": 1}),
    "public.k": Change(deletes=1, truncates=1),
    "public.n": Change(ddl=["create (id)"],
                       uncounted={"update": 1, "truncate": 1}),
    "public.o": Change(ddl=["alter: drop constraint o_chk", "drop trigger trg",
                            "drop policy pol", "index o_id (id)",
                            "alter: add z"]),
    "public.t": Change(ddl=["alter: add email"], inserts=1, updates=4,
                       deletes=1),
    OTHER: Change(ddl=["sequence public.s2", "drop function f",
                       "drop type ty"]),
})
body = render([smart], "postgres@/tmp/sge-ask-1", True)
print(body)
want6 = (
    "\n### PROJ-7\n\n"
    "- **public.a**\n  - `V1_1__smart.sql`: dml update 1\n"
    "- **public.e**\n  - `V1_1__smart.sql`: dml update 1 statement\n"
    "- **public.k**\n  - `V1_1__smart.sql`: dml delete 1, truncate 1\n"
    "- **public.n**\n  - `V1_1__smart.sql`: ddl create (id) | "
    "dml update 1 statement, truncate 1 statement\n"
    "- **public.o**\n  - `V1_1__smart.sql`: ddl alter: drop constraint o_chk; "
    "drop trigger trg; drop policy pol; index o_id (id); alter: add z\n"
    "- **public.t**\n  - `V1_1__smart.sql`: ddl alter: add email | "
    "dml insert 1, update 4, delete 1\n"
    "- **other**\n  - `V1_1__smart.sql`: ddl sequence public.s2; "
    "drop function f; drop type ty\n"
)
print("-" * 78)
ok &= verdict("the block, as the test asserts it", want6 in body, True)

# --- Case 7: a script the tool could not read at all ----------------------
bar("Part 7 - a script that could not be read, and the history table")
unread = render([
    Entry("B", "", "baseline", [],
          {"public.sge_history": Change(ddl=["create (id, version, source)"])}),
    Entry("V", "2_0", "V2_0__gone.sql", ["PROJ-9"], {},
          error="No such file or directory (os error 2)"),
    Entry(" ", "after_each", "after_each.sql", [],
          {"app.t": Change(uncounted={"update": 1})}, runs=2),
], "app@db", True)
print(unread)
print("-" * 78)
ok &= verdict("sge's history table by its own name",
              "- **public.sge_history**\n  - {}: ddl create (id, version, "
              "source)\n".format(STR["history"]) in unread, True)
ok &= verdict("the unreadable script, with its reason",
              "  - `V2_0__gone.sql`: not read: No such file or directory "
              "(os error 2)\n" in unread, True)
ok &= verdict("after_each with the times it runs",
              "  - `after_each.sql` ×2: dml update 1 statement\n"
              in unread, True)
ok &= verdict("the history table is not counted as a script",
              STR["summary"].format(tables=2, files=2) in unread, True)

bar("every case agrees with the assertion it was taken from"
    if ok else "A CASE DIFFERS: this port is wrong, not the crate")
