#!/usr/bin/env python3
"""10-dual-write-window - every crash point, enumerated.

Chapter 1.10 makes an absolute claim:

    There is no sequence of two independent commits with the property that
    either both happen or neither does.

An absolute claim is the kind you can test exhaustively rather than sample.
This program takes five strategies for writing one business change to two
stores, and for each one kills the process at EVERY step boundary in turn -
including not at all. There is no randomness and no sampling: if a strategy
survives every crash point here, it survives.

This is a SIMULATION. Two dicts stand for a database and a search index.
A commit is atomic within its own store and nothing is atomic across the
two, which is the one property the claim is about.

Run: python3 dual_write.py
"""

import sys

ORDER = 42
PAID = "paid"
UNPAID = "unpaid"


class Store(object):
    """One store with its own atomic commit and its own durable log."""

    def __init__(self, name, initial):
        self.name = name
        self.value = initial
        self.log = []

    def commit(self, value):
        self.value = value
        self.log.append(value)


class World(object):
    def __init__(self):
        self.db = Store("database", UNPAID)
        self.ix = Store("index", UNPAID)
        self.outbox = []            # rows, atomic with self.db only
        self.observable_wrong = 0   # steps during which a wrong state was live

    # -- operations ---------------------------------------------------
    def commit_db(self):
        self.db.commit(PAID)

    def commit_ix(self):
        self.ix.commit(PAID)

    def commit_db_and_outbox(self):
        """ONE commit. The business change and the record that an event is
        owed are rows in the same database, so they cannot come apart."""
        self.db.commit(PAID)
        self.outbox.append({"order": ORDER, "state": PAID, "sent": False})

    def deliver(self):
        for row in self.outbox:
            if not row["sent"]:
                self.ix.commit(row["state"])
                row["sent"] = True

    def undo_db(self):
        """A compensating action. Not a rollback: a new, visible event."""
        self.db.commit(UNPAID)

    def fail_ix(self):
        """The index write is attempted and refused. Nothing is written."""
        pass

    # -- the question -------------------------------------------------
    def owed(self):
        return any(not r["sent"] for r in self.outbox)

    def recover(self):
        """What a restarted system can do with what is durable.

        The outbox worker finds its row and delivers. Nothing else has
        anything to find, which is the chapter's "invisible after the fact".
        """
        if self.owed():
            self.deliver()
            return "worker delivered the outbox row"
        return "nothing to recover from"

    def verdict(self):
        if self.db.value == self.ix.value:
            return "consistent"
        return "SPLIT"


STRATEGIES = {
    # the plain dual write, both ways round
    "a-then-b":      ["commit_db", "commit_ix"],
    "b-then-a":      ["commit_ix", "commit_db"],

    # the one people reach for next: try the second write again
    "a-then-b-retry": ["commit_db", "fail_ix", "commit_ix"],

    # and the one after that: undo the first if the second fails
    "a-then-undo":    ["commit_db", "fail_ix", "undo_db"],

    # the outbox: ONE commit, then delivery, which is allowed to be late
    "outbox":         ["commit_db_and_outbox", "deliver"],
}

ORDERED = ["a-then-b", "b-then-a", "a-then-b-retry", "a-then-undo", "outbox"]


def run(strategy, crash_after):
    """Execute the strategy, stopping after `crash_after` operations."""
    w = World()
    steps = STRATEGIES[strategy]
    for i, op in enumerate(steps):
        if i >= crash_after:
            break
        getattr(w, op)()
    at_crash = (w.db.value, w.ix.value, w.verdict())
    recovery = w.recover()
    return w, at_crash, w.verdict(), recovery


def main():
    print("one business change - order %d is paid - written to two stores" % ORDER)
    print("every crash point enumerated, no sampling")
    print("")

    summary = {}
    for strategy in ORDERED:
        steps = STRATEGIES[strategy]
        print("%s   (%d step%s)"
              % (strategy, len(steps), "" if len(steps) == 1 else "s"))
        print("  %-22s %-8s %-8s %-10s %-10s %-18s %s"
              % ("crash after", "database", "index", "at crash", "recovered",
                 "database saw", "note"))

        bad = 0
        visible = 0
        for k in range(len(steps) + 1):
            w, at_crash, after, recovery = run(strategy, k)
            db_at, ix_at, before = at_crash
            where = "nothing" if k == 0 else (
                "all of it" if k == len(steps) else steps[k - 1])
            note = ""
            if before == "SPLIT" and after == "consistent":
                note = recovery
            elif after == "SPLIT":
                note = "no durable record of the intent"
                bad += 1
            saw = " -> ".join(w.db.log) if w.db.log else "(nothing)"
            if len(w.db.log) > 1:
                visible += 1
            print("  %-22s %-8s %-8s %-10s %-10s %-18s %s"
                  % (where, db_at, ix_at, before, after, saw, note))

        summary[strategy] = (bad, len(steps) + 1, visible)
        print("")

    print("the claim, checked")
    print("-" * 70)
    print("%-16s %14s %14s %22s"
          % ("strategy", "crash points", "left SPLIT",
             "wrong state published"))
    for strategy in ORDERED:
        bad, total, visible = summary[strategy]
        print("%-16s %14d %14d %22d" % (strategy, total, bad, visible))
    print("")

    print("1. NO ORDERING HELPS.")
    print("   a-then-b and b-then-a both leave a split. Reversing two")
    print("   independent commits moves which store is wrong; it does not")
    print("   remove the point between them.")
    print("")
    print("2. NO RETRY HELPS.")
    print("   a-then-b-retry adds a step and therefore adds a crash point.")
    print("   A retry closes the window where the second write FAILS. It")
    print("   cannot close the window where the retrier dies, because the")
    print("   thing that knew a retry was owed was the process.")
    print("")
    print("3. COMPENSATION DOES NOT HELP, AND COSTS MORE.")
    w, before, after, _ = run("a-then-undo", 2)
    print("   a-then-undo still leaves a split - crash before the undo and")
    print("   the database says %s with nothing to correct it." % w.db.value)
    print("   And when it DOES run, the undo is a new visible event: the")
    print("   order was paid and then unpaid. Between those two commits the")
    print("   wrong state was real, and anything that read it acted on it.")
    print("   Compensation is not rollback - chapter 10 saga section, and")
    print("   chapter 03 from the observer's side.")
    print("")
    print("4. THE OUTBOX IS NOT A DUAL WRITE.")
    print("   It has one commit. Every crash point leaves either nothing")
    print("   written, or the change written WITH a durable row saying the")
    print("   event is owed - which a restarted worker finds and delivers.")
    print("   The disagreement is still there at the moment of the crash;")
    print("   what is different is that it is RECOVERABLE, because the")
    print("   critical part was put back inside a database transaction.")
    print("")
    print("   That is the narrower and more interesting thing the chapter")
    print("   says the outbox demonstrates. It does not show that an")
    print("   application can carry the guarantee. It shows what carrying it")
    print("   requires: one commit.")

    if summary["outbox"][0] != 0:
        print("")
        print("UNEXPECTED: the outbox has one commit and cannot end split")
        print("after recovery. If this prints, the simulation is wrong.")
        return 1
    if any(summary[s][0] == 0 for s in ORDERED if s != "outbox"):
        print("")
        print("UNEXPECTED: a two-commit strategy with no split contradicts")
        print("the chapter. If this prints, read the strategy again - it has")
        print("probably stopped being a dual write.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
