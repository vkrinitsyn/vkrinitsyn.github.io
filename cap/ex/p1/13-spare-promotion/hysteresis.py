#!/usr/bin/env python3
"""13-spare-promotion - why two thresholds, and who measures the gap.

Chapter 1.13 §The two thresholds, and why they differ:

    Spare becomes a full member    its gap is within HALF the lag budget
    A full member becomes Spare    its gap has exceeded THE WHOLE budget

    "A single threshold would flap: a node sitting exactly at the line would
    be promoted, demoted and promoted again, and each transition changes the
    denominator a write is counted against."

That is a claim with a number behind it, so this program produces the number.
Three parts: how much a single threshold flaps, what the width of the gap
between the two buys and costs, and why the leader measures the gap instead
of asking the node.

This is a SIMULATION. No cluster. The gap is a mean-reverting random walk
rather than a real apply queue, so every figure below is about the SHAPE of
the rule and not about this or any cluster's behaviour.

Run: python3 hysteresis.py
"""

import random
import sys

TICKS = 20000
SEED = 20261129

# The whole lag budget, in whatever unit the gap is measured in. Only ratios
# to this number mean anything here.
BUDGET = 1.0

# How hard the walk is pulled back to its mean, and how far it wanders. A
# node's gap is not a free random walk: falling behind makes the catch-up pull
# harder, and keeping up leaves nothing to pull.
PULL = 0.08
NOISE = 0.10


def walk(mean, ticks, rng):
    """A gap that hovers around `mean`, never negative."""
    g = mean
    out = []
    for _ in range(ticks):
        g += (mean - g) * PULL + rng.gauss(0.0, NOISE)
        if g < 0.0:
            g = 0.0
        out.append(g)
    return out


def run_rule(gaps, promote_at, demote_at, start_spare=True):
    """Apply a promote/demote rule to a gap series.

    Returns (transitions, ticks_as_spare). A single threshold is the case
    promote_at == demote_at.
    """
    spare = start_spare
    transitions = 0
    as_spare = 0
    for g in gaps:
        if spare:
            if g <= promote_at:
                spare = False
                transitions += 1
        else:
            if g > demote_at:
                spare = True
                transitions += 1
        if spare:
            as_spare += 1
    return transitions, as_spare


def part1():
    print("PART 1: how much does a single threshold flap?")
    print("-" * 74)
    print("%d ticks at each mean gap, seed %d." % (TICKS, SEED))
    print("Both rules are asked the same question - is this node a full")
    print("member - over the same gap series.")
    print("")
    print("%14s %22s %22s %12s"
          % ("mean gap", "one threshold", "two thresholds", "ratio"))
    print("%14s %22s %22s %12s"
          % ("", "(at the budget)", "(half / whole)", ""))

    for factor in (0.3, 0.5, 0.75, 1.0, 1.5):
        rng = random.Random(SEED + int(factor * 1000))
        gaps = walk(BUDGET * factor, TICKS, rng)
        one, _ = run_rule(gaps, BUDGET, BUDGET)
        two, _ = run_rule(gaps, BUDGET * 0.5, BUDGET)
        ratio = ("%.1fx" % (one / two)) if two else "-"
        print("%14s %22d %22d %12s"
              % ("%.2f budget" % factor, one, two, ratio))

    print("")
    print("Each of those transitions changes the denominator a write is")
    print("counted against. The row to look at is 1.00 - the node sitting")
    print("exactly at the line, which is the case the chapter names.")
    print("")


def part2():
    print("PART 2: what the width between the thresholds buys, and costs")
    print("-" * 74)
    print("Demotion stays at the whole budget. Promotion moves. At each")
    print("width, a node hovering exactly at the budget:")
    print("")
    print("%18s %16s %18s %18s"
          % ("promote at", "transitions", "ticks as Spare", "share as Spare"))

    rng_master = random.Random(SEED)
    gaps = walk(BUDGET, TICKS, random.Random(SEED + 1000))
    del rng_master

    for f in (1.0, 0.9, 0.75, 0.5, 0.25, 0.1):
        t, s = run_rule(gaps, BUDGET * f, BUDGET)
        print("%18s %16d %18d %17.1f%% %s"
              % ("%.2f budget" % f, t, s, 100.0 * s / len(gaps),
                 "<- shipped" if f == 0.5 else ""))

    print("")
    print("Both columns are the trade-off, and neither is free. A narrow gap")
    print("flaps; a wide one keeps a node that is in fact keeping up out of")
    print("the quorum, so the cluster carries the node and does not count it.")
    print("Half is a choice on that curve, not a derivation.")
    print("")
    print("Read the Spare share with the scenario in mind, though. This node")
    print("is hovering EXACTLY at the whole budget, so a rule that keeps it")
    print("out about nine ticks in ten is not paying too much - it is")
    print("answering correctly about a node that is, on average, at the")
    print("limit. The column is the price of the width, and the width is")
    print("what buys the fall from 2,612 transitions to 184.")
    print("")
    print("And a transition is not merely a logged event. Each one moves the")
    print("set of parties a write is counted against, so a flapping node")
    print("makes every table's write latency a function of something")
    print("unrelated to the write.")
    print("")


