#!/usr/bin/env python3
# 10-double-check - what comparing two dry runs catches, and what it does not.
#
# The shipped pipeline's safety step is `cmp` between the plan a reviewer
# approved and a fresh plan taken just before the migration. This program
# composes both plan files by the rule sge composes them by, runs the real
# `cmp` on them, and reports what the gate saw - for six things that can change
# between the two plans.
#
# What is ported, and from where:
#
#   the include line        exactly  "\i [<source_dir>]<file> \n"
#                           sge/src/dbm_log.rs, dry_write(); the text is
#                           asserted by the test
#                           a_dry_run_deploy_writes_the_script_it_would_run
#   a data file's lines     one generated statement per row, then the sequence
#                           sge/src/dbm_etl.rs, EtlComposer::execute() and the
#                           `cnt > 0 || (dry_run && rows > 0)` guard
#   the checksum branch     a V or P script already in the history is not run
#                           again; with checksum=true a changed one is
#                           SGE-E305, without it is passed over
#                           sge/src/dbm_log.rs, deploy(); tested by
#                           a_changed_version_script_is_refused_only_with_checksum_on
#   the gate                `cmp -s now.sql approved/plan.sql`
#                           sge/README.md, the GitHub Actions sample workflow
#
# What is MODELLED rather than ported: what a YAML schema file generates
# against a given database - a CREATE TABLE where the table is absent, one
# ALTER TABLE ... ADD COLUMN per declared column the database lacks, and
# nothing for a column it has. That is derived from the cluster's SchemaGuard
# options as sge/rollout.md states them ("a missing column added, an existing
# one left but for a widening") and from the two shapes sge's own test
# plan_says_what_migrate_would_change asserts on the page, `ddl create (id,
# name)` and `ddl alter: add email`. schema_guard is NOT ported: no statement
# below is claimed to be byte-identical to what it emits, and the gate's
# verdict depends only on whether the generated text changes, never on its
# exact wording.
#
#   python3 gate.py
#
# No database. It writes its two plan files into a temporary directory of its
# own and removes it.

import os
import shutil
import subprocess
import tempfile

SOURCE_DIR = "./db/sql"


# ---------------------------------------------------------------------------
# the two halves of a dry run's SQL file
# ---------------------------------------------------------------------------
def include_line(file):
    """sge/src/dbm_log.rs, dry_write: format!("\\i [{}]{} \n", source_dir, file)
    - note the space before the newline."""
    return "\\i [{}]{} \n".format(SOURCE_DIR, file)


def generated(declaration, db):
    """MODEL (derived): what the declarative half emits for one table against
    one database. Absent: a CREATE TABLE of every declared column. Present: one
    ALTER TABLE ... ADD COLUMN per declared column the database lacks."""
    table, cols = declaration
    have = db.get(table)
    if have is None:
        return ["CREATE TABLE {} ({});\n".format(
            table, ", ".join("{} {}".format(n, t) for n, t in cols))]
    out = []
    for n, t in cols:
        if n not in have:
            out.append("ALTER TABLE {} ADD COLUMN {} {};\n".format(table, n, t))
    return out


def data_lines(table, rows):
    """sge/src/dbm_etl.rs, execute(): one generated statement per row in a dry
    run, and the sequence after them."""
    out = ["INSERT INTO {} VALUES ({}) ON CONFLICT DO NOTHING;\n".format(
        table, ", ".join(repr(v) for v in r)) for r in rows]
    if rows:
        out.append("SELECT setval('{}_id_seq', {});\n".format(table, len(rows)))
    return out


def plan_file(world):
    """the whole of --dry_run_to, in the order a run writes it: sge's own
    history table first, then each source in turn."""
    text = ""
    for decl in world["declarations"]:
        text += "".join(generated(decl, world["db"]))
    for table, rows in world["data"]:
        text += "".join(data_lines(table, rows))
    for kind, file, _body in world["scripts"]:
        if kind in ("V", "R", "P"):
            text += include_line(file)
    return text


# ---------------------------------------------------------------------------
# the gate: the real cmp(1), as the sample workflow runs it
# ---------------------------------------------------------------------------
HAVE_CMP = shutil.which("cmp") is not None


def gate(approved, now, dir):
    """`cmp -s now.sql approved/plan.sql` - exit 0 means the same. Returns
    (same, how it was compared)."""
    a = os.path.join(dir, "approved.sql")
    n = os.path.join(dir, "now.sql")
    with open(a, "w", newline="") as f:
        f.write(approved)
    with open(n, "w", newline="") as f:
        f.write(now)
    if HAVE_CMP:
        r = subprocess.run(["cmp", "-s", n, a])
        return r.returncode == 0, "cmp -s exit {}".format(r.returncode)
    with open(a, "rb") as f1, open(n, "rb") as f2:
        return f1.read() == f2.read(), "bytes (no cmp on the path)"


# ---------------------------------------------------------------------------
# the checksum branch, for a script the gate let through
# ---------------------------------------------------------------------------
def checksum_verdict(file, body, history, checksum_on):
    """sge/src/dbm_log.rs, deploy(): a V or P script whose version is in the
    history is not run again - with checksum=true a different body is
    SGE-E305, without it the script is passed over. A script not in the history
    has nothing to compare against."""
    if file not in history:
        return "no history row: the script runs, whatever its body"
    if history[file] == body:
        return "unchanged: not run again"
    if checksum_on:
        return "SGE-E305: refused, the checksum differs"
    return "changed, checksum off: passed over, not run"


