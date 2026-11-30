#!/usr/bin/env python3
# 20-zone-write/routing.py - the routing field has four parts, and two of
# them answer different questions.
#
# Simulated: an enumeration over a six-node fixture. No cluster, no database.
# Run it and the output below is what you get.
#
# The chapter:
#
#   Per table, the routing rule is one field with four parts: the zones that
#   hold the table, the zones that may originate writes to it, and two
#   booleans that say whether its rows may travel up or down a tier.
#
# and, about the middle enforcement point:
#
#   "Which zones may write" is a different question from "which zones hold the
#   rows", and a system that only had the second would let any holder
#   originate a change - which is exactly what a read-only downstream mirror
#   must not do.
#
# That is a claim with a number in it: how many writes would a system with only
# the holding rule accept that it must refuse? Enumerate every origin against
# every table and the number is there.
#
# And the chapter's own live check - "a write originating in a minority zone is
# accepted, lands on both nodes of that zone, and reaches none of the other
# four" - is a fan-out count, which the same enumeration gives for free.
#
#   Run: python3 routing.py

# --- the fixture: chapter 20's six nodes, one zone pair, one tier boundary --
#
#   name  zone   tier        why it is here
#   n1    eu     1           an edge zone, two nodes
#   n2    eu     1
#   n3    us     1           a second edge zone on the same tier
#   n4    us     1
#   n5    hub    0           the top tier, where catalogues are written
#   n6    -      -           unzoned, which the chapter says collapses to flat

NODES = [("n1", "eu", 1), ("n2", "eu", 1),
         ("n3", "us", 1), ("n4", "us", 1),
         ("n5", "hub", 0),
         ("n6", None, None)]

ZONE_OF = {n: z for n, z, _t in NODES}

# --- the routing field, four parts per table -------------------------------
#
# `hold` None means every zone holds it; `write` None means any zone may
# originate. That is the chapter's "inert when absent": an unconfigured table
# resolves to flat through the same code rather than a parallel branch.

TABLES = [
    # name          hold            write      no_up  no_down  why
    ("eu_events",   ["eu"],         ["eu"],    True,  False,
     "an edge table whose point is that it stays where it is made"),
    ("us_events",   ["us"],         ["us"],    True,  False,
     "the same, in the other edge zone"),
    ("rate_card",   None,           ["hub"],   True,  False,
     "a catalogue: written once at the top, read everywhere below"),
    ("eu_mirror",   ["eu", "us"],   ["hub"],   False, False,
     "a read-only mirror - held at the edge, written at the top"),
    ("scratch",     None,           None,      False, False,
     "unconfigured, so flat - the case that must keep working"),
]

PARTS = {t[0]: t for t in TABLES}


def holds(table, zone):
    """Does this zone hold the table? The party-scoping question."""
    hold = PARTS[table][1]
    return True if hold is None else zone in hold


def may_write(table, zone):
    """May a write to this table originate in this zone? The write-gate
    question - and it is not the same question."""
    write = PARTS[table][2]
    return True if write is None else zone in write


def gate(table, origin, unzoned_bypasses=False):
    """The write gate, for one write. Returns (verdict, reason).

    `unzoned_bypasses` is the second reading of the chapter's sentence about
    a node whose zone label matches nothing - part 5."""
    zone = ZONE_OF[origin]
    if zone is None:
        if PARTS[table][2] is None:
            return "accepted", "no writer list - any origin"
        if unzoned_bypasses:
            return "accepted", "unzoned: the zone rule does not fire"
        return "refused", "unzoned, table names its writers"
    if not may_write(table, zone):
        if holds(table, zone):
            return "refused", "zone %s holds it, cannot write" % zone
        return "refused", "zone %s: neither holds nor writes" % zone
    return "accepted", "zone %s may originate" % zone


def fan_out(table):
    """The nodes that receive the record. Chapter 19's union: every holder,
    whether or not it is counted in the denominator. An unzoned node holds a
    table that names no zones, and nothing else."""
    out = []
    for n, z, _t in NODES:
        if z is None:
            if PARTS[table][1] is None:
                out.append(n)
        elif holds(table, z):
            out.append(n)
    return out


bar = "=" * 76
print()
print(bar)
print("1. the fixture, and the map every node builds from the same rows")
print(bar)
print()
print("  %-6s %-6s %-6s %s" % ("node", "zone", "tier", "note"))
print("  " + "-" * 62)
for n, z, t in NODES:
    note = ("unzoned - the chapter says this collapses to flat" if z is None
            else "top tier" if t == 0 else "edge")
    print("  %-6s %-6s %-6s %s"
          % (n, z or "-", "-" if t is None else t, note))
