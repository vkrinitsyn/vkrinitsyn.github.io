#!/usr/bin/env python3
# The type table of chapter 2.16 read out of matrix.yaml rather than retyped.
#
# matrix.yaml is a verbatim copy of schema_guard/src/mappings/matrix.yaml, the file two
# tests of schema_guard/src/mapping.rs check on every run: every_cell_of_the_matrix_holds
# maps a one-column schema for each row and compares the result with the cell, and
# every_rule_of_every_mapping_is_reached_by_the_matrix fails when a mapping rule has no row
# that reaches it first. This program asserts nothing about the product: it reads the cells
# and prints them, and then checks that the chapter's prose table says what they say.
#
# No database, no network, no third-party module: the standard library reads the flow
# mappings of the matrix directly, because every row of it is one line.

import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


# --- a very small reader for the matrix's shape -----------------------------------------
# Every row is `- { k: v, k: v }` on one line, so a split on the commas outside quotes is
# the whole parser. Anything else in the file is a section header or a comment.

def split_pairs(text):
    out, cur, quote, depth = [], "", None, 0
    for ch in text:
        if quote:
            cur += ch
            if ch == quote:
                quote = None
            continue
        if ch in "'\"":
            quote = ch
            cur += ch
            continue
        if ch in "[{":
            depth += 1
        elif ch in "]}":
            depth -= 1
        if ch == "," and depth == 0:
            out.append(cur)
            cur = ""
            continue
        cur += ch
    if cur.strip():
        out.append(cur)
    return out


def scalar(v):
    v = v.strip()
    if len(v) >= 2 and v[0] == v[-1] and v[0] in "'\"":
        return v[1:-1]
    return v


def row_of(line):
    inner = line[line.index("{") + 1:line.rindex("}")]
    row = {}
    for pair in split_pairs(inner):
        if ":" not in pair:
            continue
        k, v = pair.split(":", 1)
        row[k.strip()] = scalar(v)
    return row


def read_matrix(path):
    """{source: {'targets': [...], 'types': [row...], 'defaults': [...], 'features': [...]}}"""
    out, src, block = {}, None, None
    for raw in open(path, encoding="utf-8"):
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        indent = len(line) - len(line.lstrip())
        body = line.strip()
        if indent == 0 and body.endswith(":"):
            src = body[:-1]
            out[src] = {"targets": [], "types": [], "defaults": [], "features": []}
            block = None
        elif indent == 2 and body.endswith(":") and body[:-1] in ("types", "defaults", "features"):
            block = body[:-1]
        elif indent == 2 and body.startswith("targets:"):
            out[src]["targets"] = [t.strip() for t in body[body.index("[") + 1:body.rindex("]")].split(",")]
        elif indent == 2 and ":" in body:
            out[src][body.split(":", 1)[0].strip()] = scalar(body.split(":", 1)[1])
        elif body.startswith("- {") and block:
            out[src][block].append(row_of(body))
    return out


def notes_of(path):
    """the rules of a mapping file that carry a note: (match, note)"""
    out = []
    for raw in open(path, encoding="utf-8"):
        if "note:" not in raw or "match:" not in raw and "at:" not in raw:
            continue
        m = re.search(r"match: '([^']*)'", raw) or re.search(r"at: ([a-z_.]+)", raw)
        n = re.search(r"note: '([^']*)'", raw) or re.search(r'note: "([^"]*)"', raw)
        if m and n:
            out.append((m.group(1), n.group(1)))
    return out


def table(headers, rows):
    w = [len(h) for h in headers]
    for r in rows:
        for i, c in enumerate(r):
            w[i] = max(w[i], len(c))
    line = "  ".join(h.ljust(w[i]) for i, h in enumerate(headers))
    print(line.rstrip())
    print("  ".join("-" * w[i] for i in range(len(headers))))
    for r in rows:
        print("  ".join(c.ljust(w[i]) for i, c in enumerate(r)).rstrip())


# --- the chapter's prose table, as claims to be checked --------------------------------
# Each entry: the matrix's `from` value, whether the row is the indexed one, and what the
# chapter's row says for mysql.8.0 and sqlite.3. The chapter prints `refused` as the word
# "refused"; a blank cell means the chapter gives no value for that target.

CHAPTER = [
    ("int8", False, "bigint", "integer"),
    ("bigserial", False, "bigint auto_increment", "integer"),
    ("bool", False, "tinyint(1)", "integer"),
    ("NUMERIC(12, 2)", False, "decimal(12,2)", "numeric(12,2)"),
    ("varchar(80)", False, "varchar(80)", "text"),
    ("text", False, "longtext", "text"),
    ("text", True, "varchar(255)", "text"),
    ("timestamptz", False, "datetime(6)", "text"),
    ("uuid", False, "char(36)", "text"),
    ("inet", False, "varchar(43)", "text"),
    ("jsonb", False, "json", "text"),
    ("numeric", False, "refused", "numeric"),
    ("varchar", False, "refused", "text"),
    ("interval", False, "refused", "text"),
    ("timetz", False, "refused", "text"),
    ("int4[]", False, "refused", "refused"),
    ("tsvector", False, "refused", "refused"),
]

# the chapter's two default rows: a sequence's default refused on both targets. The matrix
# keys a default row by its value and the column type it sits on, so both are named here.
CHAPTER_DEFAULTS = [
    ("nextval('s'::regclass)", "int8", "mysql.8.0", "refused"),
    ("nextval('s'::regclass)", "int8", "sqlite.3", "refused"),
]

