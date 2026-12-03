#!/usr/bin/env python3
"""04-refusals - the refusal set as a table, and the holes in it.

Self-contained: no database, no network, no imports beyond the standard library.
It does not call the product. What it encodes is the product's own refusal set,
each row transcribed from a cited source file, and what it computes is the shape
of that set: which destructive change reaches which code, what guards it, what
`without_failfast` turns it into, and where the printed output of a skipped
statement actually goes.

Sources for every row, read on 2026-12-01:

  schema_guard/src/table.rs      the type, trigger and primary-key branches, the
                                 unconditional DROP NOT NULL, the SKIPPED
                                 templates and their eprintln! headers
  schema_guard/src/index.rs      the index branch, DROP INDEX IF EXISTS
  schema_guard/src/grant.rs      the grant branches, REVOKE ... FROM
  schema_guard/locales/table.yml the seven message templates, en
  schema_guard/src/lib.rs        MigrationOptions, eight fields
  sge/Cargo.toml line 142        sge takes schema_guard_tokio with ["slog"]

Run:  python3 codes.py
"""

# ---------------------------------------------------------------------------
# the refusal set. One row per destructive change the PostgreSQL path can make.
#
#   change    what the engine found
#   statement what it would emit (the shape, not a formatted statement)
#   option    the MigrationOptions field that lets it through, or None
#   code      the numbered refusal raised when the option is off, or None
#   skipped   the comment line without_failfast writes instead, or None
#   header    the eprintln! header the block goes under, or None
#   where     the source file and what it is
# ---------------------------------------------------------------------------
ROWS = [
    dict(change="a type change reducing size",
         statement="ALTER TABLE ... ALTER COLUMN ... TYPE ... USING ...",
         option="with_size_cut", code="SG-E044",
         skipped="-- SKIPPED (with_size_cut=false): <sql>;",
         header="Skipped column type changes:",
         where="table.rs, TypeChange::SizeCut"),
    dict(change="an incompatible type change",
         statement="ALTER TABLE ... ALTER COLUMN ... TYPE ... USING ...",
         option="with_size_cut", code="SG-E045",
         skipped="-- SKIPPED (with_size_cut=false): <sql>;",
         header="Skipped column type changes:",
         where="table.rs, TypeChange::Incompatible"),
    dict(change="a changed trigger",
         statement="DROP TRIGGER IF EXISTS ...; CREATE TRIGGER ...",
         option="with_trigger_drop", code="SG-E046",
         skipped="-- SKIPPED (with_trigger_drop=false):",
         header="Skipped trigger changes:",
         where="table.rs, the trigger branch"),
    dict(change="a changed primary key",
         statement="ALTER TABLE ... DROP CONSTRAINT <pkey>; ADD PRIMARY KEY ...",
         option="with_index_drop", code="SG-E047",
         skipped="-- SKIPPED (with_index_drop=false): Primary key change from "
                 "... to ...",
         header="Skipped primary key changes:",
         where="table.rs, the primary-key branch"),
    dict(change="a grant changed",
         statement="REVOKE ... FROM ...",
         option="with_revoke", code="SG-E061",
         skipped="-- SKIPPED (with_revoke=false): <revoke>",
         header="Skipped grant changes:",
         where="grant.rs, the changed branch"),
    dict(change="a grant removed",
         statement="REVOKE ... FROM ...",
         option="with_revoke", code="SG-E062",
         skipped="-- SKIPPED (with_revoke=false): <revoke>",
         header="Skipped grant changes:",
         where="grant.rs, the removed branch"),
    dict(change="a changed index",
         statement="DROP INDEX IF EXISTS ...; CREATE INDEX ...",
         option="with_index_drop", code="SG-E063",
         skipped="-- SKIPPED (with_index_drop=false):",
         header="Skipped index changes:",
         where="index.rs, the changed branch"),
    # the eighth row, and the reason this program is a table and not a list
    dict(change="a NOT NULL the declaration does not restate",
         statement="ALTER TABLE ... ALTER COLUMN ... DROP NOT NULL",
         option=None, code=None, skipped=None, header=None,
         where="table.rs, the nullability check"),
]

