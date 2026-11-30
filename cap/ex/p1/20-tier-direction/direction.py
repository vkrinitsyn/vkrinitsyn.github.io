#!/usr/bin/env python3
# 20-tier-direction/direction.py - "up" had to be defined before it could be
# enforced, and the definition is almost entirely in its defaults.
#
# Simulated: an enumeration over node pairs. No cluster, no database. Run it
# and the output below is what you get.
#
# The chapter:
#
#   A tier gives them one. Zones carry a tier number, zero is the top, and
#   from that three things follow mechanically: a direction from this node to
#   any other - up, down, or neither; a crossing test that is membership and
#   the tier hop together, so a record is filtered only when both the zone
#   rule and the direction say so; and the scope computation calls that test
#   per peer, so the two cannot drift apart.
#
#   The default is the important part: the direction is neither for a node in
#   the same zone, for an unzoned node and for an untiered zone. A flat
#   cluster can therefore never be filtered by accident.
#
# "Can never be filtered by accident" is the strongest claim in the chapter
# and the cheapest to check: compute the direction for every ordered pair of
# nodes, then do it again with the default got wrong, and count.
#
# And the sentence before it is a second claim worth checking. The two
# booleans existed on the wire long before they meant anything, because
# nothing defined which direction was up - so what did a cluster do with a
# flag it could not evaluate?
#
#   Run: python3 direction.py

# --- the fixture -----------------------------------------------------------
#
# Six nodes. Two zones share a tier, one zone is above them, one zone has NO
# tier, and one node has no zone - because the last two are where every
# default lives and a fixture without them tests nothing.
#
#   name  zone   tier
#   n1    eu     1      an edge zone, two nodes
#   n2    eu     1
#   n3    us     1      a second edge zone, same tier
#   n4    hub    0      the top
#   n5    lab    -      a zone that exists and carries no tier
#   n6    -      -      no zone at all

NODES = [("n1", "eu", 1), ("n2", "eu", 1), ("n3", "us", 1),
         ("n4", "hub", 0), ("n5", "lab", None), ("n6", None, None)]

ZONE = {n: z for n, z, _t in NODES}
TIER = {}
for _n, _z, _t in NODES:
    if _z is not None:
        TIER[_z] = _t

FLAT = [("f1", None, None), ("f2", None, None),
        ("f3", None, None), ("f4", None, None)]


def direction(frm, to, zone, tier, unknown_is_up=False,
              untiered_is_top=False):
    """Up, down, or neither, from one node to another.

    `unknown_is_up` and `untiered_is_top` are the two ways to get the default
    wrong - part 3. Neither is a strawman: filtering conservatively when the
    answer is unknown is the instinct that writes the first one, and reading a
    missing tier as zero is what happens when the field is an integer with a
    zero default rather than a nullable one."""
    za, zb = zone.get(frm), zone.get(to)
    if za is not None and za == zb:
        return "neither"                       # same zone: no hop at all
    if za is None or zb is None:
        return "up" if unknown_is_up else "neither"
    ta, tb = tier.get(za), tier.get(zb)
    if ta is None or tb is None:
        if untiered_is_top:
            ta = 0 if ta is None else ta
            tb = 0 if tb is None else tb
        else:
            return "up" if unknown_is_up else "neither"
    if tb < ta:
        return "up"                            # zero is the top
    if tb > ta:
        return "down"
    return "neither"                           # same tier, different zones


# --- the tables: the three shapes the chapter says the rules are for --------

TABLES = [
    # name          hold                 no_up  no_down  why
    ("rate_card",   None,                True,  False,
     "a catalogue: written at the top, read below, must not climb back"),
    ("eu_events",   ["eu"],              True,  False,
     "an edge table - the one marking that matters, says the chapter"),
    ("eu_rollup",   ["eu", "hub"],       True,  False,
     "an edge table replicated up to aggregate - what part 5 needs"),
    ("audit",       None,                False, True,
     "must not go down: held at the top, never pushed to the edge"),
    ("scratch",     None,                False, False,
     "no direction rule - the case a flat cluster is"),
]
PARTS = {t[0]: t for t in TABLES}


def holds(table, z):
    hold = PARTS[table][1]
    return True if hold is None else z in hold


