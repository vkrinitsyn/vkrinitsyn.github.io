#!/usr/bin/env python3
# 21-column-owner/owner.py - one strategy, three spellings, and the copy count
# nobody declared.
#
# Simulated: a model of declarative placement over a six-node fixture. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter:
#
#   The column names the owner: a column's value IS the owner - a zone name, a
#   full node identifier, or a short identifier prefix. The application, or the
#   schema's own semantics, already knows where a row belongs, and the column
#   carries that fact.
#
#   The non-owner policy says what a node that does not own a row does with it:
#   reject the outsider, or consume the outsider. The second narrows nothing.
#
#   Placement is enforced at party scoping, the leader's write gate and the
#   apply. What is deliberately missing is a fourth point, at the origin: a
#   node knows its own identity but not the live ring the leader maintains. The
#   cost is a round trip to learn that a write was misrouted.
#
# Four things to get at. What each spelling costs in copies, which is not a
# property of the strategy and reads like one. What "narrows nothing" is as a
# number. What the missing fourth point costs, counted rather than conceded.
# And one case the chapter does not cover at all.
#
#   Run: python3 owner.py

ZONES = {"eu": ["n1", "n2"], "us": ["n3", "n4"], "hub": ["n5"]}
NODES = ["n1", "n2", "n3", "n4", "n5", "n6"]       # n6 is in no zone

# (table, row, spelling, the column's value)
ROWS = [
    ("tenants", "t1", "zone name", "eu"),
    ("tenants", "t2", "zone name", "us"),
    ("tenants", "t3", "zone name", "hub"),
    ("tenants", "t4", "zone name", "apac"),        # no such zone
    ("devices", "d1", "node id", "n1"),
    ("devices", "d2", "node id", "n3"),
    ("devices", "d3", "node id", "n6"),            # a node with no zone
    ("devices", "d4", "node id", "n9"),            # no such node
    ("sessions", "s1", "id prefix", "n"),          # matches all six
    ("sessions", "s2", "id prefix", "n1"),
    ("sessions", "s3", "id prefix", "n7"),         # matches none
]


def holders(spelling, value, unmatched_is_flat=False):
    """The nodes that hold a row, from the column's value alone."""
    if spelling == "zone name":
        if value in ZONES:
            return list(ZONES[value])
        return list(NODES) if unmatched_is_flat else []
    if spelling == "node id":
        if value in NODES:
            return [value]
        return list(NODES) if unmatched_is_flat else []
    if spelling == "id prefix":
        hit = [n for n in NODES if n.startswith(value)]
        if hit:
            return hit
        return list(NODES) if unmatched_is_flat else []
    raise ValueError(spelling)


bar = "=" * 76
print()
print(bar)
print("1. one strategy, three spellings, and a copy count nobody declared")
print(bar)
print()
print("The strategy is \"the column names the owner\". The chapter lists three")
print("things the column may name, in one sentence, as if the choice were")
print("about convenience. It decides how many copies of the row exist.")
print()
print("  %-9s %-4s %-11s %-7s %-22s %s"
      % ("table", "row", "spelling", "value", "holders", "copies"))
print("  " + "-" * 72)
counts = {}
for tbl, row, spelling, value in ROWS:
    h = holders(spelling, value)
    counts[row] = len(h)
    print("  %-9s %-4s %-11s %-7s %-22s %d"
          % (tbl, row, spelling, value, ",".join(h) or "(none)", len(h)))
print()
print("  Copies range from %d to %d, and the range is not in the strategy -"
      % (min(counts.values()), max(counts.values())))
print("  it is in what the operator happened to put in the column. A zone")
print("  name gives the zone's population, which is two for `eu` and ONE for")
print("  `hub`, so \"name a zone to get redundancy\" is only true of a zone")
print("  that has more than one node in it. A node identifier gives exactly")
print("  one. A prefix gives however many identifiers start that way, which")
print("  for a one-character prefix is the whole cluster.")
print()
print("  The chapter's escape hatch - name a zone rather than a node and")
print("  redundancy comes back - is right, and it is worth saying out loud")
print("  that the thing it depends on is a number the placement rule does not")
print("  contain. Chapter 20's minimum-size warning is the only thing that")
print("  notices when a named zone shrinks to one node, and a warning is not")
print("  a refusal.")