# MigrationOptions, eight fields: lib.rs. `destructive` is whether turning it on
# lets a migration destroy something, which is the chapter's question - not
# whether the field is a boolean.
OPTIONS = [
    ("with_size_cut", True, "a narrowing or incompatible column type change"),
    ("with_index_drop", True, "an index, or a primary key, dropped before recreation"),
    ("with_trigger_drop", True, "a changed trigger dropped before recreation"),
    ("with_revoke", True, "privileges revoked"),
    ("without_failfast", False, "a refusal logged as a skipped statement, not raised"),
    ("exclude_triggers", False, "trigger handling suppressed entirely"),
    ("with_ddl_retry", False, "a failed DDL statement retried, to 100 times"),
    ("security", True, "Off, Lsr(traversal) or Rls; destructive under Lsr"),
]

# where a skipped block is printed, by feature set. Each of the five eprintln!
# calls carries #[cfg(not(feature = "slog"))] and nothing stands in for it when
# the feature is on.
PRINTS = {
    "library, default features": "standard error",
    'library, features = ["slog"]': "nowhere",
    "sge (Cargo.toml line 142)": "nowhere",
}

# what each path does with an entity the declaration simply does not mention.
# grant.rs's last loop is the exception; the rest are table.rs and index.rs.
ABSENCE = [
    ("a column not mentioned", "nothing - no DROP COLUMN exists on this path"),
    ("a primary key not restated", "nothing - the !desired_pk.is_empty() clause"),
    ("an index not mentioned", "nothing - only a declared index is compared"),
    ("a trigger not mentioned", "nothing - only a declared trigger is compared"),
    ("a NOT NULL not restated", "DROPPED - the parse default is nullable"),
    ("a grantee not mentioned", "REVOKE, refused as SG-E062 by default"),
]

BAR = "=" * 74


def head(n, text):
    print()
    print(BAR)
    print("PART %d - %s" % (n, text))
    print(BAR)
    print()


