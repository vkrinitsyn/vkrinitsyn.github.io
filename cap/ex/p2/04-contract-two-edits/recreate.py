#!/usr/bin/env python3
"""04-contract-two-edits - the column that comes back, and what it takes to
stop it.

Self-contained: no database, no network, no imports beyond the standard
library. It does not call the product. It is a model of four rules, each
transcribed from a cited source, run over three ways of doing the same contract
step. What it is evidence about is the ARGUMENT - that a contract step is two
edits and not one, and that the two have to arrive together - never about the
product's code.

The four rules, and where each comes from:

 R1 An S file is compared against the catalogue on EVERY run. There is no
    history gate on it: sge/src/lib.rs, deploy_all_schemas, applies
    files.schemas.get(ver) unconditionally. S files are the mutable half of
    the source set (sge/examples/versions/README.md calls V scripts immutable
    and the YAML model mutable).

 R2 A declared column the database lacks is created; a column the database has
    and the file does not mention is left alone. schema_guard/src/table.rs,
    the ABSENT MEANS UNCHANGED block: nothing on this path generates
    DROP COLUMN.

 R3 A V script runs once and is recorded, and a recorded V never runs again:
    sge/README.md, "V<version>__name.sql scripts once"; the history table's
    source_type and version columns (sge/src/hl_table.yaml).

 R4 Within one run, each version is deployed in turn, and inside a version the
    order is P, then S, then V, then R: sge/src/lib.rs,
    migrate_all_versions - deploy_pre_files, deploy_all_schemas,
    deploy_all_files, in that order.

Run:  python3 recreate.py
"""


class Db:
    """a table's column set, and sge's history of what has run"""

    def __init__(self, columns):
        self.columns = list(columns)
        self.history = []          # (kind, version) of every recorded script
        self.log = []

    def ran(self, kind, version):
        return (kind, version) in self.history

    def note(self, text):
        self.log.append(text)


def migrate(db, source, run):
    """one `sge migrate` over `source`, which is {version: [(kind, payload)]}.

    R4: versions in order; inside a version, S before V.
    """
    db.note("-- run %d" % run)
    for version in sorted(source):
        for kind in ("S", "V"):
            for k, payload in source[version]:
                if k != kind:
                    continue
                if kind == "S":
                    # R1: no history gate. R2: declared and missing is created,
                    # present and unmentioned is left alone.
                    created = [c for c in payload if c not in db.columns]
                    for c in created:
                        db.columns.append(c)
                    if created:
                        db.note("   S%s  created %s" % (version, ", ".join(created)))
                    else:
                        db.note("   S%s  nothing to do" % version)
                    # the declaration is recorded, but the record does not gate
                    # the next run - that is the whole of R1
                    if ("S", version) not in db.history:
                        db.history.append(("S", version))
                else:
                    # R3: once, and recorded
                    if db.ran("V", version):
                        db.note("   V%s  recorded already, not run" % version)
                        continue
                    dropped = [c for c in payload if c in db.columns]
                    for c in dropped:
                        db.columns.remove(c)
                    db.history.append(("V", version))
                    db.note("   V%s  dropped %s" % (
                        version, ", ".join(dropped) if dropped else "nothing"))


BAR = "=" * 74


def head(n, text):
    print()
    print(BAR)
    print("PART %d - %s" % (n, text))
    print(BAR)
    print()


def show(db):
    for line in db.log:
        print("  " + line)
    print()
    print("  columns:  %s" % (", ".join(db.columns) if db.columns else "(none)"))
    print("  history:  %s" % ", ".join("%s%s" % h for h in db.history))


def main():
    # the schema file as first written, and the contract script
    DECLARED_WITH = ["id", "old_col", "new_col"]
    DECLARED_WITHOUT = ["id", "new_col"]
    DROP = ["old_col"]

    head(1, "the one edit that looks sufficient")
    print("  The declaration keeps old_col. V2 drops it. Two runs.")
    print()
    a = Db(["id"])
    src = {"1": [("S", DECLARED_WITH)], "2": [("V", DROP)]}
    migrate(a, src, 1)
    migrate(a, src, 2)
    show(a)
    print()
    print("  old_col is back, and nothing in the history looks wrong. V2 ran")
    print("  once and is recorded, exactly as a versioned script should be.")
    print("  S1 ran again, exactly as a declaration should. Each half did its")
    print("  job and the entity returned.")
    assert "old_col" in a.columns
    assert a.ran("V", "2")

    head(2, "the second edit, made at the same time")
    print("  The same contract step done as two edits in one change: V3 drops")
    print("  the column AND the declaration stops naming it. The database")
    print("  starts where part 1's first run left it - the column is there,")
    print("  from the release that expanded the table - so V3 has something")
    print("  real to drop.")
    print()
    b = Db(["id", "old_col", "new_col"])
    src = {"1": [("S", DECLARED_WITHOUT)], "3": [("V", DROP)]}
    migrate(b, src, 1)
    migrate(b, src, 2)
    migrate(b, src, 3)
    show(b)
    print()
    print("  Gone on the first run and gone on every run after it. Three runs")
    print("  here rather than two, because once is not evidence of a steady")
    print("  state: the failure in part 1 only appears on the SECOND run.")
    assert "old_col" not in b.columns

    head(3, "the second edit, made afterwards")
    print("  Part 1's database, where the column has already come back. The")
    print("  article's fix is one line: remove the entity from the schema")
    print("  file. Apply only that.")
    print()
    c = Db(["id"])
    src = {"1": [("S", DECLARED_WITH)], "2": [("V", DROP)]}
    migrate(c, src, 1)
    migrate(c, src, 2)
    before = list(c.columns)
    src = {"1": [("S", DECLARED_WITHOUT)], "2": [("V", DROP)]}
    c.log.append("-- the schema file edited: old_col no longer declared")
    migrate(c, src, 3)
    show(c)
    print()
    print("  Still there. The edit stopped the RECREATION and did not undo")
    print("  it: absence is unchanged, so a column the file has stopped")
    print("  naming is a column the generator leaves exactly where it is.")
    print("  And V2 is recorded, so the script that would drop it will not")
    print("  run again. What is needed is a THIRD action - a new versioned")
    print("  script at a version that has not run - which is the same")
    print("  contract step over again at full price.")
    assert "old_col" in before and "old_col" in c.columns

    head(4, "the three, side by side")
    rows = [
        ("the V script alone", a, "the column returns"),
        ("both edits at once", b, "gone, and stays gone"),
        ("the second edit later", c, "there: a third action needed"),
    ]
    print("  %-22s %-9s %s" % ("what was done", "old_col", "outcome"))
    for label, db, outcome in rows:
        print("  %-22s %-9s %s" % (
            label, "present" if "old_col" in db.columns else "gone", outcome))
    print()
    print("  Neither edit alone leaves the schema where the operator")
    print("  intended, least of all the one that looks sufficient. The")
    print("  asymmetry is the point: the declaration is re-read every run and")
    print("  the script is not, so the declaration wins every argument after")
    print("  the first run.")
    print()
    print("  And one clause about what this is not. Non-destructive is not")
    print("  reversible. Nothing in part 3 is a way back; it is the same")
    print("  forward step again, written again, at a new version.")

    # the assertions, as properties rather than as transcripts
    assert len(a.history) == 2 and len(b.history) == 2
    assert ("V", "2") in c.history and ("V", "3") not in c.history
    assert b.columns == ["id", "new_col"], b.columns
    assert "old_col" in a.columns and "old_col" in c.columns
    print()
    print("all assertions passed")


if __name__ == "__main__":
    main()
