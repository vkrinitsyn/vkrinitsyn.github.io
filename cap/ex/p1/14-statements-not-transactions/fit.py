#!/usr/bin/env python3
"""14-statements-not-transactions - the shape of the bill, re-derived.

Chapter 1.14 §What the accounting says to do, first row:

    Make transactions entity-shaped, not statement-shaped - cost is ~11 ms
    fixed plus ~10.7 ms per statement, so one statement added costs nearly
    as much as the entire two-phase commit.

Chapter 24 gives the points that fit came from: 22.70 ms for one statement,
39.31 for two, 44.08 for three, and says "the fixed part is the two phases".
Chapter 14 reaches the same conclusion from the other direction, through its
per-stage table.

This program does the arithmetic of both directions and compares them. It is
not a measurement: every number entering it is published in the book, and the
only new things here are the fits and the differences. A fit of three points
is also not much of a fit, which is one of the findings.

Run: python3 fit.py
"""

import sys

# ---------------------------------------------------------------- the inputs
# Chapter 24, the three measured transaction times by statement count.
POINTS = [(1, 22.70), (2, 39.31), (3, 44.08)]

# Chapter 24's published fit of those points.
PUBLISHED = (11.0, 10.7)        # (fixed ms, per-statement ms)

# Chapter 14's per-stage table, in ms. Per write statement, then the two
# per-transaction stages.
STAGES = {
    #                      save   checkin  set_data  fanout  prepare  complete
    "nodes=0":            (0.16,  0.12,    0.03,     0.00,   0.00,    0.09),
    "half, local leader": (3.26,  0.27,    0.04,     2.95,   3.62,    4.10),
    "half, remote leader":(5.44,  2.50,    0.28,     2.64,   3.05,    5.11),
}

# Chapter 14, the two-statement transaction measured end to end in the
# remote-leader session.
ORIGIN_WAITED_TWO_STATEMENTS = 19.50


def least_squares(points):
    n = len(points)
    mx = sum(x for x, _ in points) / n
    my = sum(y for _, y in points) / n
    sxy = sum((x - mx) * (y - my) for x, y in points)
    sxx = sum((x - mx) ** 2 for x, _ in points)
    slope = sxy / sxx
    return my - slope * mx, slope


def part1():
    print("PART 1: the three points, and what they say on their own")
    print("-" * 72)
    print("%12s %14s %18s" % ("statements", "measured ms", "marginal ms"))
    prev = None
    for n, t in POINTS:
        marginal = "-" if prev is None else "%.2f" % (t - prev)
        print("%12d %14.2f %18s" % (n, t, marginal))
        prev = t
    print("")
    first, second = POINTS[1][1] - POINTS[0][1], POINTS[2][1] - POINTS[1][1]
    print("The second statement cost %.2f ms. The third cost %.2f."
          % (first, second))
    print("That is a factor of %.1f between two marginal costs that a linear"
          % (first / second))
    print("model has to average, so the straight line below is a SUMMARY of")
    print("three points and not a curve fitted to many. Worth saying out")
    print("loud before any of its coefficients are quoted.")
    print("")


def part2():
    print("PART 2: fits of those three points")
    print("-" * 72)
    ls_fixed, ls_slope = least_squares(POINTS)
    # Two cruder readings, both of which a reader might do by hand.
    span_slope = (POINTS[2][1] - POINTS[0][1]) / (POINTS[2][0] - POINTS[0][0])
    one_fixed = POINTS[0][1] - span_slope

    print("%34s %12s %16s" % ("", "fixed ms", "per statement"))
    print("%34s %12.2f %16.2f"
          % ("least squares over all three", ls_fixed, ls_slope))
    print("%34s %12.2f %16.2f"
          % ("first-to-last slope, then n=1", one_fixed, span_slope))
    print("%34s %12.2f %16.2f"
          % ("as published", PUBLISHED[0], PUBLISHED[1]))
    print("")
    print("The per-statement figure is solid: %.2f and %.2f against the"
          % (ls_slope, span_slope))
    print("published %.1f, which is the same number three ways."
          % PUBLISHED[1])
    print("")
    print("The fixed part is not. Neither reading gives %.0f: the slope-and-"
          % PUBLISHED[0])
    print("one-point reading gives %.1f and least squares %.1f, and both are"
          % (one_fixed, ls_fixed))
    print("above it. Chapter 24 says the fixed part is the two phases, and")
    print("chapter 14's table puts those at %.2f ms - lower still."
          % (STAGES["half, remote leader"][4]
             + STAGES["half, remote leader"][5]))
    print("")
    print("%.0f sits between the two phases' %.2f and the fits' %.1f-%.1f,"
          % (PUBLISHED[0],
             STAGES["half, remote leader"][4] + STAGES["half, remote leader"][5],
             one_fixed, ls_fixed))
    print("which is a reasonable thing for a planning figure to do and is")
    print("worth labelling as such rather than as either of the two.")
    print("")