def main():
    guarded = [r for r in ROWS if r["code"]]
    unguarded = [r for r in ROWS if not r["code"]]

    head(1, "the refusal set, as the sources carry it")
    print("  code      option guarding it   the change")
    for r in ROWS:
        print("  %-9s %-19s %s" % (r["code"] or "-", r["option"] or "-",
                                   r["change"]))
    print()
    print("  %d destructive outcomes the column and object comparison can" % len(ROWS))
    print("  reach on the PostgreSQL path. %d carry a numbered refusal," % len(guarded))
    print("  %d carries none, and %d distinct options guard the %d:" % (
        len(unguarded), len({r["option"] for r in guarded}), len(guarded)))
    print("    %s." % ", ".join(sorted({r["option"] for r in guarded})))
    print()
    print("  Counted as outcomes, not as statements. The chapter's table")
    print("  counts six distinct destructive STATEMENTS: a type change is one")
    print("  statement under two codes, a REVOKE likewise, and the security")
    print("  mode's DROP POLICY is installed by the mode rather than found by")
    print("  the comparison, so it has no row here.")

    head(2, "the eight fields, and which of them guard anything")
    for name, destructive, what in OPTIONS:
        guards = sorted({r["code"] for r in guarded if r["option"] == name})
        if guards:
            holds = ", ".join(guards)
        elif name == "security":
            holds = "no code - Lsr takes policies off"
        else:
            holds = "no code"
        print("  %-18s %-12s %s" % (name, "destructive" if destructive else "-", holds))
    booleans = [o for o in OPTIONS if o[0] != "security"]
    print()
    print("  %d fields, %d of them booleans." % (len(OPTIONS), len(booleans)))
    print("  %d of the booleans guard a destructive class; %d guard none." % (
        len([o for o in booleans if o[1]]), len([o for o in booleans if not o[1]])))
    print("  So the published summary - seven options, every one of them")
    print("  guarding a destructive class - is wrong twice: the count is")
    print("  %d, and %d of the seven guard nothing destructive." % (
        len(OPTIONS), len([o for o in booleans if not o[1]])))

    head(3, "what without_failfast turns each refusal into")
    for r in guarded:
        print("  %s -> %s" % (r["code"], r["header"]))
        print("      %s" % r["skipped"])
    print()
    print("  And where that block is printed:")
    for build, dest in PRINTS.items():
        print("    %-30s %s" % (build, dest))
    print()
    print("  Each of the five eprintln! calls is under")
    print("  #[cfg(not(feature = \"slog\"))] and nothing replaces it when the")
    print("  feature is on. sge enables it. So through sge, without_failfast")
    print("  does not convert a refusal into a comment block an operator can")
    print("  read: the statements are dropped and NOTHING is printed. The")
    print("  migration succeeds, changes nothing it was asked to change, and")
    print("  says so nowhere.")

    head(4, "the hole, which is the chapter's asymmetry")
    for r in unguarded:
        print("  change:    %s" % r["change"])
        print("  statement: %s" % r["statement"])
        print("  option:    none")
        print("  code:      none")
        print("  fail-fast: never reached - nothing about it is refusable")
        print("  source:    %s" % r["where"])
    print()
    print("  Four counts that do not line up, and that is the finding:")
    print("    destructive outcomes on this path         %d" % len(ROWS))
    print("    numbered refusals                         %d" % len(guarded))
    print("    options that guard one                    %d" %
          len({r["option"] for r in guarded}))
    print("    changes with no option and no code        %d" % len(unguarded))
    print()
    print("  A reader who learns the seven codes has learned the whole")
    print("  refusable set and not the whole destructive set. The one change")
    print("  outside it is the one reachable by writing LESS in the file: a")
    print("  column restated without nullable: false parses as nullable, and")
    print("  nullable against a NOT NULL column is a DROP NOT NULL. The")
    print("  reverse never happens - no SET NOT NULL is generated anywhere -")
    print("  so a declaration cannot put back what one took off.")

    head(5, "and the one path where absence IS a change")
    print("  Six of the seven codes answer an explicitly DIFFERENT")
    print("  declaration: a narrower type, another key, another index, a")
    print("  changed trigger, fewer privileges for a grantee the file names.")
    print("  SG-E062 does not. Its branch is headed, in the source,")
    print('  "Handle grantees that exist in DB but not in YAML (revoke all)":')
    print("  a grantee the declaration never mentions. Absence, on that one")
    print("  path, reads as removal.")
    print()
    for row in ABSENCE:
        print("  %-28s %s" % (row[0], row[1]))
    print()
    print("  Two things keep it from being a data-loss class. with_revoke")
    print("  defaults off, so what arrives is the refusal and not the REVOKE.")
    print("  And the catalogue read excludes the owner's own implicit")
    print("  privileges - the query carries AND grantor != grantee - so only")
    print("  a grant actually made to another role is in the comparison at")
    print("  all. What it does mean is plain: a table with a real GRANT on it")
    print("  and a declaration with no grant: block is a table whose")
    print("  migration stops, by default, on SG-E062. An incremental file")
    print("  that is incremental about columns is not incremental about")
    print("  grants.")

    # the assertions. Each one is a property of the sources above, and a change
    # to the product that breaks one should break this program.
    assert len(ROWS) == 8
    assert len(guarded) == 7
    assert len(unguarded) == 1
    assert len({r["code"] for r in guarded}) == 7, "seven distinct codes"
    assert {r["option"] for r in guarded} == {
        "with_size_cut", "with_index_drop", "with_trigger_drop", "with_revoke"}
    assert len(OPTIONS) == 8, "eight fields, not seven"
    assert len([o for o in OPTIONS if o[0] != "security" and not o[1]]) == 3
    assert unguarded[0]["option"] is None and unguarded[0]["code"] is None
    assert PRINTS['library, features = ["slog"]'] == "nowhere"
    assert all(r["skipped"] and r["header"] for r in guarded)
    # absence: four paths leave it alone, two do not, and that is the shape
    assert len([a for a in ABSENCE if a[1].startswith("nothing")]) == 4
    assert len([a for a in ABSENCE if not a[1].startswith("nothing")]) == 2
    print()
    print("all assertions passed")


if __name__ == "__main__":
    main()
