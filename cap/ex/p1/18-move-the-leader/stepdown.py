#!/usr/bin/env python3
# 18-move-the-leader/stepdown.py - why an operator's handover found a bug
# that automatic elections had been missing.
#
# Simulated: a state machine written from the chapter's prose. No cluster, no
# database, no network. Run it and the output below is what you get.
#
# The chapter's paragraph:
#
#   When the cluster confirmed a new leader, the incumbent repointed its idea
#   of who leads - and never changed its own state. So the old leader went on
#   believing it was the leader, logging a discrepancy, indefinitely: two
#   nodes each holding the same term. The defect was not new. Automatic
#   elections almost never reach it, because the leader that is being
#   replaced is usually down and not logging anything; an operator handover
#   reaches it every single time, because the old leader is healthy by
#   construction.
#
# That is a claim about REACHABILITY, and reachability is the kind of claim a
# model can check. Two handlers, differing by one rule, run over every way a
# leader can be replaced. The question is not "is there a bug" - the project
# found it and fixed it - but "which paths reach it, and how often".
#
#   Run: python3 stepdown.py

LEADER, FOLLOWER, DOWN = "leader", "follower", "down"


class Node:
    def __init__(self, nid, role=FOLLOWER, term=7):
        self.id = nid
        self.role = role
        self.term = term
        self.leads = nid if role == LEADER else None   # who this node thinks
        self.discrepancies = 0

    def __repr__(self):
        return "%s(%s, term %d, thinks %s leads)" % (
            self.id, self.role, self.term, self.leads)


def confirm_buggy(node, new_leader, term):
    """The handler as it was. One line, and the line that is missing is the
    whole defect: the pointer moves, the node's own role does not."""
    if node.role == DOWN:
        return False                      # a down node runs no handler
    node.leads = new_leader
    if node.role == LEADER and node.id != new_leader:
        # Each tick afterwards it notices that it leads and that someone else
        # leads, and says so. Nothing in this handler can ever resolve it.
        node.discrepancies += 1
    return True


def confirm_fixed(node, new_leader, term):
    """The handler as it is. An incumbent steps down when the cluster
    confirms someone else."""
    if node.role == DOWN:
        return False
    node.leads = new_leader
    node.term = max(node.term, term)
    if node.id != new_leader and node.role == LEADER:
        node.role = FOLLOWER              # the one sentence that was missing
    return True


def two_leaders(nodes):
    live = [n for n in nodes if n.role == LEADER]
    return len(live) > 1


def cluster(incumbent_role=LEADER):
    """Three nodes. node1 leads; node2 and node3 follow."""
    return [Node("node1", incumbent_role), Node("node2"), Node("node3")]


# --- the four ways a leader gets replaced -----------------------------------
#
# Each returns (label, how the incumbent is when the confirm is delivered,
# whether a later event delivers the confirm to it after all).

# `later` says what reaches the incumbent afterwards, and it is the whole
# difference between row 2 and row 3:
#
#   None       nothing: it was up and got the confirm at the time
#   "learn"    it comes back from the dead and learns the term from its
#              peers, which is a different code path and one the chapter
#              does not describe as defective
#   "confirm"  it was alive the whole time and simply unreachable, so the
#              confirm it missed arrives when the partition heals - through
#              the same handler, while it still believes it leads

SCENARIOS = [
    ("operator handover, incumbent healthy", LEADER, None,
     "the chapter's own case: an operator says 'that node, now', and the "
     "node being replaced is working perfectly"),
    ("automatic election, incumbent crashed", DOWN, "learn",
     "the usual cause: the leader is gone, which is why there is an "
     "election at all"),
    ("automatic election, incumbent partitioned", DOWN, "confirm",
     "the awkward middle: the incumbent is running and reachable by nobody, "
     "so it misses the confirm and then gets it"),
    ("operator handover, incumbent restarting", DOWN, "learn",
     "an operator moving leadership off a node that is being restarted "
     "anyway - the easy case, and the one that hides the bug"),
]

bar = "=" * 74
print()
print(bar)
print("1. one handover, two handlers")
print(bar)
print()
print("node1 leads at term 7. The operator promotes node2. The cluster")
print("confirms node2 at term 8, and every live node is told.")
print()
for name, handler in (("as it was", confirm_buggy), ("as it is", confirm_fixed)):
    nodes = cluster()
    for n in nodes:
        handler(n, "node2", 8)
    nodes[1].role = LEADER                 # node2 takes the role it was given
    nodes[1].term = 8
    print("  %s:" % name)
    for n in nodes:
        print("      %r" % n)
    print("      two nodes hold the leader role: %s" % two_leaders(nodes))
    print("      node1's discrepancy log:        %d and counting"
          % nodes[0].discrepancies
          if nodes[0].discrepancies else
          "      node1's discrepancy log:        silent")
    print()
print("  The second handler differs by one sentence. That sentence is the")
print("  whole fix, and the chapter is right that it is one sentence.")

