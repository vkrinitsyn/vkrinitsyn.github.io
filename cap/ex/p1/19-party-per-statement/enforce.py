#!/usr/bin/env python3
# 19-party-per-statement/enforce.py - why three enforcement points and not
# one, and why the fourth one is deliberately missing.
#
# Simulated: an enumeration over check placements and failure cases. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter makes two claims in two sentences and then moves on:
#
#   Three enforcement points rather than one is what makes the feature real
#   instead of decorative. A rule checked only at the sender is a rule that
#   a stale sender breaks; a rule checked only at the receiver is a rule
#   that wastes a round trip to break. This system checks at the party, at
#   the gate and at the apply.
#
# and, later:
#
#   There is deliberately no check at the origin for placement. The origin
#   knows its own identity but not the live ring the leader maintains, and a
#   ring the two disagree about is a row with two owners.
#
# Both are claims about which check catches what, which is the kind of claim
# an enumeration settles. Five ways a record can arrive somewhere it may not;
# four places a check could live; every subset of them.
#
#   Run: python3 enforce.py

# --- the four possible check sites -----------------------------------------
#
# ORIGIN   the writing node checks before sending. Free - no round trip.
# PARTY    the leader checks when selecting candidates. Free - the party is
#          computed per statement anyway.
# GATE     the leader checks whether this write may happen at all. Free -
#          local to the leader, before the fan-out.
# APPLY    the receiver checks a record that arrived anyway, and drops it
#          rather than storing it and hiding it. Costs the round trip that
#          delivered the record.

SITES = ["origin", "party", "gate", "apply"]


def wrapped(text, first="      ", rest="      ", width=74):
    """The book wraps prose at about 75 columns and so does its output."""
    line = first
    for w in text.split():
        if len(line) + len(w) + 1 > width:
            print(line)
            line = rest + w
        else:
            line += (" " if line.strip() else "") + w
    print(line)
FREE = {"origin": True, "party": True, "gate": True, "apply": False}

# --- the five ways a record arrives where it may not -----------------------
#
# `seen_by` is the set of check sites that can detect this case AT ALL -
# which is a question about what each site knows, not about what it is
# configured to do.
#
#   the origin knows   its own identity, its own zone, and whatever
#                      configuration it last received
#   the leader knows   the live roster, the live ring, and every table's
#                      rule
#   a receiver knows   its own identity and zone, and the record in hand

CASES = [
    {
        "short": "unrouted node",
        "name": "write from a node the table is not routed to",
        "seen_by": {"origin", "gate"},
        "why": "the origin knows its own zone, so it could refuse locally; "
               "the gate refuses it at the leader",
    },
    {
        "short": "stale origin",
        "name": "stale origin: configuration changed, it has not heard",
        "seen_by": {"gate"},
        "why": "the origin's own check passes - against the rule it last "
               "received. Only the leader holds the current one",
    },
    {
        "short": "ineligible peer",
        "name": "peer offered a slot it is not eligible for",
        "seen_by": {"party"},
        "why": "candidate selection is the only site that chooses who is "
               "offered anything",
    },
    {
        "short": "zone moved in flight",
        "name": "zone changed while the statement was in flight",
        "seen_by": {"apply"},
        "why": "the party was right when it was drawn. The receiver is the "
               "only site that knows its own zone NOW",
    },
    {
        "short": "redelivered record",
        "name": "record redelivered after a shape change",
        "seen_by": {"apply"},
        "why": "a retry carries a record the leader no longer wants here, "
               "and the leader has already moved on",
    },
]


def evaluate(enabled):
    """Returns (caught, missed, wasted_trips) for a set of enabled sites."""
    caught = missed = wasted = 0
    detail = []
    for case in CASES:
        can = case["seen_by"] & enabled
        if not can:
            missed += 1
            detail.append((case["short"], "MISSED", ""))
            continue
        caught += 1
        # The cheapest enabled site that can see it is the one that catches
        # it, in protocol order.
        first = next(s for s in SITES if s in can)
        if not FREE[first]:
            wasted += 1
        detail.append((case["short"], first, "" if FREE[first]
                       else "after a round trip"))
    return caught, missed, wasted, detail


SHIPPED = {"party", "gate", "apply"}
bar = "=" * 76

print()
print(bar)
print("1. five ways a record arrives where it may not")
print(bar)
print()
print("And which site can see each one AT ALL - a question about what each")
print("site knows, not about what it is configured to do.")
print()
for case in CASES:
    print("  %s" % case["name"])
    print("      can be seen by: %s"
          % ", ".join(s for s in SITES if s in case["seen_by"]))
    wrapped(case["why"])
    print()
print("  Read the second and fourth rows together. The stale origin is why a")
print("  sender-side check is not enough; the in-flight zone change is why a")
print("  leader-side check is not enough. They are not the same failure and")
print("  no single site sees both.")

print()
print(bar)
print("2. every subset of the three shipped sites")
print(bar)
print()
print("  %-26s %7s %7s %8s %s"
      % ("checks at", "caught", "missed", "wasted", "verdict"))
print("  " + "-" * 72)
subsets = []
for mask in range(8):
    enabled = set()
    for i, s in enumerate(["party", "gate", "apply"]):
        if mask & (1 << i):
            enabled.add(s)
    caught, missed, wasted, _d = evaluate(enabled)
    label = "+".join(s for s in SITES if s in enabled) or "nothing"
    verdict = ("complete" if missed == 0 else "%d case(s) get through" % missed)
    subsets.append((label, enabled, caught, missed, wasted, verdict))
    print("  %-26s %7d %7d %8d %s"
          % (label, caught, missed, wasted, verdict))