def part3():
    print("PART 3: chapter 14's direction - the stages, added up")
    print("-" * 72)
    print("Three stages are per statement and two are per transaction, so the")
    print("per-stage table IS a fixed-plus-variable model. Stated that way:")
    print("")
    print("%22s %14s %18s %16s"
          % ("configuration", "fixed ms", "per statement ms",
             "2 statements"))
    for label, (save, _ci, _sd, _fo, prep, comp) in STAGES.items():
        fixed = prep + comp
        print("%22s %14.2f %18.2f %16.2f"
              % (label, fixed, save, fixed + 2 * save))
    print("")
    remote = STAGES["half, remote leader"]
    predicted = remote[4] + remote[5] + 2 * remote[0]
    print("The last column against the measurement. Chapter 14 reports the")
    print("origin waiting %.2f ms for a two-statement transaction in the"
          % ORIGIN_WAITED_TWO_STATEMENTS)
    print("remote-leader session; the stages predict %.2f, which is %.1f%%"
          % (predicted,
             100.0 * (ORIGIN_WAITED_TWO_STATEMENTS - predicted)
             / ORIGIN_WAITED_TWO_STATEMENTS))
    print("low. The per-stage table and the end-to-end measurement agree.")
    print("")
    print("So the two directions give the same per-statement answer in")
    print("DIFFERENT SESSIONS and on different absolute scales:")
    print("")
    print("  chapter 24's points      %5.2f ms per statement" % 10.69)
    print("  chapter 14's stages      %5.2f ms per statement  (remote leader)"
          % remote[0])
    print("  chapter 14's stages      %5.2f ms per statement  (local leader)"
          % STAGES["half, local leader"][0])
    print("")
    print("A factor of two between the first two, and the chapter says why:")
    print("the figures come from two sessions, with absolute numbers that")
    print("differ for that reason alone. What survives is the comparison")
    print("inside each session, which is the next part.")
    print("")


def part4():
    print("PART 4: the claim that actually matters, under every fit")
    print("-" * 72)
    print("The decision is not about the coefficients. It is:")
    print("")
    print("    one statement added costs nearly as much as the entire")
    print("    two-phase commit")
    print("")
    print("So the ratio to check is per-statement cost against prepare plus")
    print("complete. Under every set of numbers in the book:")
    print("")
    print("%32s %12s %12s %10s"
          % ("", "per stmt", "the 2PC", "ratio"))

    ls_fixed, ls_slope = least_squares(POINTS)
    rows = [
        ("ch24, least squares", ls_slope, ls_fixed),
        ("ch24, as published", PUBLISHED[1], PUBLISHED[0]),
        ("ch14 stages, local leader",
         STAGES["half, local leader"][0],
         STAGES["half, local leader"][4] + STAGES["half, local leader"][5]),
        ("ch14 stages, remote leader",
         STAGES["half, remote leader"][0],
         STAGES["half, remote leader"][4] + STAGES["half, remote leader"][5]),
    ]
    # nodes=0 is left out on purpose: there is no two-phase commit at that
    # level - prepare is 0.00 ms - so the ratio would be one rounding error
    # divided by another. The claim is about what a party costs.
    lo = hi = None
    for label, per, twopc in rows:
        r = per / twopc
        lo = r if lo is None else min(lo, r)
        hi = r if hi is None else max(hi, r)
        print("%32s %12.2f %12.2f %9.2fx" % (label, per, twopc, r))

    print("")
    print("(nodes=0 is absent on purpose: there is no two-phase commit at")
    print("that level, so the ratio would be one rounding error over")
    print("another. The claim is about what having a party costs.)")
    print("")
    print("The ratio runs from %.2f to %.2f. A statement added costs between"
          % (lo, hi))
    print("about two fifths and the whole of the two-phase commit, whichever")
    print("numbers are used - and \"nearly as much as\" is the right way to")
    print("say that. It is the sentence the chapter turns into advice.")
    print("")
    print("Which is the useful lesson about the fit: the intercept is the")
    print("coefficient nobody should plan against, and the conclusion drawn")
    print("from it does not depend on it. Three points cannot pin an")
    print("intercept, and they did not need to.")
    print("")
    print("WHAT TO MEASURE INSTEAD, if you have a cluster: measure.sh runs")
    print("the same one-, two- and three-statement transactions against your")
    print("own, many times rather than once, and re-runs this fit on the")
    print("result. Replace POINTS at the top of this file and run it again.")


def main():
    part1()
    part2()
    part3()
    part4()

    # The assertions: the per-statement figure is reproducible from the
    # published points, and the conclusion holds under all of them.
    _, slope = least_squares(POINTS)
    assert abs(slope - PUBLISHED[1]) < 0.05, slope
    span = (POINTS[2][1] - POINTS[0][1]) / (POINTS[2][0] - POINTS[0][0])
    assert abs(span - PUBLISHED[1]) < 0.05, span
    for label in ("half, local leader", "half, remote leader"):
        save, _c, _s, _f, prep, comp = STAGES[label]
        assert 0.3 < save / (prep + comp) < 1.1, (label, save, prep, comp)
    return 0


if __name__ == "__main__":
    sys.exit(main())
