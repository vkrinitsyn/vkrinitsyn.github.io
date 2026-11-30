#!/usr/bin/env python3
# 20-zone-delete-refused/delete.py - the precondition, the force flag's one
# reachable use, and why the gap was on the delete side.
#
# Simulated: an enumeration over zone states and a model of the stale map. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter:
#
#   The precondition is the useful part. A zone with a node still placed in
#   it, or a table still routed to it, is refused - and the refusal names the
#   nodes and the tables, so the operator knows what to move first. There is a
#   force flag, and it is narrow: only for a zone whose nodes are all gone.
#
#   A zone deleted under a live table is a table whose routing rule names
#   something that no longer exists, and chapter 16's read-time resolution
#   would then quietly resolve it to a default.
#
# and, about the gap that was fixed:
#
#   A deleted configuration row arrives at the other nodes as its key alone,
#   and the placement map kept the entry until the next restart. So a deleted
#   zone went on existing, in memory, on every node that had not been
#   restarted - which is the worst kind of stale, because nothing was
#   obviously wrong.
#
# Three things worth counting there. Which zone deletes are refused and in
# what order an operator can work. Which of the four reachable states the force
# flag is actually for - because "only for a zone whose nodes are all gone" and
# "a zone deleted under a live table is dangerous" are two sentences about
# overlapping cases. And how bad the stale map got, which turns out to depend
# on how far through a rolling restart the cluster is.
#
#   Run: python3 delete.py

# --- the fixture -----------------------------------------------------------
#
# Four zones in three states, because a delete is only interesting when
# something is in the way.
#
#   eu    two live nodes, two tables routed       - fully blocked
#   us    two live nodes, no table routed         - blocked by nodes alone
#   lab   node rows, both nodes gone, one table   - the force flag's case
#   old   nothing left at all                     - deletes cleanly

ZONES = ["eu", "us", "lab", "old"]

NODES = [
    # name  zone   alive
    ("n1", "eu",  True),
    ("n2", "eu",  True),
    ("n3", "us",  True),
    ("n4", "us",  True),
    ("n5", "lab", False),
    ("n6", "lab", False),
]

TABLES = [
    # name          zones it is routed to
    ("eu_events",   ["eu"]),
    ("eu_mirror",   ["eu", "us"]),
    ("lab_traces",  ["lab"]),
    ("rate_card",   None),          # no zone rule - routed nowhere in
                                    # particular, so it blocks nothing
]


def nodes_in(zone, alive_only=False):
    return [n for n, z, a in NODES
            if z == zone and (a or not alive_only)]


def tables_in(zone):
    return [t for t, zs in TABLES if zs is not None and zone in zs]


def precondition(zone, force=False, force_bypasses_tables=False):
    """Can this zone be deleted? Returns (verdict, blockers).

    The chapter's refusal names the nodes and the tables, so the blockers are
    the useful half of the answer and are returned rather than counted.

    `force_bypasses_tables` is the second reading of "only for a zone whose
    nodes are all gone" - part 3."""
    node_rows = nodes_in(zone)
    live = nodes_in(zone, alive_only=True)
    tabs = tables_in(zone)
    blockers = []
    if node_rows:
        if live:
            blockers.append("nodes placed in it and running: "
                            + ",".join(live))
        elif not force:
            blockers.append("node rows, all of them gone: "
                            + ",".join(node_rows))
    if tabs:
        if not (force and force_bypasses_tables):
            blockers.append("tables routed to it: " + ",".join(tabs))
    if blockers:
        return "REFUSED", blockers
    return "deleted", []


bar = "=" * 76
print()
print(bar)
print("1. four zones, in the three states a delete can meet")
print(bar)
print()
print("  %-6s %-16s %-10s %s"
      % ("zone", "node rows", "of them up", "tables routed to it"))
print("  " + "-" * 66)
for z in ZONES:
    rows = nodes_in(z)
    live = nodes_in(z, alive_only=True)
    print("  %-6s %-16s %-10s %s"
          % (z, ",".join(rows) or "-", ",".join(live) or "none",
             ",".join(tables_in(z)) or "-"))
print()
print("  `rate_card` has no zone rule at all, so it is routed nowhere in")
print("  particular and blocks nothing - the same collapse-to-flat that")
print("  ex/p1/20-zone-write part 2 relies on, seen from the delete side.")

print()
print(bar)
print("2. the delete, and what the refusal has to name")
print(bar)
print()
for z in ZONES:
    verdict, blockers = precondition(z)
    print("  drop zone %-5s -> %s" % (z, verdict))
    for b in blockers:
        print("        %s" % b)
    print()
