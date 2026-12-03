#!/usr/bin/env python3
"""What fits in the window a node actually reads.

Two numbers are the product's, and nothing here measures them - they are read
out of ytserv/src/state/sge_worker.rs:

  ROWS_READ   a node's monitor reads the last 200 `yt:` rows of its own history,
              oldest first (`sge_rows`: "order by id desc limit 200")
  CHECKS_KEPT the last 20 checks are kept; an older one's rows go, and its own
              untargeted history row goes with them (CHECKS_KEPT = 20, and the
              `with kept as (...)` statement in `sge_check_finish`)

Everything below is arithmetic over those two and over inputs this program is
given. It models an argument; it exercises no code and reaches no database.
Run it with: python3 window.py
"""

ROWS_READ = 200      # ytserv/src/state/sge_worker.rs, sge_rows
CHECKS_KEPT = 20     # ytserv/src/state/sge_worker.rs, CHECKS_KEPT


def rolls_in_window(rows_per_roll, checks_kept=CHECKS_KEPT):
    """How many of a node's own rolls stay inside the 200 rows it reads."""
    return (ROWS_READ - checks_kept) // rows_per_roll


def merges_before_a_check_is_dropped(checks_per_merge, checks_kept=CHECKS_KEPT):
    """A check's rows survive this many later merges, and no more."""
    if checks_per_merge <= 0:
        return None
    return checks_kept // checks_per_merge


SHAPES = [
    ("a clean roll", 2,
     "the operator's untargeted row, and this node's own row"),
    ("a roll that halted and was retried", 4,
     "the two above, the halt's own row (source halt), and the halted row"),
    ("a roll abandoned and replaced", 6,
     "the two rows of each of the two versions, plus a halt's two"),
]

print("the window a node reads: %d rows; the checks kept: %d"
      % (ROWS_READ, CHECKS_KEPT))
print()
print("rows a roll leaves in ONE node's history, and the rolls that fit:")
print()
print("  %-36s %5s  %5s" % ("shape", "rows", "rolls"))
print("  %-36s %5s  %5s" % ("-" * 36, "-" * 5, "-" * 5))
for name, rows, _why in SHAPES:
    print("  %-36s %5d  %5d" % (name, rows, rolls_in_window(rows)))
print()
for name, rows, why in SHAPES:
    print("  %s = %d: %s" % (name, rows, why))
print()

print("the checks can never take more than %d of the %d rows, whatever a CI does:"
      % (CHECKS_KEPT, ROWS_READ))
print()
print("  %-22s %8s  %10s  %22s"
      % ("checks per merge", "kept", "merges", "rolls still in the window"))
print("  %-22s %8s  %10s  %22s"
      % ("-" * 22, "-" * 8, "-" * 10, "-" * 22))
for k in (1, 2, 3, 5, 10, 20, 40):
    m = merges_before_a_check_is_dropped(k)
    print("  %-22d %8d  %10s  %22d"
          % (k, CHECKS_KEPT, m if m else "<1", rolls_in_window(2)))
print()
print("  the third column is how many later merges a given check's text")
print("  survives; the fourth does not move, which is the point: the cap is on")
print("  the checks, so a CI cannot crowd a roll's rows out of the window.")
print()

worst = ROWS_READ - CHECKS_KEPT
print("what the arithmetic does NOT settle:")
print("  - %d rolls is a ceiling on what a node can still see, not a"
      % rolls_in_window(2))
print("    guarantee: any other writer of `yt:` rows into that history shares")
print("    the same %d rows." % worst)
print("  - nothing here says how long %d rolls is in days." % rolls_in_window(2))
print("  - the row counts per shape are read off the recovery statements, not")
print("    counted on a cluster.")