def part3():
    print("PART 3: who measures the gap")
    print("-" * 74)
    print("The chapter: the leader measures a node's age from its own ring of")
    print("closed subterms rather than asking each node to estimate its own")
    print("lateness, because a node that is behind is the node least able to")
    print("say how far behind it is - its own view is missing exactly the")
    print("writes in question.")
    print("")
    print("Modelled as: the node can see some fraction of its own gap and")
    print("reports that. Promotion is then decided on the report.")
    print("")
    print("%16s %18s %22s %18s"
          % ("node can see", "promotions", "promoted while past",
             "worst true gap"))
    print("%16s %18s %22s %18s"
          % ("", "", "the WHOLE budget", "when promoted"))

    # Demotion stays the leader's, on the true gap, in every row. Only the
    # PROMOTION decision changes hands - which is the narrowest version of
    # the question and so the fairest one.
    for visible in (1.0, 0.8, 0.6, 0.4, 0.2):
        gaps = walk(BUDGET * 0.9, TICKS, random.Random(SEED + 7))
        spare = True
        promotions = 0
        bad = 0
        worst = 0.0
        for g in gaps:
            reported = g * visible
            if spare:
                if reported <= BUDGET * 0.5:
                    spare = False
                    promotions += 1
                    if g > BUDGET:
                        bad += 1
                    worst = max(worst, g)
            else:
                if g > BUDGET:
                    spare = True
        print("%15.0f%% %18d %22d %18.2f"
              % (visible * 100, promotions, bad, worst))

    print("")
    print("The first row is the leader's measurement: it has every closed")
    print("subterm, so it sees the whole gap. The rows below it are the node")
    print("answering for itself, and the third column is the failure - a node")
    print("admitted to the quorum while past the budget it was supposed to be")
    print("within. Not because anybody lied: because the writes it has not")
    print("received are the writes it cannot count.")
    print("")
    print("And the line is exactly where the arithmetic puts it. Promotion")
    print("is at half the budget, so a node that can see at least half of")
    print("its own gap still reports something above half when it is past")
    print("the whole - the 60%% row is safe and the 40%% row is not. Which is")
    print("a thin thing to hang a quorum on, because the fraction a node can")
    print("see is not a tunable: it is whatever happened to be missing.")
    print("")
    print("So the measurement is made by the one participant that has them")
    print("all, and that is a property of where the number comes from rather")
    print("than of how carefully anybody implements the comparison.")
    print("")


def part4():
    print("PART 4: one state, three ways in, one way out")
    print("-" * 74)
    print("What the model above does NOT contain, and why that matters more")
    print("than the numbers:")
    print("")
    print("  three ways into Spare    joining and copying; falling behind")
    print("                           past the whole budget; an operator")
    print("                           parking the node deliberately")
    print("  one way out              catching up past half the budget,")
    print("                           which the leader grants")
    print("")
    print("Only the second way in and the one way out are thresholds, so only")
    print("those two are simulated here. There is no partial state and no")
    print("'almost caught up', which is the property that makes the state")
    print("machine small enough to reason about - and small enough that a")
    print("two-line rule is the whole of it.")
    print("")
    print("Two facts from the chapter that no threshold can supply:")
    print("")
    print("  * Gaps are pulled whatever the node's own state. Jepsen finding")
    print("    24 was a Spare that never caught up, because the routine that")
    print("    pulls missing writes skipped nodes not marked up - including")
    print("    the Spare doing the catching up. Without that rule the")
    print("    promotion threshold is unreachable and the simulation above")
    print("    describes a node that never leaves.")
    print("  * A write to a table a node has not finished copying blocks for")
    print("    a bounded period and then returns for the application to")
    print("    retry. Neither waiting without limit nor succeeding on an")
    print("    incomplete table, which are the two easy wrong answers.")


def main():
    part1()
    part2()
    part3()
    part4()

    # The assertion rather than a printed claim: with the shipped thresholds,
    # a node whose gap never exceeds the whole budget is never demoted, and
    # one whose gap never falls within half is never promoted.
    calm = walk(BUDGET * 0.2, 2000, random.Random(SEED + 11))
    calm = [min(g, BUDGET * 0.99) for g in calm]
    t, s = run_rule(calm, BUDGET * 0.5, BUDGET, start_spare=False)
    assert t == 0, ("a node inside the budget was demoted", t)

    late = [BUDGET * 1.2] * 2000
    t, s = run_rule(late, BUDGET * 0.5, BUDGET, start_spare=True)
    assert t == 0 and s == len(late), ("a node past the budget was promoted",
                                       t, s)
    return 0


if __name__ == "__main__":
    sys.exit(main())