# ---------------------------------------------------------------------------
# the world before the plan, and six things that change after it
# ---------------------------------------------------------------------------
def base():
    return {
        "declarations": [("app.orders", [("id", "serial"), ("customer", "text")])],
        "data": [("app.regions", [(1, "north"), (2, "south")])],
        "scripts": [("V", "V1_1__orders.sql", "ALTER TABLE app.orders ADD COLUMN note text;\n")],
        "db": {},                 # the table is not there yet
        "history": {},            # nothing has run
    }


def edit_script_body(w):
    w["scripts"] = [("V", "V1_1__orders.sql", "DROP TABLE app.orders;\n")]
    return "a V script's body edited, same name and version"


def add_script(w):
    w["scripts"] = w["scripts"] + [("V", "V1_2__extra.sql", "DELETE FROM app.orders;\n")]
    return "a second V script added to the directory"


def edit_declaration(w):
    w["declarations"] = [("app.orders",
                          [("id", "serial"), ("customer", "text"), ("note", "text")])]
    return "a column added to the YAML declaration"


def db_gains_declared_column(w):
    w["db"] = {"app.orders": ["id", "customer"]}
    return "the database gained the declared table by hand"


def db_gains_undeclared_column(w):
    w["db"] = {"app.orders_audit": ["id"]}
    return "the database gained a table no declaration mentions"


def nothing(w):
    return "nothing changed"


CASES = [nothing, edit_script_body, add_script, edit_declaration,
         db_gains_declared_column, db_gains_undeclared_column]


def bar(t):
    print("=" * 78)
    print(t)
    print("=" * 78)


tmp = tempfile.mkdtemp(prefix="sge-gate-")
try:
    bar("Part 1 - the plan file the reviewer approved")
    before = base()
    approved = plan_file(before)
    print("  source_dir: {}".format(SOURCE_DIR))
    print("  --dry_run_to, {} bytes:".format(len(approved)))
    for line in approved.splitlines():
        print("    | {}".format(line))
    print()
    print("  Read the last line twice. The V script's body is nowhere in this")
    print("  file: the file holds its name. Everything above the include line")
    print("  is generated - the declaration's statements and the data file's")
    print("  rows - and is therefore in the comparison.")

    bar("Part 2 - six things that change between the plan and the migrate")
    print("  gate: {}".format("cmp -s, the real binary" if HAVE_CMP
                              else "a byte comparison (cmp is not on the path)"))
    print()
    print("  {:<52} {:<10} {}".format("what changed after the approval",
                                      "cmp", "the pipeline then"))
    print("  {:<52} {:<10} {}".format("-" * 52, "-" * 10, "-" * 18))
    rows = []
    for case in CASES:
        w = base()
        what = case(w)
        now = plan_file(w)
        same, how = gate(approved, now, tmp)
        rows.append((what, same, how, w, now))
        print("  {:<52} {:<10} {}".format(
            what, "same" if same else "differs",
            "migrate runs" if same else "stops: the database changed since the plan"))

    missed = [r for r in rows if r[1] and r[0] != "nothing changed"]
    caught = [r for r in rows if not r[1]]

    bar("Part 3 - the {} the gate does not see, in full".format(len(missed)))
    for what, same, how, w, now in missed:
        print("  {}".format(what))
        print("    {}: the two files are byte-identical".format(how))
        print("    the plan file, both times:")
        for line in now.splitlines():
            print("      | {}".format(line))
        print()

    bar("Part 4 - and the {} it does see, as a diff of the two files".format(
        len(caught)))
    for what, same, how, w, now in caught:
        print("  {}".format(what))
        print("    {}".format(how))
        a = set(approved.splitlines())
        n = set(now.splitlines())
        for line in approved.splitlines():
            if line not in n:
                print("      -{}".format(line))
        for line in now.splitlines():
            if line not in a:
                print("      +{}".format(line))
        print()

    bar("Part 5 - checksum, on the one case the gate let through")
    print("  The edited V script is the case that matters, so ask what")
    print("  `checksum` does about it, in the two states the history can be in.")
    print()
    edited = "DROP TABLE app.orders;\n"
    original = "ALTER TABLE app.orders ADD COLUMN note text;\n"
    f = "V1_1__orders.sql"
    for label, history in [("the script has not run yet (the pipeline's case)", {}),
                           ("the script has already run, at its original body",
                            {f: original})]:
        print("  {}".format(label))
        for on in (False, True):
            print("    checksum={:<5} {}".format(
                str(on).lower(), checksum_verdict(f, edited, history, on)))
        print()
    print("  So `checksum` guards a script that has already run, and the plan")
    print("  only ever contains scripts that have not. The gate and the")
    print("  checksum cover different scripts, and the edited one in a pending")
    print("  release is in neither's reach.")

    bar("Part 6 - what the gate is, stated as the result of the five above")
    print("  It sees:   a change to the declarative half's generated text")
    print("             (the YAML edited, or the database it is generated")
    print("             against changed in a way the declaration covers), and")
    print("             a script added to or removed from the directory.")
    print("  It misses: a script's body, edited under the same name and")
    print("             version, and any change to the database that the")
    print("             declaration says nothing about.")
    print()
    print("  It compares dry runs, not databases - which is the chapter's")
    print("  sentence, and Part 2 is six rows of why it matters.")
finally:
    shutil.rmtree(tmp, ignore_errors=True)
