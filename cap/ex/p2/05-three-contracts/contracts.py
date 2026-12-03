#!/usr/bin/env python3
# 05-three-contracts - three answers to "may this file be edited after it ran",
# and what a half-applied script meets on its second attempt.
#
# Self-contained: no database, no sge, no network, no arguments. It models six
# rules read out of the sources and named in the README, and it is evidence
# about the argument - that one directory holds three mutability contracts, and
# that the same edit means three different things - never about the product's
# code.
#
#   python3 contracts.py
#
# Every claim it prints is an assertion below it. A rule transcribed wrongly
# makes a part of the output wrong; the assertions are what makes that visible.

W = 72


def head(t):
    print()
    print("=" * W)
    print(t)
    print("=" * W)
    print()


# ----------------------------------------------------------------- the rules
#
# R1 the deployed set is the history rows with ok true, keyed by
#    source_type || version                     [dbm_log.rs, the select]
# R2 a file whose key is in that set and whose checksum matches is skipped
# R3 a key in the set with a different checksum: V and P are refused with
#    checksum on and passed over with it off; anything else runs
# R4 an S file is compared with the database on every run, with no history
#    gate at all                                [lib.rs, deploy_all_schemas]
# R5 a failed script is logged with ok false, so by R1 it is not deployed and
#    the next run re-executes it from the first line of the file
# R6 a V file runs under psql --single-transaction unless its first line says
#    --single-transaction=false, or the run says --version_transaction

SKIP, RUN, REFUSE = "not run again", "runs", "SGE-E305"


def decide(kind, in_history_ok, same_checksum, checksum_opt):
    """What deploy() does with one file. R1 to R4."""
    if kind == "S":
        return RUN                                     # R4
    if not in_history_ok:
        return RUN                                     # R1: never, or failed
    if same_checksum:
        return SKIP                                    # R2
    if kind in ("V", "P"):                             # R3
        return REFUSE if checksum_opt else SKIP
    return RUN


head("PART 1 - one directory, one gesture, three meanings")

print("  A directory with four prefixes in it, all of version 1.0, all")
print("  already deployed and recorded ok. Now edit one file and migrate")
print("  again, changing nothing else.\n")

rows = [
    ("P1_0__fn.sql", "P", True),
    ("V1_0__add.sql", "V", True),
    ("R1_0__code.sql", "R", True),
    ("S1_0__schema.yaml", "S", True),
]
print("  file                 edited  --checksum=yes   --checksum=no")
print("  -------------------  ------  ---------------  ---------------")
for src, kind, _ in rows:
    on = decide(kind, True, False, True)
    off = decide(kind, True, False, False)
    print(("  %-19s  yes     %-15s  %-15s" % (src, on, off)).rstrip())
print()
print("  and the same four files with nothing edited:")
print()
for src, kind, _ in rows:
    print(("  %-19s  no      %-15s  %-15s" % (
        src, decide(kind, True, True, True),
        decide(kind, True, True, False))).rstrip())

assert decide("V", True, False, True) == REFUSE
assert decide("P", True, False, True) == REFUSE
assert decide("V", True, False, False) == SKIP
assert decide("R", True, False, True) == RUN
assert decide("R", True, True, True) == SKIP
assert decide("S", True, True, True) == RUN

print("""
  Three contracts, read down the column:

    P and V   immutable. An edit is an error with the check on, and
              with the check off it is not an error and not a
              deployment either - the file is passed over. Turning
              the check off does not make the edit take effect.
    R         re-runnable. The edit IS the deployment: a changed
              checksum is the trigger, an unchanged one is not.
    S         compared every run. Editing it is how it is used at
              all, and it is read again whether it changed or not.

  The fourth line of the second table is the one to keep: an S file
  with nothing edited still runs. There is no history gate on it.""")

head("PART 2 - the same diff, three times, in review")

print("  A reviewer opening one commit sees three one-file diffs that look")
print("  alike and mean these three different things:\n")
print("  a changed V   a mistake, unless the checksum check is off - and")
print("                then it is a line of SQL that will never run")
print("  a changed R   a deployment, now, of whatever the body says")
print("  a changed S   a request whose effect depends on the database it")
print("                meets, and which is re-evaluated on every run\n")
print("  Nothing in the file name, the diff or the history distinguishes")
print("  the three. The prefix does, and the prefix is one letter.")

head("PART 3 - a script that opted out, and failed partway")