print()
print(bar)
print("2. \"the second narrows nothing\", as a number")
print(bar)
print()
print("The non-owner policy says what a node does with a row it does not own.")
print()
print("  reject the outsider    it refuses rows it does not own, and rows")
print("                         that arrive anyway are dropped")
print("  consume the outsider   it keeps a copy of every row, owned or not,")
print("                         and keeps taking updates")
print()
print("Eleven rows, six nodes. Rows resident on each node under each policy:")
print()
print("  %-6s %18s %18s" % ("node", "reject", "consume"))
print("  " + "-" * 44)
total = len(ROWS)
resident_reject = {}
for n in NODES:
    r = sum(1 for tbl, row, sp, v in ROWS if n in holders(sp, v))
    resident_reject[n] = r
    print("  %-6s %18s %18s"
          % (n, "%d of %d" % (r, total), "%d of %d" % (total, total)))
print()
print("  %-6s %18s %18s"
      % ("total", sum(resident_reject.values()), total * len(NODES)))
print()
narrow = 100.0 * (1 - float(sum(resident_reject.values())) / (total * len(NODES)))
print("  Reject stores %d row copies across the cluster; consume stores %d."
      % (sum(resident_reject.values()), total * len(NODES)))
print("  Reject narrows storage by %.0f%%. Consume narrows it by 0%%, which is"
      % narrow)
print("  what the chapter means, and the number is worth having because the")
print("  word \"placed\" in a schema review does not distinguish the two.")
print()
print("  What consume does keep is the ownership half: the write gate still")
print("  refuses a write from a node that does not own the row, so a")
print("  consume-the-outsider table is placed for WHO DECIDES and not for")
print("  where the bytes are. Chapter 19's write gate is the half that")
print("  survives, and chapter 23's repair is what has to visit every node")
print("  rather than the owners.")

print()
print(bar)
print("3. three flags, and the one that was taken away properly")
print(bar)
print()
print("The short form carries the non-owner policy as flags. The chapter names")
print("three and says what became of the third.")
print()
flags = [
    ("reject the outsider", "LIVE", "refuses rows it does not own"),
    ("consume the outsider", "LIVE", "keeps and updates every row"),
    ("ignore the signature", "refused", "refused WHEN WRITTEN, since 2026-10"),
]
print("  %-22s %-9s %s" % ("flag", "state", "what it does now"))
print("  " + "-" * 70)
for name, state, what in flags:
    print("  %-22s %-9s %s" % (name, state, what))
print()
live = sum(1 for _n, s, _w in flags if s == "LIVE")
print("  %d of %d are live, and the third is the interesting one, because"
      % (live, len(flags)))
print("  chapter 20 has the same situation and the opposite answer.")
print()
print("  %-28s %-22s %s" % ("", "chapter 20", "chapter 21"))
print("  " + "-" * 72)
print("  %-28s %-22s %s" % ("the field", "three per-node fields",
                            "the signature flag"))
print("  %-28s %-22s %s" % ("what it does", "nothing", "nothing"))
print("  %-28s %-22s %s" % ("what a write of it does", "is accepted",
                            "is REFUSED"))
print("  %-28s %-22s %s" % ("what an operator learns", "nothing",
                            "immediately"))
print()
print("  A flag that cannot be made safe is better removed than left as a")
print("  trap, and refusing the write is what removing it looks like from")
print("  outside. The three unwired fields of chapter 20 accept the value and")
print("  do nothing with it, which is the same decision taken the other way.")
print("  This chapter's handling is the one to copy.")

print()
print(bar)
print("4. the missing fourth point, counted")
print(bar)
print()
print("No pre-check at the origin, because a node knows its own identity and")
print("not the live ring. The chapter concedes a round trip. Over the rows")
print("of `devices` whose column names a node that exists - `d4` names one")
print("that does not, and is part 5's subject - every node as the origin:")
print()
dev = [(row, v) for tbl, row, sp, v in ROWS
       if tbl == "devices" and holders("node id", v)]
print(("  %-7s %s"
       % ("origin", "  ".join("%-4s" % r for r, _v in dev))).rstrip())
print("  " + "-" * 40)
local = far = 0
for n in NODES:
    cells = []
    for row, v in dev:
        own = n in holders("node id", v)
        cells.append("%-4s" % ("own" if own else "far"))
        if own:
            local += 1
        else:
            far += 1
    print(("  %-7s %s" % (n, "  ".join(cells))).rstrip())
print()
print("  %d of %d origin-and-row pairs are not the owner: %.0f%%."
      % (far, far + local, 100.0 * far / (far + local)))
