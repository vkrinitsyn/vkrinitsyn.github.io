#!/usr/bin/env python3
"""07-the-window - what check-then-act actually costs, counted.

Chapter 1.07 claims the window between a check and an act "cannot be closed by
making the check faster, or by retrying, or by checking again after the insert."
Three claims. This program races two sign-ups for one e-mail address a thousand
times per cell and counts what each strategy leaves behind.

This is a SIMULATION. There is no database. A list stands for a table and a
threading.Lock stands for the storage engine's own serialisation point. The
percentages are a property of this program on this machine; they are not
PostgreSQL's numbers. What transfers is the SHAPE - which strategies can leave
a wrong row count and which cannot.

The simulation is deliberately KINDER than reality in three ways, and the
README says so: withdrawing a row is instant, every read is perfectly fresh,
and nothing fails except where a strategy asks it to.

  naive         check, gap, insert
  recheck       check, gap, insert, look again, withdraw our own duplicate
  recheck-gap   the same, but the recheck's own read and act are two steps
  retry         withdraw and start over, up to five attempts
  retry-crash   the same, but one racer in ten dies after inserting
  guarded       check and insert as one indivisible step (the constraint)

recheck and recheck-gap are the pair worth reading together. They are the same
strategy. The only difference is whether the recheck's read and the withdrawal
it decides on are allowed to come apart - which is the original defect, one
level down.

Run: python3 window.py
"""

import random
import sys
import threading
import time

ROUNDS = 1000
RACERS = 2
GAPS = [0.0, 0.00005, 0.0005]          # seconds between the check and the act
CRASH_RATE = 0.10
EMAIL = "alice@example.com"


class Store(object):
    """A table. With a unique index on it only when guarded is true."""

    def __init__(self, guarded):
        self.rows = []                  # (email, owner)
        self.lock = threading.Lock()    # the serialisation point
        self.guarded = guarded
        self.refused = 0

    def find(self, email):
        with self.lock:
            return [r for r in self.rows if r[0] == email]

    def insert(self, email, owner):
        """The act. When guarded, the check happens INSIDE the write."""
        if not self.guarded:
            with self.lock:
                self.rows.append((email, owner))
            return True
        with self.lock:
            if any(r[0] == email for r in self.rows):
                self.refused += 1
                return False            # 23505: duplicate key value
            self.rows.append((email, owner))
            return True

    def withdraw(self, email, owner):
        with self.lock:
            self.rows = [r for r in self.rows
                         if not (r[0] == email and r[1] == owner)]

    def count(self, email):
        return len(self.find(email))


class Crashed(Exception):
    """A racer that stopped existing between its insert and its clean-up."""


def sign_up(store, owner, gap, strategy, start, sync, stats, rnd):
    start.wait()
    attempts = 0
    try:
        while True:
            attempts += 1
            if store.find(EMAIL):               # the CHECK
                stats["refused_by_check"] += 1
                return
            time.sleep(gap)                     # the WINDOW
            if not store.insert(EMAIL, owner):  # the ACT
                stats["refused_by_store"] += 1
                return

            if strategy == "retry-crash" and rnd.random() < CRASH_RATE:
                stats["crashed"] += 1
                raise Crashed()

            if strategy == "naive" or strategy == "guarded":
                return

            if strategy == "recheck-gap":
                try:
                    sync.wait(timeout=2.0)      # look at the same instant
                except threading.BrokenBarrierError:
                    pass
            else:
                time.sleep(gap)

            seen = store.count(EMAIL)           # the recheck's own CHECK

            if strategy == "recheck-gap":
                time.sleep(gap)                 # ... and its own WINDOW

            if seen <= 1:
                return
            store.withdraw(EMAIL, owner)        # its ACT: our row, not theirs
            stats["withdrew"] += 1
            if strategy == "recheck" or strategy == "recheck-gap":
                return                          # told the caller it failed
            if attempts >= 5:
                stats["gave_up"] += 1
                return
            # retry: run the whole thing again - the same race, once more
    except Crashed:
        pass
    finally:
        stats["attempts"] += attempts
        sync.abort()    # never leave the other racer waiting on a dead thread