# the chapter's MySQL 5 paragraph: jsonb refused, and an expression as a default refused -
# CURRENT_DATE, gen_random_uuid(), and now() on a date column, which reads like a constant
CHAPTER_V5 = [
    ("type", "jsonb", None, "refused"),
    ("default", "current_date", "text", "refused"),
    ("default", "gen_random_uuid()", "uuid", "refused"),
    ("default", "now()", "date", "refused"),
    ("default", "now()", "timestamptz", "CURRENT_TIMESTAMP(6)"),
]


def default_row(rows, value, ty):
    """the matrix's default row for that value on a column of that type"""
    for r in rows:
        if r["from"] == value and r.get("type", "") == ty:
            return r
    for r in rows:
        if r["from"] == value and "type" not in r:
            return r
    return None


def main():
    m = read_matrix(os.path.join(HERE, "matrix.yaml"))
    pg = m["postgres"]
    targets = pg["targets"]
    fail = 0

    print("matrix.yaml: %d source sections, targets per section" % len(m))
    for src in m:
        print("  %-9s -> %s" % (src, ", ".join(m[src]["targets"])))
    print()

    print("PART 1  every PostgreSQL type of the matrix, as each target writes it")
    print("        source %s; `refused` is the word the cell holds" % pg["source"])
    print()
    rows = []
    for r in pg["types"]:
        name = r["from"] + (", indexed" if r.get("indexed") == "true" else "")
        rows.append([name] + [r[t] for t in targets])
    table(["PostgreSQL"] + targets, rows)
    print()
    print("        %d type rows x %d targets = %d cells" % (len(rows), len(targets), len(rows) * len(targets)))
    print()

    print("PART 2  indexed and unindexed, side by side")
    print()
    pairs = {}
    for r in pg["types"]:
        pairs.setdefault(r["from"], {})[r.get("indexed") == "true"] = r
    rows = []
    for name, by in pairs.items():
        if len(by) == 2:
            for ix in (False, True):
                rows.append([name, "an index on it" if ix else "no index"] + [by[ix][t] for t in targets])
    table(["PostgreSQL", "the column"] + targets, rows)
    print()

    print("PART 3  what each target refuses, and what it takes")
    print()
    rows = []
    for t in targets:
        refused = [r["from"] + (" (indexed)" if r.get("indexed") == "true" else "") for r in pg["types"] if r[t] == "refused"]
        d_refused = [r["from"] for r in pg["defaults"] if r[t] == "refused"]
        f_refused = [r["at"] + (" " + r["value"] if "value" in r else "") for r in pg["features"] if r[t] == "refused"]
        f_drop = [r["at"] + (" " + r["value"] if "value" in r else "") for r in pg["features"] if r[t] == "drop"]
        f_keep = [r["at"] + (" " + r["value"] if "value" in r else "") for r in pg["features"] if r[t] == "keep"]
        rows.append([t, str(len(pg["types"]) - len(refused)), str(len(refused)), str(len(d_refused)),
                     str(len(f_keep)), str(len(f_drop)), str(len(f_refused))])
    table(["target", "types taken", "types refused", "defaults refused",
           "features kept", "dropped", "refused"], rows)
    print()
    for t in targets:
        print("  %s refuses the types: %s" % (t, ", ".join(
            r["from"] + (" (indexed)" if r.get("indexed") == "true" else "")
            for r in pg["types"] if r[t] == "refused") or "none"))
    print()
    for t in targets:
        print("  %s refuses the features: %s" % (t, ", ".join(
            r["at"] + (" " + r["value"] if "value" in r else "")
            for r in pg["features"] if r[t] == "refused") or "none"))
    print()

    print("PART 4  the rules that carry a note: what the target holds, and what it loses")
    print()
    for f in ("postgres-mysql.yaml", "postgres-sqlite.yaml"):
        print("  %s" % f)
        for match, note in notes_of(os.path.join(HERE, f)):
            print("    %-28s %s" % (match, note))
        print()

    print("PART 5  the chapter's prose table against the cells")
    print()
    for frm, ix, want_my, want_lite in CHAPTER:
        row = pairs.get(frm, {}).get(ix)
        if row is None:
            print("  FAIL no matrix row for %s%s" % (frm, " (indexed)" if ix else ""))
            fail += 1
            continue
        for target, want in (("mysql.8.0", want_my), ("sqlite.3", want_lite)):
            got = row[target]
            if got == want:
                print("  ok   %-16s %-10s %s" % (frm + (" ix" if ix else ""), target, got))
            else:
                print("  FAIL %-16s %-10s matrix says %s, the chapter says %s" % (
                    frm + (" ix" if ix else ""), target, got, want))
                fail += 1
    print()

    print("PART 6  the chapter's two default rows, on both targets")
    print()
    for value, ty, target, want in CHAPTER_DEFAULTS:
        row = default_row(pg["defaults"], value, ty)
        got = row[target] if row else "NO ROW"
        mark = "ok  " if got == want else "FAIL"
        fail += 0 if got == want else 1
        print("  %s default %-24s on %-12s %-10s %s" % (mark, value, ty, target, got))
    print()

    print("PART 7  the chapter's MySQL 5 paragraph against the cells")
    print()
    for kind, value, ty, want in CHAPTER_V5:
        if kind == "type":
            row = pairs[value][False]
        else:
            row = default_row(pg["defaults"], value, ty)
        got = row["mysql.5.7"] if row else "NO ROW"
        also = row["mysql.8.0"] if row else "NO ROW"
        mark = "ok  " if got == want else "FAIL"
        fail += 0 if got == want else 1
        print("  %s %-7s %-20s on %-12s mysql.5.7 %-22s (mysql.8.0 %s)" % (
            mark, kind, value, ty or "-", got, also))
    print()

    if fail:
        print("%d check(s) FAILED - the chapter's table and matrix.yaml disagree" % fail)
        return 1
    print("all checks passed: the chapter's table is this matrix, cell for cell")
    return 0


if __name__ == "__main__":
    sys.exit(main())