print()
print("  Six nodes, three zones, one tier boundary - the shape chapter 20's")
print("  live checks run on. The zone and tier come from configuration rows,")
print("  so this table is not deployment, it is a SELECT.")

print()
print(bar)
print("2. every origin against every table")
print(bar)
print()
rows = []
for name, hold, write, no_up, no_down, why in TABLES:
    print("  %s - %s" % (name, why))
    print("      hold: %-14s write: %-11s no_up=%s"
          % ("every zone" if hold is None else ",".join(hold),
             "any zone" if write is None else ",".join(write),
             "yes" if no_up else "no"))
    for n, z, _t in NODES:
        verdict, reason = gate(name, n)
        rows.append((name, n, verdict, reason))
        print("      %-4s %-9s %s" % (n, verdict, reason))
    out = fan_out(name)
    print("      fan-out: %d of %d - %s"
          % (len(out), len(NODES), ",".join(out) or "none"))
    print()

accepted = [r for r in rows if r[2] == "accepted"]
refused = [r for r in rows if r[2] == "refused"]
print("  %d pairs: %d accepted, %d refused at the write gate."
      % (len(rows), len(accepted), len(refused)))

print()
print(bar)
print("3. the two questions are not one question - counted")
print(bar)
print()
print("The chapter says a system with only the holding rule would let any")
print("holder originate a change. Here is how many writes that is on this")
print("fixture: the pairs where the zone HOLDS the table and may NOT write")
print("it.")
print()
print("  %-11s %-5s %-6s %-8s %s"
      % ("table", "node", "zone", "holds?", "may write?"))
print("  " + "-" * 50)
both = []
zoned_pairs = 0
for name, _h, _w, _u, _d, _why in TABLES:
    for n, z, _t in NODES:
        if z is None:
            continue
        zoned_pairs += 1
        if holds(name, z) and not may_write(name, z):
            both.append((name, n))
            print("  %-11s %-5s %-6s %-8s %s" % (name, n, z, "yes", "NO"))
print()
print("  %d of %d zoned pairs. A system with only the party-scoping rule"
      % (len(both), zoned_pairs))
print("  would accept every one of them, and each one is a write the")
print("  deployment exists to prevent.")
print()
print("  They are not an edge case either - they are the whole point of two")
print("  of the five tables. `eu_mirror` is held at the edge so reads are")
print("  local and written at the top so the edge cannot change it, which is")
print("  a read-only downstream mirror, and it needs the two fields to say")
print("  different things. `rate_card` is the same shape with every zone")
print("  holding it.")

print()
print(bar)
print("4. the four nodes that never see it")
print(bar)
print()
print("The chapter's first live check: a write originating in a minority zone")
print("is accepted, lands on both nodes of that zone, and reaches none of the")
print("other four.")
print()
print("  %-11s %5s %5s %7s   %s"
      % ("table", "fan", "quiet", "share", "never see it"))
print("  " + "-" * 62)
for name, _h, _w, _u, _d, _why in TABLES:
    out = fan_out(name)
    quiet = [n for n, _z, _t in NODES if n not in out]
    print("  %-11s %5d %5d %6.0f%%   %s"
          % (name, len(out), len(quiet),
             100.0 * len(quiet) / len(NODES), ",".join(quiet) or "none"))
print()
print("  `eu_events` touches 2 nodes of 6, so 4 never see the record and 67%")
print("  of the cluster does no work for that write. That is the scaling")
print("  claim of chapters 19 and 20 in one column, and it is the only")
print("  column here that improves as the cluster grows: the zone stays at")
print("  two.")
print()
print("  And the number to read twice is the DENOMINATOR, not the fan-out.")
print("  Two nodes out of six is not a minority of this table's holders - it")
print("  is all of them, so a majority commit on `eu_events` asks for one")
print("  acknowledgement and gets it. A reader who expects a two-of-six")
print("  write to be refused is applying a cluster-wide majority to a table")
print("  that was never cluster-wide; ex/p1/19-denominator is the file about")
print("  a cluster that made exactly that mistake in code.")

print()
print(bar)
print("5. the typo, and the sentence that covers neither outcome")
print(bar)
print()
print("Where the argument fails: nothing checks that the zone a node names")
print("in its own configuration is a zone the cluster knows about, so a node")
print("whose label matches nothing is simply unzoned - which the chapter")
print("calls the safe direction and also the silent one.")
print()
print("Safe is doing a lot of work in that sentence, and the enumeration")
print("splits it. `n6` is that node. Two readings of what unzoned means at")
print("the write gate:")
print()
print("  %-24s %8s %8s   %s"
      % ("reading", "accepted", "refused", "what a typo costs"))
