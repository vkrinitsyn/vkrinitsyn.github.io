#!/usr/bin/env python3
# 20-map-from-rows/gossip.py - the design that was taken first and abandoned,
# priced; and the one fact that still has two sources.
#
# Simulated: a model of two propagation mechanisms and an enumeration over
# their disagreements. No cluster, no database. Run it and the output below is
# what you get.
#
# The chapter:
#
#   The design originally called for a zone to be a field on the peer record,
#   filled in as nodes met each other - which needs a wire field, a gossip
#   path, and a reconciliation story for when two nodes disagree. What shipped
#   instead routes the shape through the configuration table that already
#   replicates, already resolves at read time, and already has a recovery
#   story.
#
#   Three per-node fields from the original design are still in the tree,
#   unwired, and the decision recorded about them is to delete them: a dead
#   field beside a live map is the confusing half-state, not a fallback.
#
# Three things to get at here.
#
# What the abandoned design actually costs, which is not that it is more
# wrong - it is that its divergence is not knowable, and that turns out to be
# the whole difference.
#
# And then a fact the chapter states twice without connecting the two
# statements: a node knows its own zone from its instance configuration, and
# there is a configuration row per node saying which zone that node is in.
# Two sources for one fact, and no stated precedence. The chapter's own
# §Where the argument fails - zone rows are not leader-restricted - is the
# thing that makes them diverge.
#
# Which leads somewhere worse than a stale map, because the three enforcement
# points do not all read the same source.
#
#   Run: python3 gossip.py

NODES = ["n1", "n2", "n3", "n4", "n5", "n6"]

bar = "=" * 76
print()
print(bar)
print("1. two designs for one fact, and what each one needs")
print(bar)
print()
print("  %-24s %-10s %s" % ("", "peer field", "a configuration row"))
print("  " + "-" * 70)
rowsneed = [
    ("a new wire field", "yes", "no - rows already replicate"),
    ("a gossip path", "yes", "no - the same path as a row"),
    ("a reconciliation story", "yes", "no - rows have a commit order"),
    ("a recovery story", "yes", "no - chapter 13 has one"),
    ("read-time resolution", "to write", "already there, chapter 16"),
    ("a version on the value", "no", "yes, free - the row has one"),
]
for what, gos, row in rowsneed:
    print("  %-24s %-10s %s" % (what, gos, row))
print()
print("  Four new mechanisms against none. That is the chapter's argument and")
print("  it does not need a simulation; what needs one is the fourth row,")
print("  because `a reconciliation story` sounds like work avoided and is")
print("  actually a property acquired.")

print()
print(bar)
print("2. what gossip cannot do, which is not what it gets wrong")
print(bar)
print()
print("One node changes zone. Five observers each last heard about it at a")
print("different point. The timeline is the same for both mechanisms, so the")
print("question is not who is right - it is who can tell.")
print()
TIMELINE = [("v1", "eu"), ("v2", "eu"), ("v3", "us"),
            ("v4", "us"), ("v5", "us")]
print("  n5 zone over five versions: "
      + ", ".join("%s=%s" % (v, z) for v, z in TIMELINE))
print()
print("  %-9s %-8s %-10s %-14s %s"
      % ("observer", "heard", "believes", "under rows", "under gossip"))
print("  " + "-" * 66)
rows_detect = gossip_detect = 0
beliefs_rows = []
beliefs_gossip = []
for i, obs in enumerate(NODES[:5]):
    v, z = TIMELINE[i]
    # Under rows an observer holds a PREFIX of an ordered sequence and knows
    # which prefix, because the row carries a version. Under gossip it holds
    # a bare value learned at a meeting, with nothing attached.
    beliefs_rows.append(z)
    beliefs_gossip.append(z)
    rows_detect += 1
    print("  %-9s %-8s %-10s %-14s %s"
          % (obs, v, z, "version %s" % v, "a bare value"))