print()
print(bar)
print("2. which paths reach the handler at all")
print(bar)
print()
print("The defect needs the incumbent to RUN the confirm handler while it")
print("still believes it leads. A crashed node runs nothing. So the")
print("question for each way of replacing a leader is simply whether the")
print("incumbent is up when the confirm arrives.")
print()
print("  %-42s %9s %9s %7s" % ("how leadership changed", "at the",
                                   "and then", "two"))
print("  %-42s %9s %9s %7s" % ("", "time", "later", "leaders"))
print("  " + "-" * 70)
reach = {}
for label, state, later, _why in SCENARIOS:
    nodes = cluster(state)
    now = confirm_buggy(nodes[0], "node2", 8)
    nodes[1].role = LEADER
    nodes[1].term = 8
    if later == "learn":
        # Back from the dead: it learns the term from its peers. A different
        # path, and the chapter does not describe it as defective.
        nodes[0].role = FOLLOWER
        nodes[0].term = 8
        nodes[0].leads = "node2"
        eventual = "learns"
    elif later == "confirm":
        # It was alive the whole time, just unreachable. The confirm it
        # missed arrives on the heal, through the handler, while it still
        # believes it leads.
        nodes[0].role = LEADER
        eventual = "yes" if confirm_buggy(nodes[0], "node2", 8) else "no"
    else:
        eventual = "-"
    bad = two_leaders(nodes)
    reach[label] = (now, eventual, bad)
    print("  %-42s %9s %9s %7s" % (label, "yes" if now else "no", eventual,
                                   "YES" if bad else "no"))
print()
print("  Two rows of four reach it, and they are not the same kind of two.")
print()
print("  The operator handover reaches it AT THE TIME, every time, because")
print("  the node being replaced is healthy by construction - that is what")
print("  an operator handover IS.")
print()
print("  The healed partition reaches it LATER, and only in the one")
print("  automatic case where the incumbent never actually stopped running.")
print("  Note what that row looks like from the outside: a node comes back")
print("  from a partition and logs a leadership discrepancy. Everything")
print("  about a healed partition is suspicious, so the discrepancy reads as")
print("  a symptom of the partition rather than as a defect of its own.")
print()
print("  Which is the chapter's point and the general lesson under it: a")
print("  feature that walks an existing path in a new order is the cheapest")
print("  bug-finder a project has - not because it tries harder, but")
print("  because it reaches a state the old paths reached only while")
print("  everything else was also broken.")

print()
print(bar)
print("3. how often the automatic path would have found it")
print(bar)
print()
print("Automatic elections happen because something went wrong with the")
print("leader. Say a share q of them follow a crash - a node that is gone,")
print("runs no handler, logs nothing - and the rest follow a partition, where")
print("the incumbent is alive and gets the confirm when the partition heals.")
print()
print("Then the automatic path reaches the defect at rate 1 - q, and the")
print("operator path reaches it at rate 1. No value of q makes those equal.")
print()
print("  %10s %22s %22s" % ("q", "automatic reaches", "operator reaches"))
print("  " + "-" * 56)
for q in (0.99, 0.95, 0.9, 0.75, 0.5):
    print("  %10.2f %21.0f%% %21.0f%%" % (q, (1 - q) * 100, 100.0))
print()
print("  The first row is the one worth sitting with. At q = 0.99 the")
print("  automatic path reaches the defect once in a hundred elections, and")
print("  the handover feature reached it on its first run. Those two")
print("  sentences are about the same code.")
print()
print("  So the cost of the defect was never the defect. It was the hundred")
print("  elections: a system can be exercised correctly, repeatedly, for a")
print("  long time, and still leave one branch unvisited, because the thing")
print("  that selects the branch is not the test's choice - it is whether")
print("  the old leader happened to be alive.")
print()
print("  Note what is NOT claimed: no value of q is published anywhere in")
print("  this book, and the table is a sensitivity, not a measurement. What")
print("  the model shows is the shape - the operator path is at 100% for")
print("  every q - and the shape is the chapter's claim.")

print()
print(bar)
print("4. the force flag, and why both halves of it are right")
print(bar)
print()
print("The promote request carries a force flag that bypasses the")
print("receiver's anti-bouncing guard and the candidate's own eligibility")
print("gate, and the automatic path never sets it.")
print()
print("Model the guard as the chapter describes its purpose: a promote")
print("request is dropped if leadership changed within the last W seconds.")
print("Then take a node that is flapping - coming back and nominating itself")
print("every few seconds - and an operator who issues one command.")
print()
W = 10.0
FLAP_EVERY = 2.5
print("  guard window W           %.0f s" % W)
print("  flapping node nominates  every %.1f s" % FLAP_EVERY)
print()
attempts = [(t, "flapping node", False) for t in
            (0.0, 2.5, 5.0, 7.5, 10.0, 12.5, 15.0, 17.5)]
