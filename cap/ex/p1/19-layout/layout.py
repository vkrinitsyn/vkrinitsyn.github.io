#!/usr/bin/env python3
# 19-layout/layout.py - the four decisions in the layout surface, each one
# tested against the case it was made for.
#
# Simulated: a self-contained program over a synthetic key sequence. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter lists four decisions inside the layout format and says they are
# worth more than the format. Three of the four are checkable on a key
# sequence and a few hundred lines, and the fourth is a statement about where
# code runs:
#
#   1  the partition set covers the whole integer line
#   2  a boundary is the next bucket's first key, never this bucket's maximum
#   3  it is not the repair's frame sweep
#   4  the handler runs the scan off the serial path
#
# The case all of them were made for is a GAPPY key sequence, which is what a
# cluster's identity columns actually look like - chapter 12's numbers are
# issued in blocks, so a table's keys are dense inside a block and absent
# between blocks. A rule that is right on 1..n and wrong on a gappy sequence
# is a rule that passes its tests and loses rows in production.
#
#   Run: python3 layout.py

# --- the key sequence ------------------------------------------------------
#
# Five blocks of a hundred keys, each block starting ten thousand apart. That
# is the shape a cluster number generator produces: a node takes a block,
# fills it, takes another.

# (first key, how many) - five blocks, different sizes, irregular strides.
# A node takes a block, fills some of it, takes another; blocks are issued
# per node and per term, so neither the size nor the spacing is regular.
BLOCKS = [(1, 200), (10001, 50), (10501, 300), (50000, 20), (90000, 430)]
KEYS = sorted(start + i for start, count in BLOCKS for i in range(count))

LOW_SENTINEL = "-inf"
HIGH_SENTINEL = "+inf"


def split_ordered(keys, n, unbounded=True, boundary="next_min"):
    """The ordered split: n partitions of equal ROW COUNT, with bounds.

    `unbounded`  first partition unbounded below, last unbounded above
    `boundary`   "next_min"  a boundary is the next bucket's first key
                 "this_max"  a boundary is this bucket's maximum
    """
    out = []
    total = len(keys)
    for i in range(n):
        lo_i = i * total // n
        hi_i = (i + 1) * total // n - 1
        bucket = keys[lo_i:hi_i + 1]
        lo = bucket[0]
        hi = bucket[-1]
        nxt = keys[hi_i + 1] if hi_i + 1 < total else None
        if boundary == "next_min":
            upper = nxt                       # exclusive, the next first key
        else:
            upper = hi + 1                    # exclusive, this maximum + 1
        if upper is None:
            # The last bucket has no next key. A min-to-max plan closes at
            # the observed maximum; an unbounded plan is about to open it
            # again below, and the difference between those two lines is
            # decision one.
            upper = hi + 1
        if unbounded:
            if i == 0:
                lo = None                     # unbounded below
            if i == n - 1:
                upper = None                  # unbounded above
        out.append({"i": i, "lo": lo, "upper": upper, "min": bucket[0],
                    "max": bucket[-1], "rows": len(bucket)})
    return out


def where_clause(p, col="id"):
    if p["lo"] is None and p["upper"] is None:
        return "true"
    if p["lo"] is None:
        return "%s < %d" % (col, p["upper"])
    if p["upper"] is None:
        return "%s >= %d" % (col, p["lo"])
    return "%s >= %d and %s < %d" % (col, p["lo"], col, p["upper"])


def selects(p, key):
    if p["lo"] is not None and key < p["lo"]:
        return False
    if p["upper"] is not None and key >= p["upper"]:
        return False
    return True


def covered_by(plan, key):
    return [p["i"] for p in plan if selects(p, key)]


bar = "=" * 76
print()
print(bar)
print("1. the plan, at four partitions and at eight")
print(bar)
print()
print("  %d keys in %d blocks of %s," % (len(KEYS), len(BLOCKS),
                                        ", ".join(str(c)
                                                  for _s, c in BLOCKS)))