print()
print("  Which is the normal case and not an exception, and it is the normal")
print("  case by arithmetic: one owner out of six nodes means five origins")
print("  out of six are somewhere else. What that costs depends on something")
print("  this chapter does not settle, and the two readings are far apart.")
print()
print("  %-34s %-18s %s" % ("if a misrouted write is", "the cost", "where"))
print("  " + "-" * 72)
print("  %-34s %-18s %s" % ("refused at the leader's gate",
                            "a round trip and", "this chapter"))
print("  %-34s %-18s %s" % ("", "an error", ""))
print("  %-34s %-18s %s" % ("routed to the owner",
                            "a hop", "chapter 27"))
print()
print("  The chapter's own words are \"a round trip to learn that a write was")
print("  misrouted\", which is the first. Chapter 27 is named as how a node")
print("  reads and writes rows it does not hold, which is the second. Both")
print("  may be true of different builds or different call paths, and neither")
print("  is claimed here. What is claimed is the denominator: whichever it")
print("  is, it is what happens to five writes in six.")

print()
print(bar)
print("5. the case the chapter does not cover: a value that names nothing")
print(bar)
print()
print("Three of the eleven rows above name something the cluster does not")
print("have: a zone `apac`, a node `n9`, a prefix `n7` that matches nothing.")
print("One per spelling, which is the point - none of the three is checked.")
print("Chapter 20 has the same hole for a node's own zone label and answers")
print("it: an unmatched label is simply unzoned, which collapses to flat.")
print("Carried over to a placement column, that answer is not obviously the")
print("safe one, so both readings:")
print()
print("  %-6s %-9s %-24s %s"
      % ("row", "value", "no holders", "collapses to flat"))
print("  " + "-" * 70)
odd = [(r, v, sp) for tbl, r, sp, v in ROWS
       if not holders(sp, v)]
for row, value, sp in odd:
    flat = holders(sp, value, unmatched_is_flat=True)
    print("  %-6s %-9s %-24s %s"
          % (row, value, "0 copies - nowhere", "%d copies - everywhere"
             % len(flat)))
print()
print("  %d of %d rows, and the two readings are the extremes of the range in"
      % (len(odd), len(ROWS)))
print("  part 1: nowhere, or everywhere. For chapter 20's zone label the")
print("  collapse is to \"unrestricted\", which is safe and silent. Here the")
print("  collapse is to \"unplaced\", and a row with no holders is a row the")
print("  cluster has nowhere to put - which is either a refusal nobody")
print("  documented or a row that is kept by whoever happened to write it.")
print()
print("  Nothing validates the column's value. That is the same sentence")
print("  chapter 20 writes about zone labels, and the consequence is larger")
print("  here, because a zone label is one row per node and a placement")
print("  column is one value per data row: there are as many chances to")
print("  misspell it as there are rows.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* Nothing here is the product's code. The three spellings, the two")
print("  policies, the withdrawn flag and the three enforcement points are")
print("  the chapter's; the copy counts, the storage comparison, the")
print("  origin-and-row count and part 5's two readings are this file's.")
print("* Whether a misrouted write is refused or routed is not settled here")
print("  and decides part 4's cost. Both readings are stated and neither is")
print("  claimed.")
print("* What an unmatched column value does is not stated anywhere in this")
print("  book. Part 5 is two readings of a silence.")
print("* The fold of the short form and the longhand into one internal shape")
print("  is checkable only from inside: both spellings reaching the same")
print("  decisions is the claim, and this file models one shape rather than")
print("  two spellings of it, so it cannot test the fold. column.sql reads")
print("  the resolved rule back from a node, which is the nearest thing.")
print("* Nothing is timed, and no row is ever written. A copy count is not a")
print("  durability measurement: chapter 23 is what happens when one of the")
print("  copies is wrong.")
print()

# --- assertions ------------------------------------------------------------
# part 1: one strategy spanning the whole range of copy counts
assert min(counts.values()) == 0 and max(counts.values()) == len(NODES)
# a zone name does not imply more than one copy
assert counts["t3"] == 1 and counts["t1"] == 2
# part 2: consume narrows nothing at all
assert sum(resident_reject.values()) < total * len(NODES)
# part 3: exactly one flag was withdrawn
assert live == 2
# part 4: the owner is the minority of origins
assert far == 15 and local == 3
# part 5: the two readings are the extremes
assert len(odd) == 3
print("all assertions hold.")
print()