# A V file whose first line is `-- --single-transaction=false`, so psql runs
# its statements one at a time. Three statements; the second one fails.
#
# Unguarded, statement 1 is `ALTER TABLE t ADD COLUMN a int`. Guarded, it is
# the same with IF NOT EXISTS. PostgreSQL has ADD COLUMN IF NOT EXISTS and no
# IF EXISTS form of ALTER COLUMN - which is why only one of the three
# statements below can be guarded at all.


def run_file(stmts, db, single_transaction):
    """One psql invocation. Returns (reached, applied_now, db)."""
    before = dict(db)
    done = []
    for name, guarded, applies in stmts:
        if applies(db):
            db[name] = True
            done.append(name)
        elif guarded:
            done.append(name + " (already there, skipped)")
        else:
            if single_transaction:
                db.clear()
                db.update(before)                      # all of it rolled back
            return done, name, db
    return done, None, db


def alter(col):
    return lambda db: col not in db


STMTS_RAW = [
    ("add a", False, alter("add a")),
    ("set not null on b", False, lambda db: False),     # fails: b has nulls
    ("add c", False, alter("add c")),
]
STMTS_GUARDED = [
    ("add a", True, alter("add a")),
    ("set not null on b", False, lambda db: False),
    ("add c", True, alter("add c")),
]

for label, stmts in (("WITHOUT the guards", STMTS_RAW),
                     ("WITH the guards", STMTS_GUARDED)):
    print("  %s, --single-transaction=false in the first line:" % label)
    db = {}
    for attempt in (1, 2):
        done, failed, db = run_file(stmts, db, single_transaction=False)
        print("    attempt %d: %s" % (attempt, ", ".join(done) or "nothing"))
        print("               stopped at: %s" % failed)
        print("               the table now has: %s" % (
            ", ".join(sorted(db)) or "nothing"))
    print()

print("  The first attempt is the same either way: one statement")
print("  committed, the file stopped at the second. The difference is the")
print("  SECOND attempt. Unguarded, it stops at statement 1 - EARLIER")
print("  than it stopped before, on work it did itself. Guarded, it")
print("  reaches the same statement 2 it reached last time, which is the")
print("  most a re-run can honestly promise.\n")

done1, failed1, _ = run_file(STMTS_RAW, {"add a": True}, False)
assert done1 == [] and failed1 == "add a", (done1, failed1)
done2, failed2, _ = run_file(STMTS_GUARDED, {"add a": True}, False)
assert failed2 == "set not null on b", (done2, failed2)

print("  And the same file WITHOUT the opt-out, so psql runs it in one")
print("  transaction - the default:")
db = {}
for attempt in (1, 2):
    done, failed, db = run_file(STMTS_RAW, db, single_transaction=True)
    print("    attempt %d: stopped at %s, the table has: %s" % (
        attempt, failed, ", ".join(sorted(db)) or "nothing"))
print()
print("  Nothing is committed, so nothing is half done, so the second")
print("  attempt meets exactly what the first one met. The guards buy")
print("  nothing here. They are the price of the opt-out, not of SQL.")

db = {}
_, f1, db = run_file(STMTS_RAW, db, True)
assert db == {} and f1 == "set not null on b"

head("PART 4 - why the script runs again at all")

print("  A failed script is logged with ok = false. The deployed set is")
print("  read from the history with `and ok` in its where clause, so a")
print("  failed row is not in it, so the file is not recorded as done:\n")
print("  %-28s %-14s %s" % ("history row", "in deployed set", "next run"))
print("  %-28s %-14s %s" % ("-" * 28, "-" * 14, "-" * 8))
for ok in (True, False):
    row = "V1_0__half.sql, ok = %s" % str(ok).lower()
    print("  %-28s %-14s %s" % (
        row, "yes" if ok else "no",
        decide("V", ok, True, True)))
print()
print("  That is the mechanism behind the practice, and it is the same")
print("  mechanism whether the file opted out or not. What the opt-out")
print("  changes is only whether there is committed work for the re-run")
print("  to trip over.")

assert decide("V", False, True, True) == RUN
assert decide("V", True, True, True) == SKIP

head("PART 5 - the three contracts and the one practice")

print("  prefix  edited after it ran            re-runnable SQL needed")
print("  ------  -----------------------------  ----------------------")
print("  P       error, or passed over          yes, it can be retried")
print("  V       error, or passed over          yes, it can be retried")
print("  R       runs again, every time         yes, it runs again")
print("  S       compared again, every run      not SQL at all")
print()
print("  One directory, four files, four different answers to the same")
print("  question, and one practice - write SQL that is safe to run")
print("  twice - that the tool asks for and tests nowhere.")

print()
print("all assertions passed")
print()
