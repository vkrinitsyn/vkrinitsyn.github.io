#!/usr/bin/env python3
"""Two authors, one declaration: the clash that is caught and the three that
are not.

A model of two things and of nothing else, written from the shipped code:

  the ordered map a table's columns go into - schema_guard/src/utils.rs,
  OrderedHashMap::append

    } else if self.map.contains_key(&key_name) {
        Err(tr!("utils.duplicate", name = key_name))

    utils.duplicate       "SG-E071 Duplicate %{name}"

  and the table parser that turns that refusal into the message a user sees -
  schema_guard/src/table.rs, Table::new

    if let Err(e) = columns.append(yc) {
        return Err(tr!("table.column", err = e, index = i, count = cls.len(),
                       table = table_name, in_file = Self::in_file(file)));

    table.column          "SG-E040 %{err} (column %{index} of %{count}) on
                           table: %{table}%{in_file}"
    table.in_file         ", found in file: %{file}"

  with the index taken as the code takes it: a counter over the columns of the
  list, incremented after each one that carries a name.

Beside that, the smallest model of the diff that these files need - a declared
column the catalog lacks is added, a varchar widened is altered, a varchar
narrowed is refused without with_size_cut, a column the file does not name is
untouched. The real comparison is analyze_type_change in
schema_guard/src/table.rs and it is wider than this; nothing here is evidence
about it.

There is no database here, no YAML library and no schema_guard. What this file
can be evidence for is what one declaration per table implies for a text merge:
that a same-name clash is refused by name and position, and that three other
ways a merge can go wrong are indistinguishable from a correct file. What it
cannot be evidence for is that the product's parser is this code; the citations
above are, and the README says which of them a test covers and which none does.
"""

import os
import re
import sys

# the catalog the merged files are applied to: the table as base.yaml left it
CATALOG = {"app.orders": {"id": "serial", "test": "varchar(20)"}}

FILES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "files")


# -- the file, read the way a text merge leaves it -------------------------
#
# A line reader, not a YAML parser: these files have one shape, and the point
# of the exercise is that the merge was a text merge too. A real load parses
# the document and validates it against src/schema.yaml first; a file this
# reader accepts and that validator would refuse is outside the model.
def columns_of(path):
    """(table, [(name, type), ...]) in the order the lines give them."""
    table = None
    cols = []
    name = None
    for raw in open(path, encoding="utf-8"):
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        m = re.match(r"\s*tableName:\s*(\S+)", line)
        if m:
            table = m.group(1)
            continue
        if re.match(r"\s*- column:\s*$", line):
            name = None
            continue
        m = re.match(r"\s*name:\s*(\S+)", line)
        if m:
            name = m.group(1)
            cols.append([name, None])
            continue
        m = re.match(r"\s*type:\s*(\S+)", line)
        if m and cols and cols[-1][1] is None:
            cols[-1][1] = m.group(1)
    return table, [(n, t) for n, t in cols]


# -- OrderedHashMap::append, and the message Table::new wraps it in --------
class Duplicate(Exception):
    pass


def parse_table(table, cols, file_name):
    """The ordered map, as the table parser fills it. Raises on a repeat."""
    seen = {}
    order = []
    i = 1
    for name, col_type in cols:
        if name in seen:
            err = "SG-E071 Duplicate {}".format(name)
            raise Duplicate(
                "SG-E040 {} (column {} of {}) on table: {}, found in file: {}"
                .format(err, i, len(cols), table, file_name))
        seen[name] = col_type
        order.append(name)
        i += 1
    return order, seen


# -- the smallest diff these files need ------------------------------------
VARCHAR = re.compile(r"varchar\((\d+)\)")


def plan(table, order, declared, catalog):
    """[(what, column, detail), ...] - what the generator would emit."""
    have = catalog.get(table, {})
    out = []
    for name in order:
        want = declared[name]
        if name not in have:
            out.append(("add", name, want))
            continue
        a, b = VARCHAR.match(have[name]), VARCHAR.match(want)
        if a and b and int(b.group(1)) > int(a.group(1)):
            out.append(("alter", name, "{} -> {}".format(have[name], want)))
        elif a and b and int(b.group(1)) < int(a.group(1)):
            out.append(("refuse", name,
                        "{} -> {} needs with_size_cut".format(have[name], want)))
    for name in have:
        if name not in declared:
            out.append(("untouched", name, have[name]))
    return out


# -- the report ------------------------------------------------------------
def rule(title):
    print()
    print("=" * 72)
    print(title)
    print("=" * 72)


