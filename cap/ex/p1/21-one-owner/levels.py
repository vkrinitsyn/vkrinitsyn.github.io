#!/usr/bin/env python3
# 21-one-owner/levels.py - the five commit levels against a party of one, and
# where the line between a refusal and a cap is actually drawn.
#
# Simulated: an enumeration over the levels, the cluster sizes and the holder
# counts, using the level arithmetic as chapters 16, 19 and 21 state it. No
# cluster, no database. Run it and the output below is what you get.
#
# The three rules this file puts together, each from a different chapter:
#
#   Chapter 16. The commit level is a mode and a count. The count INCLUDES the
#   originating node, so `nodes` count n asks for n-1 peers. `half` is a
#   majority, `all` is every node online at that moment.
#
#   Chapter 19. Four of the five levels are relative and cannot exceed their
#   own denominator; `n nodes` is absolute and can. The decision is to CAP AND
#   WARN rather than refuse - "refuse the promise the cluster cannot keep, cap
#   the instruction it can only partly follow".
#
#   Chapter 21. A ring-hash table has ONE OWNER per key. The party for a row of
#   such a table is its one owner, so a `half` or `all` configuration commits
#   on one node and the others receive the row by the asynchronous apply
#   afterwards - which is why chapter 16's guardrail refuses those two where
#   the configuration row is written rather than at commit time.
#
# Put them side by side and the question answers itself: on a one-owner table
# the cap is not partial. It is total. And the levels that get capped rather
# than refused are not the ones that can be partly followed - they are the ones
# whose number was written down by hand.
#
#   Run: python3 levels.py

LEVELS = ["none", "nodes0", "nodes1", "nodes2", "nodes3", "half", "all"]
WRITTEN = ("nodes0", "nodes1", "nodes2", "nodes3")   # an absolute count
DERIVED = ("half", "all")                            # a fraction of a set


