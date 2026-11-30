#!/usr/bin/env python3
"""12-election-denominator - at most one, and what breaks it.

Chapter 1.12 §Electing one, and only one. The guarantee is arithmetic, so it
can be proved by enumeration rather than asserted: for every way of cutting a
cluster into pieces, how many pieces hold a majority?

The answer is at most one - as long as every piece is counting the same
denominator. The second half of this program is what happens when they are
not, which is the part worth taking away: the guarantee is not in the
inequality, it is in the roster.

This is a SIMULATION. No cluster, no messages, no timeouts. It computes who
COULD elect, not who would - a side that holds a majority may still fail to
elect for reasons this program knows nothing about. That direction is safe:
it over-counts leaders, so a proof that at most one is possible is not
weakened by it.

Run: python3 quorum.py
"""

import itertools
import sys


def majority_of(roster):
    """Votes needed: strictly more than half of the roster."""
    return roster // 2 + 1


def splits(nodes):
    """Every way of cutting `nodes` into two non-empty sides.

    Node 0 is pinned to the first side so each cut is counted once.
    """
    rest = nodes[1:]
    for r in range(len(rest) + 1):
        for combo in itertools.combinations(rest, r):
            a = [nodes[0]] + list(combo)
            b = [n for n in rest if n not in combo]
            if b:
                yield a, b


def partitions(nodes):
    """Every way of cutting `nodes` into any number of non-empty pieces."""
    if len(nodes) == 1:
        yield [list(nodes)]
        return
    first, rest = nodes[0], nodes[1:]
    for groups in partitions(rest):
        for i in range(len(groups)):
            yield groups[:i] + [[first] + groups[i]] + groups[i + 1:]
        yield [[first]] + groups


def main():
    print("PART 1: the threshold, by cluster size")
    print("-" * 68)
    print("%6s %10s %14s %28s"
          % ("nodes", "majority", "can lose", "worst even/odd split"))
    for n in range(2, 10):
        need = majority_of(n)
        can_lose = n - need
        if n % 2 == 0:
            note = "%d-%d elects NOBODY" % (n // 2, n // 2)
        else:
            note = "%d-%d always elects one" % (need, n - need)
        print("%6d %10d %14d %28s" % (n, need, can_lose, note))
    print("")
    print("Four nodes need three votes and tolerate one loss - the same as")
    print("three nodes, for the cost of a fourth machine. An even size buys")
    print("no extra tolerance and adds the 2-2 split, which elects nobody.")
    print("That is the whole argument for odd cluster sizes, and it is")
    print("arithmetic rather than taste.")
    print("")

    print("PART 2: every two-way cut of a five-node cluster")
    print("-" * 68)
    nodes = list("ABCDE")
    roster = len(nodes)
    need = majority_of(roster)
    print("roster = %d, so a side needs %d votes" % (roster, need))
    print("")
    print("%-16s %-16s %8s %8s %10s"
          % ("side 1", "side 2", "votes 1", "votes 2", "leaders"))
    worst = 0
    for a, b in splits(nodes):
        va, vb = len(a), len(b)
        elect = (1 if va >= need else 0) + (1 if vb >= need else 0)
        worst = max(worst, elect)
        print("%-16s %-16s %8d %8d %10d"
              % ("".join(a), "".join(b), va, vb, elect))
    print("")
    print("maximum leaders over every cut: %d" % worst)
    print("")

    print("PART 3: every cut into ANY number of pieces, for 3 to 7 nodes")
    print("-" * 68)
    print("%6s %12s %14s %16s"
          % ("nodes", "cuts tried", "max leaders", "cuts with none"))
    overall = 0
    for n in range(3, 8):
        ns = list("ABCDEFG")[:n]
        need = majority_of(n)
        tried = 0
        mx = 0
        none = 0
        for groups in partitions(ns):
            tried += 1
            e = sum(1 for g in groups if len(g) >= need)
            mx = max(mx, e)
            if e == 0:
                none += 1
        overall = max(overall, mx)
        print("%6d %12d %14d %16d" % (n, tried, mx, none))
    print("")
    print("Over every cut of every size from 3 to 7 nodes, the maximum")
    print("number of pieces that can elect is %d. Not a bound that was"
          % overall)
    print("tested on the likely cases - every case.")
    print("")
    print("And the 'cuts with none' column is the honest other half: the")
    print("guarantee is that at most one side elects, which includes the")
    print("outcome where nobody does. A cluster cut into pieces none of")
    print("which holds a majority stops taking writes, and that is the")
    print("correct behaviour rather than a failure of it - chapter 01")
    print("trade-off, arriving as a refusal.")
    print("")

    print("PART 4: the same arithmetic with a stale roster")
    print("-" * 68)
    print("Two nodes were added last week. Side 2 never saw the roster")
    print("change, so it is still counting 3 where side 1 counts 5.")
    print("")
    print("%-16s %-16s %10s %10s %10s %10s %9s"
          % ("side 1", "side 2", "counts 1", "needs 1", "counts 2",
             "needs 2", "leaders"))
    brain = 0
    for a, b in splits(nodes):
        r1, r2 = 5, 3                      # side 2's roster is stale
        n1, n2 = majority_of(r1), majority_of(r2)
        elect = (1 if len(a) >= n1 else 0) + (1 if len(b) >= n2 else 0)
        if elect > 1:
            brain += 1
        print("%-16s %-16s %10d %10d %10d %10d %9s"
              % ("".join(a), "".join(b), r1, n1, r2, n2,
                 str(elect) + ("  <-- SPLIT BRAIN" if elect > 1 else "")))
    print("")
    print("%d of the cuts above elect TWO leaders." % brain)
    print("")
    print("Nothing is wrong with the inequality. Each side applied it")
    print("correctly to the roster it had. A three-node side holding 3 of a")
    print("believed 5 is a majority, and a two-node side holding 2 of a")
    print("believed 3 is also a majority, and both are right.")
    print("")
    print("So the guarantee does not live in the arithmetic. It lives in")
    print("every node agreeing on the DENOMINATOR, which is the roster -")
    print("chapter 13's subject, and the reason a roster change is itself a")
    print("cluster decision rather than a configuration edit.")
    print("")
    print("It is also why this chapter's section on what went wrong, and")
    print("what closed it, is about the roster and not the vote count.")

    if worst > 1 or overall > 1:
        print("")
        print("UNEXPECTED: two sides cannot both hold a majority of the")
        print("same roster. If this prints, the enumeration is wrong.")
        return 1
    if brain == 0:
        print("")
        print("UNEXPECTED: part 4 is supposed to produce split brain.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