print("  irregularly spaced from %d to %d - the shape a block-issuing"
      % (KEYS[0], KEYS[-1]))
print("  number generator produces.")
print()
for n in (4, 8):
    plan = split_ordered(KEYS, n)
    print("  %d partitions:" % n)
    print("  %4s %12s %12s %7s %9s  %s"
          % ("#", "min", "max", "rows", "width", "where"))
    print("  " + "-" * 70)
    for p in plan:
        width = (p["upper"] - p["lo"]) if (p["lo"] is not None
                                           and p["upper"] is not None) else None
        print("  %4d %12d %12d %7d %9s  %s"
              % (p["i"], p["min"], p["max"], p["rows"],
                 width if width is not None else "unbounded",
                 where_clause(p)))
    print()

print("  Two things to read off those tables.")
print()
plan4 = split_ordered(KEYS, 4)
plan8 = split_ordered(KEYS, 8)
rows = [p["rows"] for p in plan4]
widths = [(p["upper"] - p["lo"]) for p in plan8
          if p["lo"] is not None and p["upper"] is not None]
print("  The ROW COUNTS are equal by construction: %s at four." % rows)
print("  The KEY WIDTHS are not. At eight partitions the six bounded ones")
print("  are %s," % widths)
print("  a ratio of %.0fx between the widest and the narrowest."
      % (max(widths) / min(widths)))
print()
print("  That is the whole reason the split is an ordered scan rather than")
print("  arithmetic on the minimum and the maximum. Dividing the key RANGE")
print("  into %d gives partitions whose row counts differ by orders of" % 4)
print("  magnitude on a sequence like this:")
print()
lo, hi = KEYS[0], KEYS[-1]
step = (hi - lo + 1) / 4.0
print("  %4s %14s %14s %9s" % ("#", "from", "to", "rows"))
print("  " + "-" * 46)
by_range = []
for i in range(4):
    a = int(lo + i * step)
    b = int(lo + (i + 1) * step)
    cnt = sum(1 for k in KEYS if a <= k < b or (i == 3 and k == hi))
    by_range.append(cnt)
    print("  %4d %14d %14d %9d" % (i, a, b, cnt))
print()
print("  equal-count split:  %s" % rows)
print("  equal-range split:  %s" % by_range)
print()
print("  One of those partitions is EMPTY and one holds %d of the %d rows."
      % (max(by_range), len(KEYS)))
print()
print("  The second is cheap - two aggregates - and it is the wrong answer")
print("  for any planner that is going to schedule the slices, because the")
print("  slices are the thing being balanced. The chapter states the cost of")
print("  the first plainly: a full index scan, the same price the repair's")
print("  sweep pays, which is why a planner should cache the layout for the")
print("  life of a query rather than ask per fragment.")

print()
print(bar)
print("2. decision one: the whole integer line, or only what was there")
print(bar)
print()
print("The chapter: slicing the observed minimum to maximum would be correct")
print("only for the instant it was planned, because a row inserted outside")
print("that range afterwards falls into no partition and the query returns")
print("fewer rows WITH NO ERROR ANYWHERE.")
print()
unbounded = split_ordered(KEYS, 4, unbounded=True)
bounded = split_ordered(KEYS, 4, unbounded=False)
print("  Four keys arriving after the plan was made:")
print()
print("  %12s %22s %22s" % ("new key", "unbounded plan", "min-to-max plan"))
print("  " + "-" * 60)
lost = 0
for key in (0, -5, KEYS[-1] + 1, KEYS[-1] + 10000):
    a = covered_by(unbounded, key)
    b = covered_by(bounded, key)
    if not b:
        lost += 1
    print("  %12d %22s %22s"
          % (key,
             "partition %d" % a[0] if a else "NOWHERE",
             "partition %d" % b[0] if b else "NOWHERE"))
print()
print("  %d of 4 fall outside the min-to-max plan, and 0 of 4 fall outside" % lost)
print("  the unbounded one. A key below the old minimum and a key above the")
print("  old maximum are both ordinary: one is a backfill, the other is")
print("  every insert from now on.")
print()
print("  And the failure mode is the reason this is decision number one. The")
print("  row exists, the partition plan is complete and self-consistent, and")
print("  the sum of the partitions is less than the table. Nothing raises.")