def asked_peers(level, party, cluster):
    """Peer acknowledgements the level asks for, before any cap."""
    if level == "none":
        return 0
    if level.startswith("nodes"):
        n = int(level[5:])
        return 0 if n == 0 else n - 1        # the count includes the origin
    if level == "half":
        return (cluster // 2 + 1) - 1        # a majority, origin among them
    if level == "all":
        return cluster - 1
    raise ValueError(level)


def resolve(level, party, cluster, origin_holds=True):
    """What the cluster does with the level on a table whose party is
    `party` nodes. Returns (verdict, asked, got, copies, who is told)."""
    peers_available = (party - 1) if origin_holds else party
    asked = asked_peers(level, party, cluster)
    if level in DERIVED and party < cluster:
        # chapter 16's guardrail, enforced where the configuration is written
        return ("REFUSED at configure", asked, 0, None, "the operator, now")
    got = min(asked, peers_available)
    copies = 1 + got if origin_holds else got
    if got < asked:
        return ("capped and warned", asked, got, copies,
                "a periodic warning")
    return ("honoured", asked, got, copies, "nobody")


bar = "=" * 76
print()
print(bar)
print("1. the five levels on a table with one owner")
print(bar)
print()
print("Six nodes, a ring-placed table, the row's one owner originating its")
print("own write - the lucky case, and part 3 is the other one. Seven rows")
print("for five levels: the written count is shown at four of its values.")
print()
print("  %-8s %7s %6s %7s %-22s %s"
      % ("level", "asks", "gets", "copies", "verdict", "who is told"))
print("  " + "-" * 74)
CLUSTER = 6
rows1 = []
for lv in LEVELS:
    verdict, asked, got, copies, told = resolve(lv, 1, CLUSTER)
    rows1.append((lv, verdict, asked, got, copies))
    print("  %-8s %7d %6s %7s %-22s %s"
          % (lv, asked, got if verdict != "REFUSED at configure" else "-",
             copies if copies is not None else "-", verdict, told))
print()
capped = [r for r in rows1 if r[1] == "capped and warned"]
refused = [r for r in rows1 if r[1].startswith("REFUSED")]
print("  Every level that commits, commits with ONE copy. That is the")
print("  chapter's sentence and it is worth seeing as a column: the copies")
print("  column has no number in it other than 1, whatever was configured.")
print()
print("  Of the %d configurations above, %d are refused where the"
      % (len(LEVELS), len(refused)))
print("  configuration is written and %d are accepted there and capped at"
      % len(capped))
print("  commit. The other %d ask for nothing and get it."
      % (len(LEVELS) - len(refused) - len(capped)))

print()
print(bar)
print("2. the line is drawn on how the number was spelled")
print(bar)
print()
print("Chapter 19 states the principle behind the two treatments: refuse the")
print("promise the cluster cannot keep, cap the instruction it can only")
print("partly follow. On a one-owner table, hold that sentence against what")
print("each level actually gets:")
print()
print("  %-8s %-10s %7s %6s %s"
      % ("level", "count is", "asks", "gets", "is that partly following?"))
print("  " + "-" * 72)
for lv in LEVELS:
    if lv == "none":
        continue
    verdict, asked, got, copies, _t = resolve(lv, 1, CLUSTER)
    kind = "written" if lv in WRITTEN else "derived"
    if verdict.startswith("REFUSED"):
        note = "refused - never asked"
    elif asked == 0:
        note = "nothing was asked for"
    elif got == 0:
        note = "NO - it got none of it"
    else:
        note = "yes"
    print("  %-8s %-10s %7d %6d %s" % (lv, kind, asked, got, note))
print()
print("  So the cap is total wherever it applies. `nodes3` asks for two")
print("  acknowledgements and receives zero, and the cluster calls that")
print("  capping an instruction it could partly follow. It followed none of")
print("  it.")
print()
print("  And the two treatments do not divide along that line at all. They")
print("  divide on where the number came from:")
print()
print("  %-28s %-14s %s" % ("", "written by hand", "derived from a set"))
print("  " + "-" * 70)
print("  %-28s %-14s %s" % ("levels", "nodes0..nodes n", "half, all"))
print("  %-28s %-14s %s" % ("can exceed the party", "yes", "yes, here"))
print("  %-28s %-14s %s" % ("treatment", "cap and warn", "refuse"))
print("  %-28s %-14s %s" % ("the operator learns", "in five minutes",
                            "immediately"))
print()
print("  `all` on a six-node cluster asks five peers of a party of one and is")
print("  refused. `nodes6` asks five peers of a party of one and is accepted.")
print("  The two configurations are the same promise in different handwriting,")
print("  and only one of them is turned away.")

print()
print(bar)
print("3. the unlucky origin, and the only level that notices")
print(bar)
print()
print("The ring's owner is a function of the key and the live set, and no")
print("node can pre-check its own write - this chapter's missing fourth")
print("point. So the ordinary case is a write that originates somewhere")
print("other than the owner. Same table, origin not a holder:")
print()
print("  %-8s %7s %6s %9s %s"
      % ("level", "asks", "gets", "copies", "verdict"))
print("  " + "-" * 62)
for lv in LEVELS:
    verdict, asked, got, copies, _t = resolve(lv, 1, CLUSTER,
                                              origin_holds=False)
    print("  %-8s %7d %6s %9s %s"
          % (lv, asked, got if not verdict.startswith("REFUSED") else "-",
             copies if copies is not None else "-", verdict))
print()
print("  `nodes0` is the row that matters. It means the origin alone, and on")
print("  this table the origin does not hold the row - so the level that")
print("  promises one copy on the writer promises a copy in the one place")
print("  the row is not allowed to be. What the cluster does about that is")
print("  not the level's business: it is the write gate's, and whether the")
print("  write is refused or routed is the question ex/p1/21-column-owner")
print("  part 4 states both readings of.")
print()
print("  Which is worth naming plainly. On a ring-placed table, `nodes0` and")
print("  `nodes1` - the two cheapest levels, the ones an operator picks for a")
print("  table that does not need agreement - do not describe a reachable")
print("  state. The origin is almost never the owner.")

print()
print(bar)
print("4. the escape hatch is the only thing that changes the number")
print(bar)
print()
print("Chapter 21's own way out: let the column name a ZONE rather than a")
print("node, and the row's holders are every node of that zone. Six nodes,")
print("the same levels, four placements:")
print()
PLACE = [("no placement rule", 6), ("a zone with two nodes", 2),
         ("a zone with one node", 1), ("the ring - one owner", 1)]
print("  %-24s %6s %6s %6s %6s %6s %6s"
      % ("placement", "none", "nodes0", "nodes2", "nodes3", "half", "all"))
print("  " + "-" * 70)
best = {}
for label, party in PLACE:
    cells = []
    for lv in ("none", "nodes0", "nodes2", "nodes3", "half", "all"):
        verdict, asked, got, copies, _t = resolve(lv, party, CLUSTER)
        if verdict.startswith("REFUSED"):
            cells.append("ref")
        else:
            cells.append(str(copies))
            best[label] = max(best.get(label, 0), copies)
    print("  %-24s %6s %6s %6s %6s %6s %6s"
          % ((label,) + tuple(cells)))
print()
print("  %-24s %s" % ("most copies reachable", ""))
for label, _party in PLACE:
    print("  %-24s %d at commit" % (label, best[label]))
print()
print("  Two things fall out of that table. A zone with two nodes in it is")
print("  the ONLY placed shape that can put a second copy inside the commit,")
print("  and it does so through `nodes2` - the written count - because `half`")
print("  and `all` are refused on anything placed. And a zone with one node")
print("  in it is the ring with extra steps: the escape hatch is the zone's")
print("  population, which the placement rule does not contain and chapter")
print("  20's minimum-size warning is the only thing watching.")
print()
print("  An unplaced table reaches %d copies and is the most durable shape"
      % best["no placement rule"])
print("  here, which is chapter 19's finding about plannability arriving")
print("  again from the durability side: the table with no rule is the one")
print("  the cluster can make the strongest promises about.")

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* The level arithmetic is this file's reading of chapters 16, 19 and")
print("  21, not the product's code: `half` as a majority with the origin")
print("  among them, `all` as every node online, `n` as a count including")
print("  the origin, the cap applied to the written counts and the refusal")
print("  to the derived ones. If one of those is wrong here it is wrong the")
print("  same way in every row, which is enough for the comparison and not")
print("  enough to call an absolute number right.")
print("* Whether the guardrail refuses `half` and `all` for a ring-placed")
print("  table as well as a zone-placed one is stated for zones in chapter")
print("  20 and implied for the ring in chapter 21. Both are treated the")
print("  same way here, and the chapters do not say it in one sentence.")
print("* Nothing is timed. The second copy of a one-owner row arrives by the")
print("  asynchronous apply, and how long that takes is measured nowhere in")
print("  this book - the only measured number nearby is chapter 18's hop")
print("  transport at 1.46 ms, which is one hop and not an apply.")
print("* The warning is not read here either. Chapter 19 says the cap warns")
print("  and chapter 20 files its minimum-size warning every five minutes;")
print("  what a capped commit's warning says, and whether it names the")
print("  table, is not published.")
print("* Part 3 stops where the write gate starts. Whether a write")
print("  originating off the owner is refused or routed decides what")
print("  `nodes0` does on a ring table, and that is chapter 27's subject.")
print("* No row is written anywhere. levels.sh in this directory is the")
print("  cluster-side version, and it is the one that could tell a refusal")
print("  from a cap from a hang by their error codes.")
print()

# --- assertions ------------------------------------------------------------
# part 1: every level that commits on a one-owner table commits with one copy
assert set(r[4] for r in rows1 if r[4] is not None) == {1}, rows1
# part 1: two refused, and more than two capped
assert len(refused) == 2 and len(capped) >= 2
# part 2: the same promise, two treatments
a_all = resolve("all", 1, CLUSTER)
a_n6 = resolve("nodes6", 1, CLUSTER)
assert a_all[1] == a_n6[1] and a_all[0] != a_n6[0], (a_all, a_n6)
# part 4: only the two-node zone beats one copy among the placed shapes
assert best["a zone with two nodes"] == 2
assert best["a zone with one node"] == 1 and best["the ring - one owner"] == 1
assert best["no placement rule"] > 2
print("all assertions hold.")
print()