def crossing(table, frm, to, nodes_zone, nodes_tier, **kw):
    """The crossing test: membership and the tier hop together.

    Returns (withheld, why). The direction half can only withhold from a node
    that would otherwise have received the record, which is the chapter's
    "both the zone rule and the direction say so" - so a membership refusal
    and a direction refusal are different answers and are reported as such."""
    zb = nodes_zone.get(to)
    if zb is None:
        if PARTS[table][1] is not None:
            return True, "not a holder: unzoned"
    elif not holds(table, zb):
        return True, "not a holder: zone %s" % zb
    d = direction(frm, to, nodes_zone, nodes_tier, **kw)
    _n, _h, no_up, no_down, _w = PARTS[table]
    if d == "up" and no_up:
        return True, "direction: up, and no_up is set"
    if d == "down" and no_down:
        return True, "direction: down, and no_down is set"
    return False, "delivered (%s)" % d


bar = "=" * 76
print()
print(bar)
print("1. the direction from every node to every other")
print(bar)
print()
print("  %-6s %-6s %-5s   %s" % ("node", "zone", "tier", "note"))
print("  " + "-" * 50)
for n, z, t in NODES:
    print("  %-6s %-6s %-5s   %s"
          % (n, z or "-", "-" if t is None else t,
             "no zone" if z is None else
             "zone carries no tier" if t is None else
             "top" if t == 0 else "edge"))
print()
names = [n for n, _z, _t in NODES]
print("     to:  " + " ".join("%-7s" % n for n in names))
for frm in names:
    cells = []
    for to in names:
        cells.append("%-7s" % ("-" if frm == to
                               else direction(frm, to, ZONE, TIER)))
    print("  %-6s " % frm + " ".join(cells))
print()
counts = {}
pairs = 0
for frm in names:
    for to in names:
        if frm == to:
            continue
        pairs += 1
        d = direction(frm, to, ZONE, TIER)
        counts[d] = counts.get(d, 0) + 1
print("  %d ordered pairs: %s"
      % (pairs, ", ".join("%s %d" % (k, counts[k]) for k in sorted(counts))))
print()
print("  Most of the matrix is `neither`, and that is the design rather than")
print("  a thin fixture: two nodes in one zone, a node with no zone, a zone")
print("  with no tier and two zones on the same tier all answer `neither`,")
print("  and only a genuine tier hop answers anything else.")

print()
print(bar)
print("2. the crossing test: membership and the hop together")
print(bar)
print()
print("A direction rule can only withhold a record from a node that would")
print("otherwise have received it. So the two halves give different answers")
print("and the test reports which one spoke.")
print()
for name, hold, no_up, no_down, why in TABLES:
    print("  %s - %s" % (name, why))
    print("      hold: %-12s no_up=%-4s no_down=%s"
          % ("every zone" if hold is None else ",".join(hold),
             "yes" if no_up else "no", "yes" if no_down else "no"))
    held = withheld_m = withheld_d = 0
    for frm in names:
        for to in names:
            if frm == to:
                continue
            bad, why2 = crossing(name, frm, to, ZONE, TIER)
            if not bad:
                held += 1
            elif why2.startswith("not a holder"):
                withheld_m += 1
            else:
                withheld_d += 1
    print("      of %d pairs: %d delivered, %d stopped by membership, "
          "%d by direction" % (pairs, held, withheld_m, withheld_d))
    print()
print("  `rate_card` is the chapter's first shape - configuration flows down")
print("  and does not come back. `audit` is the mirror image. `eu_events` is")
print("  stopped mostly by membership, because an edge table is held by one")
print("  zone and the direction rule has little left to do - which is part 5.")

print()
print(bar)
print("3. the default, and two ways to get it wrong")
print(bar)
print()
print("The claim: a flat cluster can never be filtered by accident. Here is a")
print("flat cluster - four nodes, no zones, no tiers - and the strictest")
print("table there is, held everywhere with both booleans set.")
print()
FLAT_ZONE = {n: z for n, z, _t in FLAT}
FLAT_TIER = {}
STRICT = ("strict", None, True, True, "both booleans set")
PARTS["strict"] = STRICT
flat_names = [n for n, _z, _t in FLAT]
flat_pairs = len(flat_names) * (len(flat_names) - 1)
print("  %-34s %8s %8s" % ("default", "filtered", "of"))
print("  " + "-" * 54)
variants = [("as shipped: unknown is neither", {}),
            ("unknown is up (filter to be safe)", {"unknown_is_up": True}),
            ("a missing tier reads as zero", {"untiered_is_top": True})]
flat_results = {}
for label, kw in variants:
    bad = 0
    for frm in flat_names:
        for to in flat_names:
            if frm == to:
                continue
            if crossing("strict", frm, to, FLAT_ZONE, FLAT_TIER, **kw)[0]:
                bad += 1
    flat_results[label] = bad
    print("  %-34s %8d %8d" % (label, bad, flat_pairs))