def show(file_name, note):
    path = os.path.join(FILES_DIR, os.path.basename(file_name))
    table, cols = columns_of(path)
    print()
    print("  {}".format(file_name))
    print("    {}".format(note))
    print("    columns, in the order the file gives them:")
    for n, t in cols:
        print("      {:<10} {}".format(n, t))
    try:
        order, declared = parse_table(table, cols, file_name)
    except Duplicate as e:
        print("    the load is refused, and nothing reaches the database:")
        print("      {}".format(e))
        return None
    key = "app.{}".format(table)
    print("    the load is accepted. What the generator would then emit:")
    acts = plan(key, order, declared, CATALOG)
    if not any(a for a, _, _ in acts if a != "untouched"):
        print("      nothing")
    for what, name, detail in acts:
        print("      {:<10} {:<10} {}".format(what, name, detail))
    return acts


def main():
    print()
    print("  Two authors, one table, a column each. The database holds the")
    print("  table as base.yaml declares it:")
    for table, cols in CATALOG.items():
        for n, t in sorted(cols.items()):
            print("      {}.{:<6} {}".format(table, n, t))

    rule("PART 1 - the merge that works, which is the argument")
    show("files/alice.yaml", "Alice's branch: name varchar(60) added")
    show("files/john.yaml", "John's branch: code varchar(3) added")
    acts = show("files/merged-clean.yaml",
                "the text merge of the two, no conflict to resolve")
    added = sorted(n for w, n, _ in acts if w == "add")
    assert added == ["code", "name"], added
    print()
    print("    Two authors, two columns, one apply. Nothing merged the")
    print("    declarations: the version control they already have merged the")
    print("    text, and the merged text is the next apply's input.")

    rule("PART 2 - the one clash the loader catches")
    acts = show("files/clash.yaml",
                "both added a column called name, with different types")
    assert acts is None, acts
    print()
    print("    The refusal names the file, the table and the column's")
    print("    position - 4 of 4 - which is the line to look at. It happens")
    print("    when the file is loaded, so no statement runs and the database")
    print("    is as it was. This is the shipped half of the claim that one")
    print("    declaration makes a same-name clash controllable.")

    rule("PART 3 - three collisions that pass, and the boundary")
    print()
    print("  Each of the three below is a correct file. The loader accepts")
    print("  it, the validator accepts it, the apply succeeds, and nothing")
    print("  anywhere says what the merge lost.")

    acts = show("files/intent.yaml",
                "collision 1: two names for one quantity - total and amount")
    added = sorted(n for w, n, _ in acts if w == "add")
    assert added == ["amount", "total"], added
    print("      both created. Nothing relates them, so the table now")
    print("      carries two answers to one question.")

    acts = show("files/dropped.yaml",
                "collision 2: the merge took Alice's side; John's line is gone")
    added = sorted(n for w, n, _ in acts if w == "add")
    assert added == ["name"], added
    assert not [1 for w, _, _ in acts if w in ("refuse",)], acts
    print("      code is not in the file, so no statement is generated for")
    print("      it and no diagnostic mentions it. Absence means unchanged,")
    print("      and absence by accident looks exactly the same.")

    acts = show("files/wrong-side.yaml",
                "collision 3: both widened test; the merge kept the narrower")
    altered = [(n, d) for w, n, d in acts if w == "alter"]
    assert altered == [("test", "varchar(20) -> varchar(80)")], altered
    assert [n for w, n, _ in acts if w == "untouched"] == ["id"], acts
    print("      one line, one name, so there is no duplicate to refuse. The")
    print("      widening is applied and the database ends at 80. That 120")
    print("      was asked for is recorded nowhere. And note `id`: a partial")
    print("      declaration is the normal shape, so a one-column file is")
    print("      not a claim that the table has one column.")

    rule("what the one check catches, and what it does not")
    print()
    print("  files checked:            7")
    print("  refused:                  1   (the same name twice)")
    print("  applied as written:       6")
    print("  of those, wrong:          3   (intent, dropped, wrong-side)")
    print()
    print("  The check is on the column's name, inside one table, inside one")
    print("  file. It is exact and it is narrow. Everything a merge can get")
    print("  wrong that is not a repeated name in one table is a correct")
    print("  file. Just one merged file is applied and asserted anywhere in")
    print("  the estate: the repository's own pair, merged as text and")
    print("  applied in case E2 of sge/e2e/run.sh, and that is the merge")
    print("  that works. This refusal and these three collisions are")
    print("  asserted nowhere.")
    print()
    print("all assertions passed")
    print()


if __name__ == "__main__":
    sys.exit(main())