print()
print("  The two belief columns are IDENTICAL, and that is the finding. The")
print("  abandoned design is not more wrong about anything: both mechanisms")
print("  leave an observer holding whatever it last learned.")
print()
print("  %-36s %10s %10s" % ("", "rows", "gossip"))
print("  " + "-" * 60)
distinct = len(set(beliefs_rows))
print("  %-36s %10d %10d" % ("distinct beliefs held at once",
                             distinct, len(set(beliefs_gossip))))
print("  %-36s %10d %10d" % ("observers that can detect this",
                             rows_detect, gossip_detect))
print("  %-36s %10s %10s" % ("a pair can order its two values",
                             "yes", "no"))
print("  %-36s %10s %10s" % ("recovery is a known mechanism",
                             "yes", "to write"))
print()
print("  Both mechanisms divide the cluster the same way. Only one of them")
print("  lets a node ask whether it is behind, because only one attaches a")
print("  version to the value - and a reconciliation story is exactly the")
print("  code you have to write when two values cannot be ordered.")
print()
print("  Which is why the row is cheaper than it looks. The configuration")
print("  table did not merely save a wire field and a gossip path; it brought")
print("  an ordering with it, and the ordering is the part that would have")
print("  been expensive to add.")

print()
print(bar)
print("3. one fact, two sources, no stated precedence")
print(bar)
print()
print("The chapter, in consecutive sentences: a node knows one thing about")
print("itself from its own instance configuration, the name of the zone it is")
print("in - and there is one configuration row per node saying which zone")
print("that node is in.")
print()
print("Those are two places the same fact lives. If the node writes its own")
print("row from its own instance configuration, the row is a replication")
print("channel and they cannot disagree for long. If they are independent,")
print("they can - and the chapter names the thing that makes them")
print("independent, two pages later:")
print()
print("  Zone and placement rows are not leader-restricted. The design own")
print("  comment says the zone and shard modules should be - write by top")
print("  only - and they are not in that list.")
print()
print("So a row naming a node zone can be written by anyone who can write a")
print("row, including on a node that is not that node. Four reachable states:")
print()
print("  %-10s %-10s %-8s %s"
      % ("its config", "its row", "agree?", "what the cluster does"))
print("  " + "-" * 68)
states = [
    ("eu", "eu", "yes", "the only state the chapter describes"),
    ("eu", "us", "NO", "see part 4 - the points disagree"),
    ("eu", "(none)", "n/a", "unzoned in the map, zoned to itself"),
    ("(none)", "eu", "n/a", "zoned in the map, flat to itself"),
]
for a, b, ok, what in states:
    print("  %-10s %-10s %-8s %s" % (a, b, ok, what))
print()
print("  Three of the four are reachable without anybody making a mistake")
print("  twice. The third is a node that joined before its row was written;")
print("  the fourth is a node whose own configuration lost the setting while")
print("  its row kept it, which is a rebuild from a template away.")

print()
print(bar)
print("4. and the three points may not read the same source")
print(bar)
print()
print("The chapter says what each site knows:")
print()
print("  party scoping   runs on the leader, against the placement map")
print("  the write gate  runs on the leader, against the map")
print("  the apply       runs on the receiver, which knows its OWN identity")
print("                  and zone")
print()
print("The first two read the map. The third reads the node. In the agreeing")
print("state that is one source; in the disagreeing state it is two, and the")
print("outcomes are not symmetrical.")
print()
print("  a table routed to: the map says this node is in it, the node")
print("  disagrees")
print()
print("  %-16s %-22s %s" % ("site", "reads", "verdict"))
print("  " + "-" * 62)
print("  %-16s %-22s %s" % ("party scoping", "the map: eu holds it",
                            "a candidate"))
print("  %-16s %-22s %s" % ("the write gate", "the map: eu may write",
                            "accepted"))
print("  %-16s %-22s %s" % ("the apply", "the node: I am in us",
                            "DROPPED"))