print()
print("  The first row is the claim and it holds: zero. The second is a")
print("  cluster that replicates NOTHING - every pair reads as a tier hop")
print("  upward, both booleans are set, and a flat deployment that never")
print("  asked for tiers loses every copy of the table. The third is")
print("  harmless here, because when every tier is missing they are all")
print("  equal, so the hop is `neither` either way.")
print()
print("  The third default does its damage on a MIXED cluster, which is why")
print("  the fixture has a zone with no tier:")
print()
print("  %-34s %8s %8s %8s" % ("default", "filtered", "of", "changed"))
print("  " + "-" * 62)
mixed = {}
for label, kw in variants:
    bad = 0
    changed = []
    for frm in names:
        for to in names:
            if frm == to:
                continue
            a = crossing("strict", frm, to, ZONE, TIER)[0]
            b = crossing("strict", frm, to, ZONE, TIER, **kw)[0]
            if b:
                bad += 1
            if a != b:
                changed.append("%s->%s" % (frm, to))
    mixed[label] = (bad, changed)
    print("  %-34s %8d %8d %8d" % (label, bad, pairs, len(changed)))
print()
for label, _kw in variants[1:]:
    _bad, changed = mixed[label]
    print("  %s:" % label)
    for i in range(0, len(changed), 7):
        print("      " + " ".join(changed[i:i + 7]))
print()
print("  Reading a missing tier as zero makes the untiered zone look like the")
print("  TOP tier. Everything else is then below it, so a record going into")
print("  `lab` is going up and a `no_up` table never reaches it, while a")
print("  record leaving `lab` is going down. A zone whose operator never set")
print("  a tier gets the strongest possible position in the hierarchy, by")
print("  omission.")
print()
print("  Which is the argument for the shipped default stated as a cost: the")
print("  cluster could have made the unknown case strict, and strict is")
print("  wrong in both directions - it either withholds everything or")
print("  promotes the one zone nobody configured.")

print()
print(bar)
print("4. the booleans before the tier, and what a flag with no meaning does")
print(bar)
print()
print("The chapter: the two booleans existed on the wire long before they")
print("meant anything, for a simple reason - nothing in the system defined")
print("which direction was up. A zone was a label, and labels have no order.")
print()
print("So model that cluster: the field is set, and no direction can be")
print("computed for any pair.")
print()
no_tier_zone = dict(ZONE)
no_tier = {}                      # every zone present, no tier for any of them
for _z in TIER:
    no_tier[_z] = None
print("  %-30s %8s %8s" % ("", "filtered", "of"))
print("  " + "-" * 50)
for label, z, t in (("tiers defined", ZONE, TIER),
                    ("no tier on any zone", no_tier_zone, no_tier)):
    bad = sum(1 for frm in names for to in names
              if frm != to and crossing("strict", frm, to, z, t)[0]
              and not crossing("strict", frm, to, z, t)[1]
              .startswith("not a holder"))
    print("  %-30s %8d %8d" % (label, bad, pairs))
print()
print("  Zero. For as long as no zone carried a tier, the flag was a no-op on")
print("  every pair in the cluster - which is how it survived on the wire")
print("  unimplemented: nothing broke, because nothing happened.")
print()
print("  And that is the part worth saying out loud. A flag that does nothing")
print("  is not neutral when an operator sets it: they set `no_up` on a table")
print("  they needed kept off the top tier, the cluster accepted the field,")
print("  and the records climbed anyway. The system was not failing to")
print("  enforce a rule - it was silently declining a promise it had already")
print("  taken. The tier number did not add a feature; it made an existing")
print("  field honest.")

print()
print(bar)
print("5. which marking actually matters")
print(bar)
print()
print("The chapter, about configuration flowing down: marking the catalogues")
print("`do not go up` costs nothing because nothing below writes them, and")
print("marking the edge's own tables the same way is what matters.")
print()
print("The first half is right for the reason given. The second half is where")
print("the count disagrees with the sentence, so here is the count: for each")
print("table, how many upward records does the DIRECTION rule stop that")
print("MEMBERSHIP would not have stopped anyway?")
print()
upward = [(frm, to) for frm in names for to in names
          if frm != to and direction(frm, to, ZONE, TIER) == "up"]
print("  upward pairs in this fixture: %d - %s"
      % (len(upward), ", ".join("%s->%s" % p for p in upward)))
print()
print("  %-11s %-14s %8s %9s %9s"
      % ("table", "held by", "upward", "membership", "direction"))