print("  Two of the four are refused for two reasons each, which is why the")
print("  refusal naming them matters: an operator who moves the tables and")
print("  retries gets refused again for the nodes, and learns the second")
print("  half one round at a time if the message carries only the first.")
print()
print("Then the ORDER, which the chapter does not state and the arithmetic")
print("does. There are two things to move and two orders to move them in:")
print()
print("  %-28s %-26s %s" % ("order", "intermediate state", "safe?"))
print("  " + "-" * 70)
print("  %-28s %-26s %s"
      % ("tables first, then nodes", "a zone with nodes and no",
         "yes"))
print("  %-28s %-26s %s"
      % ("", "table - idle, inert", ""))
print("  %-28s %-26s %s"
      % ("nodes first, then tables", "a table routed to a zone",
         "NO"))
print("  %-28s %-26s %s"
      % ("", "with no nodes in it", ""))
print()
print("  The second order passes through a state the chapter names as the")
print("  dangerous one in a different context: a routing rule pointing at")
print("  something with nothing in it. Chapter 19's denominator is then zero")
print("  holders, which is the single-holder floor case its own unit test")
print("  exists for, and chapter 16's resolution has no zone to resolve")
print("  against.")
print()
print("  So the precondition is unordered and the operation is not. Moving")
print("  the tables first is the safe order, and nothing in the refusal says")
print("  so - it names both blockers and leaves the sequence to the reader.")

print()
print(bar)
print("3. the force flag has one reachable use, and two readings of it")
print(bar)
print()
print("The chapter: there is a force flag, and it is narrow - only for a zone")
print("whose nodes are all gone.")
print()
print("Four reachable states, and what each one does without the flag:")
print()
print("  %-14s %-14s %-10s %s"
      % ("nodes", "tables", "plain", "is the flag needed?"))
print("  " + "-" * 66)
states = [
    ("live", "routed", "eu"),
    ("live", "none", "us"),
    ("gone", "routed", "lab"),
    ("none", "none", "old"),
]
for nlabel, tlabel, z in states:
    verdict, _b = precondition(z)
    need = ("no - it already deletes" if verdict == "deleted"
            else "cannot help - nodes are up" if nlabel == "live"
            else "YES - this is the one")
    print("  %-14s %-14s %-10s %s" % (nlabel, tlabel, verdict, need))
print()
print("  One row. The flag is not narrow, it is a single state: nodes gone,")
print("  table still routed. Where no table is routed the plain delete")
print("  already works, and where the nodes are up the flag is for a")
print("  different situation by its own definition.")
print()
print("  And that single state is the one the chapter calls dangerous two")
print("  paragraphs later. So which precondition does the flag bypass?")
print()
print("  %-32s %-9s %s"
      % ("reading", "lab", "what is left behind"))
print("  " + "-" * 70)
for label, bypass, note in (
        ("it bypasses the NODE rows only", False,
         "nothing - the table refuses"),
        ("it bypasses whatever remains", True,
         "a rule naming a dead zone")):
    v, _b = precondition("lab", force=True, force_bypasses_tables=bypass)
    print("  %-32s %-9s %s" % (label, v, note))
print()
print("  Only the first reading is consistent with the chapter's own warning.")
print("  Under it the flag does exactly one job - clean up the configuration")
print("  rows of decommissioned hardware - and the table precondition still")
print("  binds, so no routing rule is ever left pointing at a zone that does")
print("  not exist. Under the second it is a way to reach the state the")
print("  chapter says must not be reached, and chapter 16's read-time")
print("  resolution would then quietly answer with a default.")
print()
print("  That is one sentence the chapter is missing: not that the flag is")
print("  narrow, but WHICH of the two preconditions it narrows. The sentence")
print("  as written leaves the dangerous reading available.")

print()
print(bar)
print("4. the stale map, and the rolling restart that made it worst")
print(bar)
print()
print("The gap: a deleted configuration row arrives as its key alone, and the")
print("placement map kept the entry until the next restart. The fix rebuilds")
print("the map from the rows on any configuration delete.")
print()
print("So model a cluster part-way through the rolling restart that was the")
print("only remedy before the fix. A node that has restarted has dropped the")
print("deleted zone; a node that has not still has it. Both are serving.")
print()
n = 6
print("  %-10s %-12s %-8s %10s %8s"
      % ("restarted", "still stale", "agree?", "disagreeing", "share"))
print("  %-10s %-12s %-8s %10s %8s"
      % ("", "", "", "node pairs", ""))
print("  " + "-" * 56)
total_pairs = n * (n - 1)
worst = (0, -1)
for k in range(n + 1):
    stale = n - k
    disagree = 2 * k * stale
    if disagree > worst[1]:
        worst = (k, disagree)
    print("  %-10d %-12d %-8s %10d %7.0f%%"
          % (k, stale, "yes" if disagree == 0 else "no",
             disagree, 100.0 * disagree / total_pairs))
print()
print("  The two ends agree and the middle does not, which is the finding:")
print("  the cluster's maps are MOST divided exactly half way through the")
print("  rolling restart - %d of %d ordered pairs at %d restarted of %d - and"
      % (worst[1], total_pairs, worst[0], n))
