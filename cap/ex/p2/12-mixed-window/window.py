#!/usr/bin/env python3
# A model of the mixed window's write rule. No database, no cluster, no network.
#
# It models ONE rule and nothing else, the rule the cluster decided on
# 2026-10-12: a member never drops a column it does not have. A row carries
# every column of the node it was written on, so an INSERT from a node that has
# migrated names the new column - even a nullable one the application never
# sets - and a member that lacks it refuses the statement. The commit needs the
# party, so the write fails.
#
# What this program is NOT: it does not run the product, it does not open a
# socket, and its wording is its own rather than any server's. It is evidence
# about the argument of the chapter, not about the code. The two invariants it
# checks are the ones `32_schema_change.sh` asserts against a real cluster.
#
# Run: python3 window.py        (no arguments, no environment, deterministic)

LEADER = "n1"
MEMBERS = ["n1", "n2", "n3"]
# the origin first, then the followers, the leader last
ROLL = ["n2", "n3", "n1"]
# what the table starts as, on every member
BASE = ["id", "v", "code"]
# what the roll adds: one nullable column the application never sets
NEW = "note"

W = 62


def line(ch="-"):
    print(ch * W)


class Party:
    """Every member's column list, and every member's rows."""

    def __init__(self):
        self.cols = {m: list(BASE) for m in MEMBERS}
        self.rows = {m: {} for m in MEMBERS}
        self.failed = []     # (id, tick, origin, [members that refused])
        self.committed = []  # (id, tick, origin)

    def migrate(self, node):
        """DDL on one node only: it does not travel on the replication path."""
        self.cols[node].append(NEW)

    def insert(self, tick, origin, rid, value):
        # a row carries every column of the node it was written on
        named = list(self.cols[origin])
        refused = [m for m in MEMBERS if set(named) - set(self.cols[m])]
        if refused:
            # the commit needs the party: nothing is left behind anywhere
            self.failed.append((rid, tick, origin, refused))
            return named, refused
        for m in MEMBERS:
            self.rows[m][rid] = value
        self.committed.append((rid, tick, origin))
        return named, []


def shape(p, node):
    return "+".join(p.cols[node])


def offer_round(p, tick, label, rid):
    """One write from every origin in turn, which is the asymmetry itself."""
    print("%-26s | %-6s | %-9s | %s" % (label, "origin", "names", "outcome"))
    for origin in MEMBERS:
        rid += 1
        named, refused = p.insert(tick, origin, rid, "w%d@%s" % (rid, origin))
        outcome = "commits on all 3"
        if refused:
            outcome = "fails: %s lack%s %s" % (
                ",".join(refused), "" if len(refused) > 1 else "s", NEW)
        print("%-26s | %-6s | %-9s | %s" % (
            "", origin, "%d col" % len(named), outcome))
    return rid


def main():
    p = Party()
    print("the mixed window, one nullable column, a party of 3")
    print("leader %s, roll order %s, the column added: %s (nullable)"
          % (LEADER, " then ".join(ROLL), NEW))
    line("=")

    rid = 0
    tick = 0
    rid = offer_round(p, tick, "before the roll", rid)
    line()

    for node in ROLL:
        tick += 1
        print("tick %d: alter table sc_t add column %s   on %s only"
              % (tick, NEW, node))
        p.migrate(node)
        for m in MEMBERS:
            print("        %s: %s" % (m, shape(p, m)))
        label = "window: %d of 3 migrated" % tick
        if tick == len(ROLL):
            label = "window closed: 3 of 3"
        rid = offer_round(p, tick, label, rid)
        line()

    roll_end = tick
    tick += 1
    rid = offer_round(p, tick, "after the roll", rid)
    line("=")

    # ---- the two invariants 32_schema_change.sh asserts on a real cluster ----
    print("writes offered %d, committed %d, failed %d"
          % (rid, len(p.committed), len(p.failed)))

    ids_failed = {r[0] for r in p.failed}
    left = sorted(i for i in ids_failed
                  for m in MEMBERS if i in p.rows[m])
    print("I1 a failed write left no row on any member ....... %s"
          % ("PASS" if not left else "FAIL %s" % left))

    late = [r for r in p.failed if r[1] > roll_end]
    print("I2 nothing failed once every node had the change .. %s"
          % ("PASS" if not late else "FAIL %s" % late))

    missing = [(i, m) for (i, _, _) in p.committed
               for m in MEMBERS if i not in p.rows[m]]
    print("I3 every committed write is on every member ....... %s"
          % ("PASS" if not missing else "FAIL %s" % missing))
    line("=")

    # ---- the asymmetry, read off the run above ----
    print("the asymmetry, by origin:")
    for origin in MEMBERS:
        f = len([r for r in p.failed if r[2] == origin])
        c = len([r for r in p.committed if r[2] == origin])
        print("  %s: %d committed, %d failed" % (origin, c, f))
    print("an origin that has migrated fails while any member has not;")
    print("an origin that has not names only columns every member has.")


if __name__ == "__main__":
    main()