print()
print(bar)
print("3. decision two: the boundary is the NEXT bucket's first key")
print(bar)
print()
print("The chapter: the split function reports both, and the keys strictly")
print("between one bucket's maximum and the next one's minimum are real and")
print("addressable - with a gappy identity sequence that interval is wide.")
print()
next_min = split_ordered(KEYS, 4, boundary="next_min")
this_max = split_ordered(KEYS, 4, boundary="this_max")
print("  the two boundary rules, four partitions:")
print()
print("  %4s %14s %14s %16s" % ("#", "max of bucket", "next min", "gap width"))
print("  " + "-" * 54)
gap_total = 0
for a, b in zip(next_min, this_max):
    if a["upper"] is None:
        print("  %4d %14d %14s %16s" % (a["i"], a["max"], "unbounded", "-"))
        continue
    gap = a["upper"] - (a["max"] + 1)
    gap_total += gap
    print("  %4d %14d %14d %16d" % (a["i"], a["max"], a["upper"], gap))
print()
print("  %d keys sit in those gaps - addressable, legal, and in no partition"
      % gap_total)
print("  at all if the boundary is cut at this bucket's maximum.")
print()
print("  Which rows actually get lost? Only ones written later, so the test")
print("  is to write into the gaps and see where they land:")
print()
in_gap = []
zero_width = 0
for a in next_min:
    if a["upper"] is None:
        continue
    if a["upper"] - (a["max"] + 1) < 1:
        zero_width += 1          # no key strictly inside: the rules agree
        continue
    in_gap.append((a["max"] + 1 + a["upper"]) // 2)
print("  %12s %22s %22s" % ("new key", "next-min boundary", "this-max boundary"))
print("  " + "-" * 60)
lost2 = 0
for key in in_gap:
    x = covered_by(next_min, key)
    y = covered_by(this_max, key)
    if not y:
        lost2 += 1
    print("  %12d %22s %22s"
          % (key,
             "partition %d" % x[0] if x else "NOWHERE",
             "partition %d" % y[0] if y else "NOWHERE"))
print()
print("  %d of %d lost under the this-max rule, 0 of %d under the next-min"
      % (lost2, len(in_gap), len(in_gap)))
print("  rule - and %d of the %d boundaries had no gap to probe at all,"
      % (zero_width, zero_width + len(in_gap)))
print("  because the split fell inside a block.")
print("  On a dense sequence - 1, 2, 3, ... - the two rules agree")
print("  exactly, every gap is of width zero, and no test distinguishes")
print("  them. That is why the decision is worth writing down: it is")
print("  invisible until the keys are issued in blocks, and in this cluster")
print("  they always are.")

print()
print(bar)
print("4. overlaps and holes: the property the plan must have")
print(bar)
print()
print("A partition plan is only useful if every key lands in exactly one")
print("partition. Two ways to fail, and they are not symmetrical - an")
print("overlap double-counts and a hole silently under-counts.")
print()
PROBES = ([-10**6, 0] + KEYS + in_gap
          + [KEYS[-1] + 1, 10**6, KEYS[-1] + 10**5])
print("  %-34s %8s %8s %8s" % ("plan", "probes", "holes", "overlaps"))
print("  " + "-" * 62)
checks = []
for label, plan in (("unbounded, next-min boundary", next_min),
                    ("unbounded, this-max boundary", this_max),
                    ("min-to-max, next-min boundary", bounded),
                    ("8 partitions, as shipped",
                     split_ordered(KEYS, 8))):
    holes = sum(1 for k in PROBES if len(covered_by(plan, k)) == 0)
    overs = sum(1 for k in PROBES if len(covered_by(plan, k)) > 1)
    checks.append((label, holes, overs))
    print("  %-34s %8d %8d %8d" % (label, len(PROBES), holes, overs))
print()
print("  No plan here overlaps, which is the easy half - consecutive")
print("  half-open intervals cannot. Both of the chapter's decisions are")
print("  about HOLES, and holes are the failure that returns a smaller")
print("  answer instead of an error.")

print()
print(bar)
print("5. the two decisions this file cannot test")
print(bar)
print()
print("* IT IS NOT THE REPAIR'S FRAME SWEEP. The repair folds a hash per row")
print("  to build checksums; the layout runs the same ordered split with")
print("  minimum, maximum and count only. Both are a full index scan and")
print("  only one of them hashes - which is a statement about two code")
print("  paths and is not something a model can check. What this file can")
print("  say is that nothing in parts 1 to 4 needed a hash, which is the")
print("  same observation from the outside.")
print("* THE HANDLER RUNS THE SCAN OFF THE SERIAL PATH. With the default")
print("  settings the state machine's consumer is strictly serial, so an")
print("  ordered full index scan run inline would stall every cluster")
print("  commit behind it. The caller still waits for its answer; the state")
print("  machine does not. That is scheduling, and it needs the cluster -")
print("  plan.sql is where it would be observed, by timing a layout request")
print("  against concurrent commits.")
print()
print("And the refusals, which are the part of the surface a reader is most")
print("likely to meet:")
print()
print("* A table with no single integer primary key is told so and given the")
print("  HASH EXPRESSION that would slice it anyway - with the caveat that")
print("  the hash is stable only within one PostgreSQL major version. A")
print("  cluster mid-upgrade would slice inconsistently, which is chapter")
print("  11's mixed-version window arriving somewhere nobody expected it.")
print("* An unsynced table is pointed at the placement surface instead.")
print()
print("Neither refusal is modelled here. Both are in plan.sql as the shape")
print("of what to run.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* The key sequence is synthetic. Five blocks of unequal size at")
print("  irregular strides, chosen because that is the shape chapter 12's")
print("  block issue produces - not measured from any table. An even")
print("  sequence of evenly spaced blocks makes the equal-range split")
print("  accidentally correct, which is worth knowing if you reuse this")
print("  file: the first version of it had exactly that flaw and part 1")
print("  reported a 1x width ratio.")
print("* The split is this file's implementation of the chapter's")
print("  description, not the product's. Equal row counts, half-open")
print("  intervals, unbounded ends: each is the chapter's own word, and the")
print("  format - header, bounds, estimates, filter, ignored columns,")
print("  stability window, sharded flag - is not reproduced, because the")
print("  chapter says the decisions are worth more than the format.")
print("* Row ESTIMATES are exact counts here. The real surface estimates,")
print("  and an estimate that is wrong in a gappy region is a different")
print("  subject from a bound that is wrong.")
print("* Nothing here executes a partition. The chapter is explicit that")
print("  the surface describes and does not execute, and that running the")
print("  slices is an external engine's job - Part 2's subject.")
print("* The cost is quoted, not measured: a full index scan. No timing")
print("  appears in this file and none could without a cluster.")
print()

# --- assertions ------------------------------------------------------------
# equal row counts, unequal widths - the point of an ordered split
assert len(set(rows)) == 1, rows
assert max(widths) / min(widths) > 50, widths
# the equal-range split is genuinely wrong on this sequence: one empty
# partition and one holding half the table
assert min(by_range) == 0, by_range
assert max(by_range) > len(KEYS) / 3, by_range

# decision one: the min-to-max plan loses every key outside the old range
assert lost == 4 and all(covered_by(unbounded, k)
                         for k in (0, -5, KEYS[-1] + 1))

# decision two: the this-max rule loses every key in a gap, next-min loses none
assert lost2 == len(in_gap) and lost2 >= 1, (lost2, in_gap)
for k in in_gap:
    assert len(covered_by(next_min, k)) == 1

# no plan overlaps; exactly the two faulty plans have holes
assert all(o == 0 for _l, _h, o in checks), checks
assert [h > 0 for _l, h, _o in checks] == [False, True, True, False], checks
print("all assertions hold.")
print()
