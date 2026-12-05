"""A filter on the tree, not on the text - a model with its own names.

A tiny grammar is parsed into a tree; a row condition is added to the tree
and the tree is printed again. Beside it, two filters that work on the text
show why the text is the wrong place. Then sample statements are sorted into
the refusal categories the chapter names. No database, no proxy, no product
code: plain Python, deterministic output. The grammar is the model's own and
is deliberately small; it says nothing about any real parser.
"""

import re

# ---- the model's declarations --------------------------------------------

COVERED = {"crates": "dept"}          # table -> the column its condition reads
ENCRYPTED = {"crates": {"manifest"}}  # table -> its encrypted columns
SUBJECT = {"dept": ["north"]}         # the asking subject's ids

# ---- a tokenizer and a parser for a small grammar ------------------------

TOKEN = re.compile(r"\s*(?:('(?:[^']|'')*')|(\d+)|([A-Za-z_][A-Za-z_0-9]*)"
                   r"|(<=|>=|<>|[=<>(),*;]))")


def tokens(text):
    out, pos = [], 0
    text = text.rstrip()
    while pos < len(text):
        m = TOKEN.match(text, pos)
        if not m or m.end() == pos:
            raise SyntaxError("unreadable at %d" % pos)
        s, n, w, p = m.groups()
        out.append(("str", s) if s else ("num", n) if n else
                   ("word", w) if w else ("punct", p))
        pos = m.end()
    return out


class Parser:
    def __init__(self, text):
        self.t, self.i = tokens(text), 0

    def peek(self):
        return self.t[self.i] if self.i < len(self.t) else (None, None)

    def word(self, *want):
        k, v = self.peek()
        if k == "word" and (not want or v.upper() in want):
            self.i += 1
            return v
        raise SyntaxError("expected %s" % (want or "a name"))

    def take(self, kind, value=None):
        k, v = self.peek()
        if k == kind and (value is None or v == value):
            self.i += 1
            return v
        raise SyntaxError("expected %s" % (value or kind))

    def statement(self):
        self.word("SELECT")
        cols = [self.col()]
        while self.peek() == ("punct", ","):
            self.i += 1
            cols.append(self.col())
        self.word("FROM")
        tree = {"kind": "select", "cols": cols, "from": self.word().lower(),
                "where": None, "order": None}
        if self.peek()[0] == "word" and self.peek()[1].upper() == "WHERE":
            self.i += 1
            tree["where"] = self.expr()
        if self.peek()[0] == "word" and self.peek()[1].upper() == "ORDER":
            self.i += 1
            self.word("BY")
            tree["order"] = self.word().lower()
        if self.i != len(self.t):
            raise SyntaxError("trailing text")
        return tree

    def col(self):
        if self.peek() == ("punct", "*"):
            self.i += 1
            return "*"
        return self.word().lower()

    def expr(self):
        node = self.term()
        while self.peek()[0] == "word" and self.peek()[1].upper() == "OR":
            self.i += 1
            node = ("or", node, self.term())
        return node

    def term(self):
        node = self.factor()
        while self.peek()[0] == "word" and self.peek()[1].upper() == "AND":
            self.i += 1
            node = ("and", node, self.factor())
        return node

    def factor(self):
        if self.peek() == ("punct", "("):
            self.i += 1
            node = self.expr()
            self.take("punct", ")")
            return node
        name = self.word().lower()
        if self.peek()[0] == "word" and self.peek()[1].upper() == "IS":
            self.i += 1
            neg = False
            if self.peek()[0] == "word" and self.peek()[1].upper() == "NOT":
                self.i += 1
                neg = True
            self.word("NULL")
            return ("isnull", name, neg)
        k, op = self.peek()
        if k == "word" and op.upper() == "IN":
            self.i += 1
            self.take("punct", "(")
            vals = [self.value()]
            while self.peek() == ("punct", ","):
                self.i += 1
                vals.append(self.value())
            self.take("punct", ")")
            return ("in", name, vals)
        op = self.take("punct")
        return ("cmp", name, op, self.value())

    def value(self):
        k, v = self.peek()
        if k in ("str", "num"):
            self.i += 1
            return v
        raise SyntaxError("expected a value")


# ---- printing the tree again ----------------------------------------------

def show(node, parent=None):
    kind = node[0]
    if kind in ("and", "or"):
        s = "%s %s %s" % (show(node[1], kind), kind.upper(), show(node[2], kind))
        return "(%s)" % s if parent == "and" and kind == "or" else s
    if kind == "in":
        return "%s IN (%s)" % (node[1], ", ".join(node[2]))
    if kind == "isnull":
        return "%s IS %sNULL" % (node[1], "NOT " if node[2] else "")
    return "%s %s %s" % (node[1], node[2], node[3])


def print_tree(t):
    s = "SELECT %s FROM %s" % (", ".join(t["cols"]), t["from"])
    if t["where"]:
        s += " WHERE " + show(t["where"])
    if t["order"]:
        s += " ORDER BY " + t["order"]
    return s