attempts.append((1.0, "operator, forced", True))
attempts.append((1.0, "operator, unforced", False))
attempts.sort()
last_change = -W            # nothing has changed yet when the clock starts
print("  %6s  %-22s %8s %10s" % ("t", "who", "forced", "outcome"))
print("  " + "-" * 52)
accepted_unforced = dropped_unforced = 0
op_forced = op_unforced = None
for t, who, forced in attempts:
    within = (t - last_change) < W
    if forced or not within:
        outcome = "accepted"
        if who == "flapping node":
            last_change = t
            accepted_unforced += 1
    else:
        outcome = "dropped"
        if who == "flapping node":
            dropped_unforced += 1
    if who == "operator, forced":
        op_forced = outcome
    if who == "operator, unforced":
        op_unforced = outcome
    print("  %6.1f  %-22s %8s %10s" % (t, who, "yes" if forced else "no",
                                       outcome))
print()
print("  the flapping node: %d accepted, %d dropped in %.0f s"
      % (accepted_unforced, dropped_unforced, attempts[-1][0]))
print("  the operator, with the flag:    %s" % op_forced)
print("  the operator, without the flag: %s" % op_unforced)
print()
print("  Both halves of the asymmetry earn their place, and the second half")
print("  is the one that is easy to get wrong:")
print()
print("  * WITHOUT the guard, the flapping node takes leadership %d times"
      % (accepted_unforced + dropped_unforced))
print("    instead of %d, and every one of those is an election the cluster"
      % accepted_unforced)
print("    pays for - about twelve seconds of settling each, by the")
print("    chapter's own measurement.")
print("  * WITHOUT the force flag, the operator's command is dropped exactly")
print("    when it is most needed. An operator moves leadership BECAUSE")
print("    something just happened, so the command arrives inside the guard")
print("    window almost by definition. A handover feature without the flag")
print("    would look broken and intermittent, which is worse than looking")
print("    broken.")

print()
print(bar)
print("5. what the flag costs, which the chapter does not price")
print(bar)
print()
print("The flag bypasses two gates, and the chapter's sentence is about the")
print("first one. The second is the candidate's own eligibility gate: a node")
print("that would have refused to nominate itself can be promoted anyway.")
print()
print("So the honest statement of the asymmetry is longer than the")
print("chapter's:")
print()
print("  an operator saying 'that node, now' should not be second-guessed")
print("  by a heuristic - AND the operator is now the only thing checking")
print("  whether that node is a reasonable leader.")
print()
print("Which is a real cost, and the book has the two tools for it already:")
print("chapter 13's roster is where a node's standing is readable, and")
print("chapter 15's version payload is where 'how far behind is it' is")
print("readable. who-leads.sql reads both before the handover rather than")
print("after, because reading them after is how you find out.")
print()
print("No measurement here. The cost of promoting a node that is behind is")
print("not published, and the size of it depends on how far behind.")

print()
print(bar)
print("6. what this model cannot show")
print(bar)
print()
print("* It is written from the chapter's prose and not from the code. It")
print("  shows that a protocol described this way HAS the defect and that")
print("  the operator path reaches it every time. It is not evidence about")
print("  what any particular build did - the project's own test is, and the")
print("  chapter cites it.")
print("* The term mechanics are deliberately thin. Whether a forced election")
print("  bumps the term, and by how much, is not something this book")
print("  specifies; the model keeps the incumbent's term untouched by a")
print("  confirm, which is the behaviour the chapter describes, and does not")
print("  guess at the rest.")
print("* The recovery path is assumed sound. A node that was down when the")
print("  confirm went out learns the term from its peers on the way back,")
print("  and nothing in the chapter says that path was defective. If it")
print("  were, row 2 of part 2 would change and the whole argument would")
print("  change with it.")
print("* The guard window W, the flapping interval and q are all invented")
print("  for the illustration. None is published.")
print("* Twelve seconds of settling is a measurement, not a model output.")
print("  Nothing here derives it, and handover.sh is where it would be")
print("  checked.")
print()

# --- assertions ------------------------------------------------------------
# 1. the old handler breaks on the operator path and the new one never does
nodes = cluster()
for n in nodes:
    confirm_buggy(n, "node2", 8)
nodes[1].role = LEADER
assert two_leaders(nodes), "the buggy handler should leave two leaders"
assert nodes[0].discrepancies == 1

for label, state, _later, _why in SCENARIOS:
    nodes = cluster(state)
    for n in nodes:
        confirm_fixed(n, "node2", 8)
    nodes[1].role = LEADER
    assert not two_leaders(nodes), label

# 2. the crashed-incumbent path never reaches the handler, the operator one
#    always does
assert reach["automatic election, incumbent crashed"] == (False, "learns", False)
assert reach["operator handover, incumbent healthy"] == (True, "-", True)
# the healed partition is the one automatic path that does reach it
assert reach["automatic election, incumbent partitioned"] == (False, "yes", True)
assert reach["operator handover, incumbent restarting"] == (False, "learns", False)

# 3. the force flag is what gets an operator past the guard
assert op_forced == "accepted" and op_unforced == "dropped"
assert dropped_unforced > accepted_unforced

print("all assertions hold.")
print()