def run(strategy, gap, seed):
    guarded = (strategy == "guarded")
    stats = {"refused_by_check": 0, "refused_by_store": 0, "withdrew": 0,
             "gave_up": 0, "crashed": 0, "attempts": 0}
    duplicate = zero = 0
    rnd = random.Random(seed)
    for _ in range(ROUNDS):
        store = Store(guarded)
        start = threading.Barrier(RACERS)
        sync = threading.Barrier(RACERS)
        threads = [threading.Thread(target=sign_up,
                                    args=(store, n, gap, strategy, start,
                                          sync, stats, rnd))
                   for n in range(RACERS)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        n = store.count(EMAIL)
        if n > 1:
            duplicate += 1
        elif n == 0:
            zero += 1
    return duplicate, zero, stats


def pct(n):
    return "%6.2f%%" % (100.0 * n / ROUNDS)


STRATEGIES = ("naive", "recheck", "recheck-gap", "retry", "retry-crash",
              "guarded")


def main():
    print("rounds per cell: %d   racers per round: %d" % (ROUNDS, RACERS))
    print("the crash draw is seeded, the thread interleaving is not, so the")
    print("percentages move by a point or two between runs. The pattern of")
    print("which cells are wrong does not move.")
    print("")
    print("%-13s %9s %10s %10s %10s %9s" %
          ("strategy", "gap", "duplicate", "zero rows", "one row", "attempts"))
    print("-" * 66)
    res = {}
    for strategy in STRATEGIES:
        for i, gap in enumerate(GAPS):
            dup, zero, stats = run(strategy, gap, 20261129 + i)
            one = ROUNDS - dup - zero
            print("%-13s %7.0f us %10s %10s %10s %9d" %
                  (strategy, gap * 1e6, pct(dup), pct(zero), pct(one),
                   stats["attempts"]))
            res.setdefault(strategy, []).append((dup, zero, stats))
        print("")

    def total(strategy, i):
        return sum(c[i] for c in res[strategy])

    span = ROUNDS * len(GAPS)
    print("the three claims, one at a time")
    print("-" * 66)
    print("1. A FASTER CHECK DOES NOT CLOSE IT.")
    print("   naive duplicated %d of %d rounds at a %.0f us gap," %
          (res["naive"][-1][0], ROUNDS, GAPS[-1] * 1e6))
    print("   and %d of %d with NO gap at all - the window is not the sleep,"
          % (res["naive"][0][0], ROUNDS))
    print("   it is the fact that the check and the act are two steps.")
    print("")
    print("2. CHECKING AGAIN AFTER THE INSERT DOES NOT CLOSE IT.")
    print("   recheck     left %d duplicated, %d with no account at all."
          % (total("recheck", 0), total("recheck", 1)))
    print("   recheck-gap left %d duplicated, %d with no account at all."
          % (total("recheck-gap", 0), total("recheck-gap", 1)))
    print("   Same strategy. The only difference is whether the recheck's own")
    print("   read and the withdrawal it decides on are allowed to come")
    print("   apart. The repair for check-then-act is check-then-act, so it")
    print("   inherits the defect - and trades a duplicate account for no")
    print("   account, which is the worse of the two to find in a support")
    print("   queue. recheck looks correct here only because this machine")
    print("   happens to run its read and its delete without interruption.")
    print("")
    print("3. RETRYING DOES NOT CLOSE IT.")
    print("   retry       left %d duplicated, %d empty, using %d attempts for"
          % (total("retry", 0), total("retry", 1),
             sum(c[2]["attempts"] for c in res["retry"])))
    print("               %d rounds of work." % span)
    print("   retry-crash left %d duplicated after %d racer(s) died between"
          % (total("retry-crash", 0),
             sum(c[2]["crashed"] for c in res["retry-crash"])))
    print("               the insert and the clean-up.")
    print("   Retry reaches the right count here only because this program")
    print("   withdraws instantly, reads a perfectly fresh value and does not")
    print("   fail. Remove the last of those three and the duplicate is")
    print("   permanent: nothing is left running that knows it owes a delete.")
    print("")
    print("THE CONSTRAINT")
    print("-" * 66)
    print("   guarded left %d duplicated and %d empty over %d rounds."
          % (total("guarded", 0), total("guarded", 1), span))
    print("   %d write(s) were refused by the store itself. That refusal is"
          % sum(c[2]["refused_by_store"] for c in res["guarded"]))
    print("   the whole mechanism, and handling it is the whole cost.")
    print("   It is also the only column above with nothing to tune.")
    if total("guarded", 0) or total("guarded", 1):
        print("")
        print("UNEXPECTED: guarded cannot fail by construction. If this")
        print("prints, the simulation is wrong, not the chapter.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