def names_in(node):
    """Every column name the tree reads in a condition."""
    if node is None:
        return []
    if node[0] in ("and", "or"):
        return names_in(node[1]) + names_in(node[2])
    return [node[1]]


# ---- the rewrite on the tree ----------------------------------------------

def condition(table, subject):
    vals = ["'%s'" % v for v in subject[COVERED[table]]]
    return ("in", COVERED[table], vals)


def rewrite(tree, subject):
    if tree["from"] in COVERED:
        cond = condition(tree["from"], subject)
        tree["where"] = ("and", tree["where"], cond) if tree["where"] else cond
    return tree


# ---- two filters on the text, for contrast --------------------------------

def text_append(text, subject):
    """Add the condition by appending text to the WHERE."""
    cond = "dept IN ('%s')" % "', '".join(subject["dept"])
    return text + " AND " + cond if " WHERE " in text.upper() else \
        text + " WHERE " + cond


def text_names_covered(text):
    """Decide by searching the text for a covered table's name."""
    return any(re.search(r"\b%s\b" % t, text, re.I) for t in COVERED)


# ---- the categories ---------------------------------------------------------

READS_NO_TABLE = {"SHOW", "SET", "BEGIN", "COMMIT"}


def decide(text, subject):
    first = text.split()[0].upper()
    if first in READS_NO_TABLE:
        return "passes: its first word reads no table", None
    if first == "DO" or (first == "CREATE" and text.split()[1].upper()
                         in ("FUNCTION", "PROCEDURE", "VIEW", "RULE",
                             "TRIGGER")):
        return "refused: could hide a read from the filter", None
    if first in ("TABLE", "COPY") and text.split()[1].lower() in COVERED:
        return "refused: reads a covered table in a form not conditioned", None
    try:
        tree = Parser(text).statement()
    except SyntaxError:
        if text_names_covered(text):
            return "refused: cannot be read, and names a covered table", None
        return "passes: not read, names no covered table", None
    enc = ENCRYPTED.get(tree["from"], set())
    computed = [n for n in names_in(tree["where"]) if n in enc]
    nulls = [n for n in computed if _only_null_tests(tree["where"], n)]
    if [n for n in computed if n not in nulls] or tree["order"] in enc:
        return "refused: would compute on ciphertext", None
    if tree["from"] in COVERED and subject is None:
        return "refused: nobody to filter for", None
    if tree["from"] in COVERED:
        return "rewritten", print_tree(rewrite(tree, subject))
    return "passes unchanged: names no covered table", print_tree(tree)


def _only_null_tests(node, name):
    if node is None:
        return True
    if node[0] in ("and", "or"):
        return _only_null_tests(node[1], name) and _only_null_tests(node[2], name)
    return node[1] != name or node[0] == "isnull"


# ---- the run ----------------------------------------------------------------

def main():
    print("== 1. a condition added to the tree, and to the text")
    q = "SELECT id, note FROM crates WHERE note = 'red' OR note = 'blue'"
    print("statement:", q)
    print("text     :", text_append(q, SUBJECT))
    print("tree     :", print_tree(rewrite(Parser(q).statement(), SUBJECT)))
    print("the text form reads as: note = 'red' OR (note = 'blue' AND dept ...)")
    print("the tree form keeps the statement's own condition whole")
    print()
    print("== 2. a name inside a string is a value, not a table")
    q = "SELECT id FROM labels WHERE note = 'moved from crates'"
    print("statement:", q)
    print("text search says it names a covered table:", text_names_covered(q))
    t = Parser(q).statement()
    print("the tree reads table:", t["from"], "- covered:", t["from"] in COVERED)
    print("printed again:", print_tree(rewrite(t, SUBJECT)))
    print()
    print("== 3. sample statements, sorted into the chapter's categories")
    samples = [
        ("SELECT id, note FROM crates", SUBJECT),
        ("SELECT id FROM labels", SUBJECT),
        ("SHOW search_path", SUBJECT),
        ("DO $$ BEGIN NULL; END $$", SUBJECT),
        ("CREATE VIEW all_crates AS SELECT * FROM crates", SUBJECT),
        ("TABLE crates", SUBJECT),
        ("COPY crates TO STDOUT", SUBJECT),
        ("SELEKT id FROM crates", SUBJECT),
        ("SELECT id FROM crates", None),
        ("SELECT id FROM crates WHERE manifest = 'x'", SUBJECT),
        ("SELECT id FROM crates ORDER BY manifest", SUBJECT),
        ("SELECT id FROM crates WHERE manifest IS NULL", SUBJECT),
    ]
    for text, subject in samples:
        verdict, out = decide(text, subject)
        who = "" if subject else "  [no subject]"
        print("%-46s -> %s%s" % (text, verdict, who))
        if out and out != text:
            print("%-46s    %s" % ("", out))


if __name__ == "__main__":
    main()
