#!/usr/bin/env python3
"""09-zero-row-apply - the failure with no symptom.

Chapter 1.09 calls this the most instructive measurement in Part 1:

    at the cheap setting, 298 of 300 applies logged zero rows affected and
    were accepted as success. The nodes never converged. The write was
    acknowledged to the client.

and three things about it:

    it was not a logic error - the statement chain was perfectly sequential;
    with a two-second gap between transactions the same path applied 100%
    correctly; the cause was ordering, and the fix cost nothing.

This is a SIMULATION. There is no database and no network. A dict stands for
a row and a lock stands for the storage engine. What it reproduces is the
MECHANISM: a chain of predicated writes, dispatched with no order among
themselves, where a predicate that matches nothing is not an error.

Run: python3 apply.py
"""

import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

CHAIN = 300            # applies in the chain, as in the measured run
WORKERS = 16
THINK = 0.00002        # the work one apply does before its write: 20 us
GAPS = [0.0, 0.000005, 0.00001, 0.00002, 0.00005, 0.0001, 0.001]


class Copy(object):
    """One node's copy of one row, and the apply path that writes it."""

    def __init__(self):
        self.value = 0
        self.lock = threading.Lock()
        self.applied = 0
        self.zero_row = 0

    def apply(self, expect, new, think):
        """A predicated update: SET value = new WHERE value = expect.

        The read and the write are one atomic step, exactly as PostgreSQL's
        UPDATE is. Nothing here is a race between a check and an act - that
        is a different defect, counted in ../07-the-window/.

        The whole failure is in the return value, and in what the caller
        does with it.
        """
        time.sleep(think)              # the apply's own work before the write
        with self.lock:
            if self.value != expect:
                self.zero_row += 1
                return 0               # UPDATE 0. Not an error.
            self.value = new
            self.applied += 1
            return 1


def run(mode, gap, think=THINK):
    """Dispatch a perfectly sequential chain of 300 predicated updates.

    Read on paper the chain is right: apply i's predicate is apply i-1's new
    value, every time, with no gaps and no repeats.
    """
    copy = Copy()
    chain = [(i, i + 1) for i in range(CHAIN)]

    if mode == "ordered":
        # One consumer, awaited in sequence. Unrelated traffic would stay
        # concurrent; this path does not.
        for expect, new in chain:
            copy.apply(expect, new, think)
            if gap:
                time.sleep(gap)
    else:
        # Every command dispatched concurrently, which is what the measured
        # session did. The applies have no order among themselves.
        with ThreadPoolExecutor(max_workers=WORKERS) as pool:
            futures = []
            for expect, new in chain:
                futures.append(pool.submit(copy.apply, expect, new, think))
                if gap:
                    time.sleep(gap)
            for f in futures:
                f.result()             # the result is read and discarded,
                                       # which is the defect

    return copy


def verdict(copy):
    return "CONVERGED" if copy.value == CHAIN else "DIVERGED"


def main():
    print("chain length: %d applies, each predicated on the previous value"
          % CHAIN)
    print("work per apply before its write: %.0f us" % (THINK * 1e6))
    print("every apply is atomic; the only question is the ORDER they run in")
    print("")
    print("%-11s %10s %7s %8s %9s %7s %12s %10s" %
          ("dispatch", "gap", "gap/work", "applied", "zero-row", "errors",
           "final value", "verdict"))
    print("-" * 82)

    rows = {}
    for mode in ("concurrent", "ordered"):
        for gap in GAPS:
            copy = run(mode, gap)
            rows[(mode, gap)] = copy
            print("%-11s %8.0f us %7.2f %8d %9d %7d %12d %10s" %
                  (mode, gap * 1e6, gap / THINK, copy.applied, copy.zero_row,
                   0, copy.value, verdict(copy)))
        print("")

    c0 = rows[("concurrent", 0.0)]
    c_slow = rows[("concurrent", GAPS[-1])]
    o0 = rows[("ordered", 0.0)]

    print("the three things the chapter says about it")
    print("-" * 82)
    print("1. IT IS NOT A LOGIC ERROR.")
    print("   The chain is the same %d statements in every row above. Each"
          % CHAIN)
    print("   predicate matches the previous new value exactly. Read on")
    print("   paper, the code is right - and %d of %d applies matched nothing."
          % (c0.zero_row, CHAIN))
    print("")
    print("2. IT PASSES AT HUMAN SPEED.")
    print("   concurrent, no gap:            %3d zero-row of %d"
          % (c0.zero_row, CHAIN))
    print("   concurrent, %.0f us gap:      %3d zero-row of %d"
          % (GAPS[-1] * 1e6, c_slow.zero_row, CHAIN))
    print("   Any test run by hand passes. Any demo passes. It fails on the")
    print("   day traffic arrives, which is the day there is most to lose.")
    print("")
    print("   And the gap/work column says WHY two seconds was enough in the")
    print("   measured run. The defect needs applies to overlap, so it")
    print("   disappears as soon as the interval between them exceeds the")
    print("   work one apply does - here around a ratio of 1. A gap of two")
    print("   seconds against a transaction taking 8.71 ms is a ratio of")
    print("   230, which is not a careful margin. It is three orders of")
    print("   magnitude past the threshold, which is exactly why nobody")
    print("   found this by hand.")
    print("")
    print("3. THE CAUSE IS ORDERING AND THE FIX COSTS NOTHING.")
    print("   ordered, no gap:               %3d zero-row of %d, %s"
          % (o0.zero_row, CHAIN, verdict(o0)))
    print("   One ordered consumer, awaited in sequence. Same statements,")
    print("   same atomicity, same predicates. The measured run went from")
    print("   298 of 300 to 0 of 300 the same way.")
    print("")
    print("AND THE REASON IT HAS NO SYMPTOM")
    print("-" * 82)
    print("   errors, every row above: 0.")
    print("   A statement that affects zero rows is not an error. It is a")
    print("   statement that affected zero rows. The client was told the")
    print("   write succeeded, because on the originating node it did.")
    print("")
    print("   Final value %d instead of %d: %d applies silently lost, with"
          % (c0.value, CHAIN, CHAIN - c0.value))
    print("   nothing in any log to count them by.")

    if o0.zero_row or verdict(o0) != "CONVERGED":
        print("")
        print("UNEXPECTED: an ordered chain cannot lose an apply. If this")
        print("prints, the simulation is wrong, not the chapter.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