print("  a rolling restart is how an operator would deploy the fix. The")
print("  remedy passes through the worst state on its way.")
print()
print("  And nothing raises while it does. A node with the stale entry")
print("  resolves a table routed to the deleted zone against the old node")
print("  set; a restarted node resolves it against chapter 16's default. Both")
print("  answer. Neither errors. Two nodes enforcing different placement")
print("  rules for the same table is the one thing this chapter cannot")
print("  tolerate, because every rule in it is computed from the map -")
print("  ex/p1/20-map-from-rows is that claim from the other side.")
print()
print("  Which is what the chapter means by the worst kind of stale. Not that")
print("  the window is long, though it is unbounded: that the window is")
print("  QUIET.")

print()
print(bar)
print("5. the same default, opposite consequences - create against delete")
print(bar)
print()
print("Adding a zone applies live and the job waits until every member, and")
print("every linked cluster holding the catalogue, reports the zone in its")
print("own map - so created means known everywhere rather than written once.")
print("Deleting one kept the entry until a restart. Same mechanism, and the")
print("asymmetry is not an accident of which was written first.")
print()
print("An unknown zone resolves to a default. Follow that one fact through")
print("both operations:")
print()
print("  %-10s %-24s %-22s %s"
      % ("operation", "a node that has not", "so the rule", "which is"))
print("  %-10s %-24s %-22s %s"
      % ("", "caught up", "", ""))
print("  " + "-" * 72)
print("  %-10s %-24s %-22s %s"
      % ("create", "does not know the zone", "does not fire yet",
         "wasteful"))
print("  %-10s %-24s %-22s %s"
      % ("delete", "still knows the zone", "still fires", "WRONG"))
print()
print("  A zone that is not yet known means records travel further than they")
print("  need to: every node gets a copy it could have been spared. A zone")
print("  that is still known means records are withheld from nodes that")
print("  should have them, and accepted by nodes that should not.")
print()
print("  So the create job's wait is a cost-saving measure and the delete's")
print("  rebuild is a correctness one, and the gap fell on the delete side")
print("  for the reason gaps usually fall somewhere: the other side of the")
print("  same mechanism failed safe, so nothing pointed at it.")
print()
print("  Two things the fix is worth noting for. It rebuilds the map on ANY")
print("  configuration delete rather than on a zone delete, which is the")
print("  cheaper and more general shape - and it is what the roster already")
print("  did for node rows, so the fix made two paths agree rather than")
print("  adding a third.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* The fixture is four zones chosen to cover the states a delete can")
print("  meet. No deployment anywhere was measured, and the zone names,")
print("  node counts and table routings are this file's.")
print("* The force flag's reading is not settled here. Part 3 says which of")
print("  the two is consistent with the chapter's own warning; which one the")
print("  code does is a question for the author, and the answer decides")
print("  whether a routing rule can be left naming a zone that is gone.")
print("* Part 4's restart model has no time in it. It counts how divided the")
print("  maps are at each point of a rolling restart and says nothing about")
print("  how long a cluster spends there, because the window before the fix")
print("  was until the next restart and that is not a duration.")
print("* The disagreement count is ordered pairs of nodes, which is a measure")
print("  of how divided the cluster is and not of how much damage follows. A")
print("  pair that disagrees about a table nobody is writing costs nothing.")
print("* Nothing here is the product's code. The two apply paths in part 4")
print("  are a model of one sentence about what a key-only delete did to an")
print("  in-memory map.")
print("* The create side is not modelled at all, only reasoned about. What")
print("  the job waits for, how long it waits and what it does on timeout is")
print("  not published, and a linked cluster reached by a relay makes the")
print("  wait a question about two clusters - chapter 26's subject.")
print("* And nothing is timed. drop-zone.sh is the run that would put a")
print("  number on the refusal and on the rebuild; it needs a cluster with")
print("  two zones and a table to move between them.")
print()

# --- assertions ------------------------------------------------------------
# the refusal names both blockers where both exist, rather than the first
assert len(precondition("eu")[1]) == 2, precondition("eu")

# the clean case deletes, and the two live-node cases do not
assert precondition("old")[0] == "deleted"
assert precondition("eu")[0] == "REFUSED"
assert precondition("us")[0] == "REFUSED"

# the force flag: exactly one of the four states both needs it and can use it
needs = [z for _nl, _tl, z in states
         if precondition(z)[0] == "REFUSED" and not nodes_in(z, alive_only=True)]
assert needs == ["lab"], needs

# and the two readings of it disagree about what is left behind
assert precondition("lab", force=True)[0] == "REFUSED"
assert precondition("lab", force=True,
                    force_bypasses_tables=True)[0] == "deleted"

# part 4: the maps are most divided in the middle of the restart, not at an end
assert worst[0] not in (0, n), worst
assert worst[1] == 2 * (n // 2) * (n - n // 2), worst
print("all assertions hold.")
print()