print()
complete = [s for s in subsets if s[3] == 0]
print("  Complete subsets: %s" % ", ".join(s[0] for s in complete))
print()
print("  One, and it is the one that shipped. Which is the chapter's claim")
print("  about three enforcement points - with the arithmetic that makes it")
print("  a claim rather than a preference:")
print()
for label, enabled, caught, missed, wasted, _v in subsets:
    if enabled in ({"gate"}, {"apply"}, {"party"}):
        _c, _m, _w, detail = evaluate(enabled)
        print("  %s only:" % label)
        for name, by, note in detail:
            print("      %-8s %-22s %s" % (by, name, note))
        print()
print("  `apply` alone catches two of five and wastes a round trip on both.")
print("  `gate` alone catches two of five for free. Neither is the feature.")

print()
print(bar)
print("3. where the round trips go in the version that shipped")
print(bar)
print()
caught, missed, wasted, detail = evaluate(SHIPPED)
print("  %-24s %-8s %s" % ("case", "caught at", "cost"))
print("  " + "-" * 56)
for name, by, note in detail:
    print("  %-24s %-8s %s" % (name, by, note or "free"))
print()
print("  %d of %d caught, %d of them after a round trip." % (caught,
                                                             len(CASES),
                                                             wasted))
print()
print("  And the round trips are in the right place. The two cases that cost")
print("  one are the two that NO EARLIER SITE CAN SEE - a zone that changed")
print("  while the statement was in flight, and a record redelivered after a")
print("  shape change. Paying a round trip to catch something no local check")
print("  could have caught is not waste; paying one to catch something the")
print("  gate already knew would be.")

print()
print(bar)
print("4. the fourth site, and why it is deliberately empty")
print(bar)
print()
print("The chapter: there is deliberately no check at the origin for")
print("placement, because the origin knows its own identity but not the live")
print("ring the leader maintains, and a ring the two disagree about is a row")
print("with two owners.")
print()
print("So the origin is not one site, it is two questions:")
print()
print("  %-16s %-27s %s" % ("question", "what the origin knows", "check?"))
print("  " + "-" * 62)
print("  %-16s %-27s %s" % ("zone routing", "its own zone, reliably",
                            "could - not authority"))
print("  %-16s %-27s %s" % ("shard placement", "the ring as last received",
                            "NO"))
print()
with_origin = evaluate(SHIPPED | {"origin"})
print("  What adding it would buy, on these five cases:")
print("    caught %d -> %d, wasted round trips %d -> %d"
      % (caught, with_origin[0], wasted, with_origin[2]))
print()
if with_origin[0] == caught and with_origin[2] == wasted:
    print("  Nothing. Every case an origin check can see, the gate also")
    print("  sees, and the gate is free too - it is local to the leader,")
    print("  before the fan-out. The round trip an origin check would save")
    print("  is the one carrying the statement itself, which the write")
    print("  was going to pay anyway.")
else:
    print("  It would change the counts above, which this file did not")
    print("  expect - read the case list again.")
print()
print("  So the saving is not a round trip in the fan-out; it is the")
print("  LATENCY TO THE ERROR. A misrouted write currently costs one trip")
print("  to the leader to find out, instead of failing locally and")
print("  instantly. That is the trade the chapter calls right, and it is")
print("  still a trade.")
print()
print("  And for placement the trade is not even between fast and slow, it")
print("  is between slow and WRONG. Two nodes, each with a ring the other")
print("  has not caught up to, each accepting a write for the same key")
print("  because its own ring says it owns it:")
print()
print("    node A's ring says A owns key 42   -> accepts, writes locally")
print("    node B's ring says B owns key 42   -> accepts, writes locally")
print()
print("  which is a row with two owners, and chapter 23 is what that costs")
print("  to clean up. One authority for the ring and a round trip to ask it")
print("  is the cheaper arrangement, and the asymmetry with zone routing is")
print("  the reason: a node's zone is a property OF THAT NODE, and a key's")
print("  owner is a property of a set the node does not hold.")

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* The five cases are this file's list, assembled from what the")
print("  chapter says each site does. There may be a sixth; a sixth that")
print("  only the origin could see would change part 4's conclusion.")
print("* `seen_by` is an argument about what each site KNOWS, and it is the")
print("  load-bearing part of the model. If a receiver can in fact learn")
print("  that a record was redelivered after a shape change - rather than")
print("  only that it may not hold the row - then the apply site is doing")
print("  more than this file credits it with.")
print("* The costs are counted in round trips, not measured. A round trip")
print("  on the chapter's own rig is about 1.46 ms by chapter 01's")
print("  decomposition, and nothing here multiplies that out, because the")
print("  frequency of each case is unknown and a rate times a cost is the")
print("  only number that would mean anything.")
print("* Nothing here is the product's code. It is an enumeration over a")
print("  prose description of where three checks live.")
print("* The two-owner scenario in part 4 is a mechanism, not a")
print("  measurement. How often two nodes hold rings that disagree, and for")
print("  how long, is not published anywhere in this book.")
print()

# --- assertions ------------------------------------------------------------
# exactly one subset of the three shipped sites catches all five cases
assert len(complete) == 1 and complete[0][1] == SHIPPED, complete

# each of the three sites is necessary: dropping any one lets a case through
for s in SHIPPED:
    assert evaluate(SHIPPED - {s})[1] > 0, s

# the round trips are only spent on cases no free site can see
for case in CASES:
    free_sites = {x for x in case["seen_by"] if FREE[x]}
    if free_sites & SHIPPED:
        _c, _m, _w, d = evaluate(SHIPPED)
        row = next(r for r in d if r[0] == case["short"])
        assert FREE[row[1]], row

# adding an origin check changes neither the catch count nor the cost
assert with_origin[0] == caught and with_origin[2] == wasted
print("all assertions hold.")
print()