print("  " + "-" * 60)
work = {}
for name, hold, no_up, no_down, _why in TABLES:
    by_m = by_d = 0
    for frm, to in upward:
        zb = ZONE.get(to)
        if zb is None or not holds(name, zb):
            by_m += 1                         # membership stopped it first
        elif no_up:
            by_d += 1                         # only the direction rule can
    work[name] = by_d
    print("  %-11s %-14s %8d %9d %9d"
          % (name, "every zone" if hold is None else ",".join(hold),
             len(upward), by_m, by_d))
print()
print("  `eu_events` is held by one zone, and every upward pair in this")
print("  fixture points at a zone that does not hold it - so MEMBERSHIP stops")
print("  all three and the `no_up` marking stops nothing. Marking it is not")
print("  what matters; it is free and it is also idle.")
print()
print("  The marking does work on exactly two shapes. A table held by EVERY")
print("  zone - the catalogue, the audit log - where there is no membership")
print("  rule to stop anything, which is where all of part 2's direction")
print("  refusals came from. And `eu_rollup`: an edge table that is ALSO held")
print("  above, replicated up so the top can aggregate it. That one is the")
print("  chapter's sentence made precise, because it is the only shape where")
print("  an operator has deliberately placed an edge table above and then")
print("  wants the copying to go one way.")
print()
print("  Which is a sharper rule than the chapter states, and it comes out of")
print("  the arithmetic rather than from anywhere else:")
print()
print("    held by its own zone only   the direction rule is redundant")
print("    held by every zone          the direction rule is the only rule")
print("    held by its zone and above  the direction rule is the point")
print()
print("  And one caveat under all three. This counts pairs, not traffic: it")
print("  assumes a record could travel on any upward pair, which is a")
print("  property of the deployment rather than of the rules. With the")
print("  write-origin field set, ex/p1/20-zone-write's other half, the")
print("  catalogue's upward records are zero for a second and independent")
print("  reason - nothing below is allowed to originate one.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* The direction function is this file's reading of three sentences.")
print("  The chapter says zero is the top, that the direction is neither for")
print("  a same-zone peer, an unzoned node and an untiered zone, and that the")
print("  crossing test combines membership with the hop. Everything else -")
print("  that equal tiers in different zones are `neither`, that the test is")
print("  consulted per peer rather than per record - is inferred.")
print("* The two wrong defaults are not defects anybody reported. They are")
print("  the two mistakes the sentence 'the default is the important part' is")
print("  warning about, written down so the warning has a number.")
print("* Nothing here is the product's code, and the one structural claim")
print("  this file cannot test is the one about drift: that the scope")
print("  computation calls one test per peer, so membership and direction")
print("  cannot diverge. That is a property of having one function, which an")
print("  enumeration over a model of that function cannot check -")
print("  ex/p1/19-denominator is what it looks like when two places disagree.")
print("* Part 4 models a cluster with the flag and no tiers. Whether the")
print("  shipped code of that period computed `neither` or refused to")
print("  evaluate the field at all is not recorded; both give zero filtered")
print("  records, which is why the question did not arise.")
print("* No deployment is deeper than two tiers anywhere in this book. The")
print("  design's thousand nodes on two tiers and ten thousand on three are")
print("  its own estimates, the live checks run on one tier boundary and six")
print("  nodes, and nothing here changes that.")
print("* Nothing is timed. A withheld record is a copy not made, and what a")
print("  copy costs is chapter 01's hop at 1.46 ms, but how many records")
print("  cross a tier boundary in a real deployment is not published.")
print()

# --- assertions ------------------------------------------------------------
# the chapter's central claim: a flat cluster is never filtered
assert flat_results["as shipped: unknown is neither"] == 0, flat_results
# and both wrong defaults are worse somewhere
assert flat_results["unknown is up (filter to be safe)"] == flat_pairs
assert mixed["a missing tier reads as zero"][1], "untiered default inert"

# every default the chapter names answers `neither`
assert direction("n1", "n2", ZONE, TIER) == "neither"     # same zone
assert direction("n1", "n6", ZONE, TIER) == "neither"     # unzoned node
assert direction("n1", "n5", ZONE, TIER) == "neither"     # untiered zone
assert direction("n1", "n3", ZONE, TIER) == "neither"     # same tier
# and zero is the top
assert direction("n1", "n4", ZONE, TIER) == "up"
assert direction("n4", "n1", ZONE, TIER) == "down"

# part 5: the direction rule is idle on a table held by its own zone alone,
# and does work on one held everywhere and on one held above as well
assert work["eu_events"] == 0, work
assert work["rate_card"] > 0 and work["eu_rollup"] > 0, work

# the flag with no tier is a no-op
assert not any(crossing("strict", frm, to, no_tier_zone, no_tier)[1]
               .startswith("direction")
               for frm in names for to in names if frm != to)
print("all assertions hold.")
print()