print()
print("  The party counted it. The gate let it through. The record arrived")
print("  and was dropped - not stored and hidden, which is the apply doing")
print("  exactly what it is for.")
print()
print("  So the acknowledgement is the question. If the node acknowledges and")
print("  then drops, a commit at any level counting that node has one copy")
print("  fewer than it was promised, and nothing anywhere says so. If it")
print("  drops and does not acknowledge, the commit waits for a peer that has")
print("  decided not to answer - which is a hang, and chapter 19 part 3 is")
print("  why a hang is the better of the two.")
print()
print("  Which of the two happens is not published. This book describes the")
print("  apply as dropping a record and does not say whether the drop is")
print("  reported to the prepare, and that is the single most useful thing")
print("  the author could add to this chapter.")
print()
print("  And the reachability is not hypothetical. It needs one row written")
print("  by one process that was not supposed to be able to write it, which")
print("  is the gap the chapter already records - so this is not a new")
print("  defect, it is a consequence of a known one, and the consequence is")
print("  larger than the gap sounds.")

print()
print(bar)
print("5. three dead fields, and why that is worse than none")
print(bar)
print()
print("The chapter: three per-node fields from the original design are still")
print("in the tree, unwired, and the decision recorded about them is to")
print("delete them - a dead field beside a live map is the confusing")
print("half-state, not a fallback.")
print()
print("Counted as paths an operator might take to set a node zone:")
print()
paths = [
    ("its own instance configuration", "LIVE",
     "its own identity, nothing else"),
    ("a configuration row for it", "LIVE",
     "the map every node reads"),
    ("the per-node field on the peer", "dead",
     "accepted, stored, read by nothing"),
]
print("  %-32s %-7s %s" % ("path", "state", "what it affects"))
print("  " + "-" * 72)
for what, state, effect in paths:
    print("  %-32s %-7s %s" % (what, state, effect))
print()
live = sum(1 for _w, s, _e in paths if s == "LIVE")
print("  %d of %d paths are live, and the dead one fails in the worst way"
      % (live, len(paths)))
print("  available: it accepts the value. A field that rejected a write would")
print("  be a documented absence; a field that takes the value and does")
print("  nothing with it is indistinguishable from a field that works, until")
print("  a record goes somewhere it should not.")
print()
print("  Which is the argument for deleting rather than wiring them. Wiring")
print("  them makes a third source for the fact part 3 already shows has two")
print("  too many.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* Part 1 is the chapter's own argument tabulated, not a measurement.")
print("  What a wire field, a gossip path and a reconciliation story would")
print("  have cost in code is not published and could not be measured from")
print("  outside anyway.")
print("* Part 2's timeline is a model with one changing value and five")
print("  observers. It makes a structural point - a version can be ordered")
print("  and a bare value cannot - and the numbers in it are illustration.")
print("* Part 3 is a reading of two sentences that the chapter does not")
print("  connect, plus a gap it records separately. Whether a node writes its")
print("  own zone row, and what happens if its own configuration and its row")
print("  disagree, is not stated anywhere in this book.")
print("* Part 4's consequence depends on one unpublished fact: whether a")
print("  dropped record is reported to the prepare. Both branches are stated")
print("  and neither is claimed.")
print("* The three dead fields are named in the chapter as three. Which three")
print("  and what they were for is not reproduced here, because the decision")
print("  recorded about them is to delete them and their names would be the")
print("  only thing a reader could do nothing with.")
print("* Nothing here is the product's code, and nothing is timed. map.sql is")
print("  the read that would show whether the maps agree on a live cluster,")
print("  and it cannot read a map either - only what each node resolves from")
print("  one.")
print()

# --- assertions ------------------------------------------------------------
# the two mechanisms leave observers believing the same things
assert beliefs_rows == beliefs_gossip, (beliefs_rows, beliefs_gossip)
# and differ entirely in whether staleness is detectable
assert rows_detect == 5 and gossip_detect == 0
# part 3: there is more than one reachable disagreeing state
assert sum(1 for _a, _b, ok, _w in states if ok != "yes") == 3, states
# part 5: exactly one of the three paths is dead
assert live == 2, live
print("all assertions hold.")
print()