print("  " + "-" * 70)
for label, bypass, cost in (
        ("the rule still applies", False,
         "cannot write a zoned table"),
        ("the rule does not fire", True,
         "can write what it must not")):
    a = r = 0
    for name, _h, _w, _u, _d, _why in TABLES:
        v, _why2 = gate(name, "n6", unzoned_bypasses=bypass)
        if v == "accepted":
            a += 1
        else:
            r += 1
    print("  %-24s %8d %8d   %s" % (label, a, r, cost))
print()
print("  Neither column is safe, and they are not the same kind of unsafe.")
print("  Under the first reading a mistyped zone takes a node out of service")
print("  for every table that names its writers - which is loud, and")
print("  recoverable by fixing the string. Under the second it hands that")
print("  node write access to tables the deployment exists to keep it away")
print("  from - which is silent, and recoverable only by noticing.")
print()
print("  The chapter's phrase is true of the two DIRECTION booleans, where")
print("  an unzoned node has no direction, nothing fires, and no record is")
print("  withheld. It does not transfer to the write-origin field, where the")
print("  absence of a zone is not the absence of a question. That is one")
print("  sentence this chapter is missing, and ex/p1/20-tier-direction is")
print("  where the half the sentence is right about is checked.")

print()
print(bar)
print("6. the third point refuses nothing here, and that is a finding too")
print(bar)
print()
print("Of the three enforcement points this file exercises two. The apply - a")
print("record arriving at a node outside the routing is dropped rather than")
print("stored and hidden - cannot fire on any of the %d pairs above, because"
      % len(rows))
print("the fan-out was computed from the same map the receiver holds.")
print()
print("For the apply point to have anything to do, two maps must differ, and")
print("this chapter and the last name every way that happens:")
print()
print("  the zone changed while the statement was in flight  (chapter 19)")
print("  a deleted zone row left a stale entry in the map    (this chapter)")
print("  a node's own zone label matches no zone that exists (part 5)")
print()
print("  So the third point is insurance against the other two files in this")
print("  chapter rather than a rule with cases of its own - which is also")
print("  why the delete gap survived so long: in a cluster where nothing is")
print("  deleted, the stale map and the live map are the same map.")

print()
print(bar)
print("7. what this cannot show")
print(bar)
print()
print("* The fixture is chapter 20's shape, not its fixture. Six nodes, one")
print("  zone pair and one tier boundary is what the live checks run on; the")
print("  zone names, the table names and the five routing rules here are")
print("  this file's, chosen to make the two-field distinction visible.")
print("* The write gate's SQL state is not claimed. The chapter says a write")
print("  originating in a zone that may not write the table is refused and")
print("  does not say with what, so `zone-write.sh` prints what comes back")
print("  rather than asserting a code.")
print("* Part 5 is two readings of one sentence, not a measurement of the")
print("  code. Which one the build does is a question for the author, and it")
print("  matters: one of the two is a correctness hole and the other is an")
print("  availability one.")
print("* `no_up` and `no_down` are carried here and never used. The")
print("  direction rules need a tier comparison between two nodes, which is")
print("  ex/p1/20-tier-direction - this file is about the other two parts of")
print("  the same field.")
print("* Nothing is timed. The 67% is a count of nodes that do no work, not")
print("  a measured saving: what a quiet node costs is a round trip it does")
print("  not make, 1.46 ms by chapter 01's decomposition, but how many hops")
print("  a write makes to a non-holder is not published.")
print("* The map is assumed identical on every node, which is this chapter's")
print("  central claim. ex/p1/20-map-from-rows is where it is tested against")
print("  the alternative the design abandoned.")
print()

# --- assertions ------------------------------------------------------------
# the two questions differ on at least one pair, which is the chapter's point
assert both, "hold and write never disagree - the fixture does not test it"

# the first live check: an eu write lands on both eu nodes and nowhere else
assert fan_out("eu_events") == ["n1", "n2"], fan_out("eu_events")
assert gate("eu_events", "n1")[0] == "accepted"
assert gate("eu_events", "n5")[0] == "refused"

# the unconfigured table works from every node, the unzoned one included
for _n, _z, _t in NODES:
    assert gate("scratch", _n)[0] == "accepted", _n
assert "n6" in fan_out("scratch")

# the mirror is held where it may not be written
assert holds("eu_mirror", "eu") and not may_write("eu_mirror", "eu")

# part 5: the two readings really do disagree about the unzoned node, or
# there would be nothing to report
strict = [gate(t[0], "n6")[0] for t in TABLES]
loose = [gate(t[0], "n6", unzoned_bypasses=True)[0] for t in TABLES]
assert strict != loose, (strict, loose)
print("all assertions hold.")
print()
