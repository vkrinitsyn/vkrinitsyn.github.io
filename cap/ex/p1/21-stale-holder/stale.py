#!/usr/bin/env python3
# 21-stale-holder/stale.py - after a move, the careful policy is the one that
# leaves a wrong copy behind.
#
# Simulated: a model of the two non-owner policies through a placement change,
# and an enumeration over the order of the two cleanup steps. No cluster, no
# database. Run it and the output below is what you get.
#
# The chapter, in two places that are worth reading together:
#
#   The non-owner policy says what a node that does not own a row does with
#   it. REJECT THE OUTSIDER refuses rows it does not own; arriving rows are
#   dropped. CONSUME THE OUTSIDER keeps a copy of every row, owned or not, and
#   keeps taking updates. The second narrows nothing.
#
#   Nothing is deleted when ownership moves. After a rule change the old
#   holders keep their rows. A reject-the-outsider holder keeps them as a
#   stale copy and drops new writes as they arrive - WHILE STILL BEING SENT
#   THEM. A consume-the-outsider holder goes on taking every update, forever.
#   The move's job records those nodes as stale holders, detaches them
#   automatically so they stop receiving the table's updates, and deletes
#   nothing unless an operator explicitly asks for a purge.
#
# Three things to get at. Which policy is left holding something wrong, which
# is not what the names suggest. Whether the two cleanup steps have an order,
# which the chapter does not say and one of the policies cares about. And what
# the default outcome of a placement change is when nobody runs a purge,
# which is the common case because a purge has to be asked for.
#
#   Run: python3 stale.py

NODES = ["n1", "n2", "n3", "n4"]
POLICIES = ["reject the outsider", "consume the outsider"]

bar = "=" * 76
print()
print(bar)
print("1. one move, two policies, and what each node is left holding")
print(bar)
print()
print("A placed table moves from n1 and n2 to n3 and n4. One row, value 7 at")
print("the moment of the move, updated to 8 afterwards. What each node holds")
print("once the write has been applied, before any cleanup:")
print()
print("  %-6s %-15s %-20s %s"
      % ("node", "after the move", "reject the outsider",
         "consume the outsider"))
print("  " + "-" * 70)
OLD, NEW = ["n1", "n2"], ["n3", "n4"]
state = {}
for n in NODES:
    role = "an owner" if n in NEW else "a stale holder"
    if n in NEW:
        reject = consume = "8 - current"
    else:
        reject = "7 - STALE, kept"
        consume = "8 - kept, current"
    state[n] = (reject, consume)
    print("  %-6s %-15s %-20s %s" % (n, role, reject, consume))
print()
wrong_reject = sum(1 for n in NODES if "STALE" in state[n][0])
wrong_consume = sum(1 for n in NODES if "STALE" in state[n][1])
print("  copies that disagree with the owner:  reject %d, consume %d"
      % (wrong_reject, wrong_consume))
print()
print("  Which is the wrong way round from the names. The policy that")
print("  REFUSES rows it does not own is the one left holding a value that")
print("  is not true any more; the policy that takes everything is left")
print("  holding a copy that still agrees with the owner.")
print()
print("  And reject-the-outsider gets nothing for it. It did not save the")
print("  storage - the rows are still there, the chapter says nothing is")
print("  deleted when ownership moves - and it did not save the traffic")
print("  either, because the updates are still being sent to it and dropped")
print("  on arrival. It paid for both and kept neither.")
print()
print("  %-32s %-15s %s" % ("after the move, before cleanup",
                            "reject", "consume"))
print("  " + "-" * 66)
print("  %-32s %-15s %s" % ("rows still stored", "yes", "yes"))
print("  %-32s %-15s %s" % ("updates still sent to it", "yes", "yes"))
print("  %-32s %-15s %s" % ("updates applied", "no", "yes"))
print("  %-32s %-15s %s" % ("what it holds", "a wrong value",
                            "the right value"))
print("  %-32s %-15s %s" % ("what it is for now", "nothing", "a reader"))

print()
print(bar)
print("2. the two cleanup steps, and whether they have an order")
print(bar)
print()
print("The job records the stale holders and detaches them; a purge deletes")
print("the rows and happens only if an operator asks. Two steps, so two")
print("orders, and the chapter gives neither:")
print()
rows2 = []
for policy in POLICIES:
    for order in ("detach, then purge", "purge, then detach"):
        if order == "detach, then purge":
            left, why = "nothing", "nothing arrives after it"
        else:
            if policy == "reject the outsider":
                left, why = "nothing", "arrivals are dropped anyway"
            else:
                left, why = "ROWS AGAIN", "it consumed what arrived"
        rows2.append((policy, order, left, why))
print("  %-9s %-20s %-12s %s"
      % ("policy", "order", "left behind", "why"))
print("  " + "-" * 72)
for policy, order, left, why in rows2:
    print("  %-9s %-20s %-12s %s"
          % (policy.split()[0], order, left, why))
print()
bad = [r for r in rows2 if r[2] != "nothing"]
print("  %d of the %d combinations leaves rows behind, and it is the one"
      % (len(bad), len(rows2)))
print("  where an operator purged a node that was still being sent updates")
print("  it accepts. The purge succeeded; the rows came back.")
print()
print("  So the order matters for one policy and not for the other, which is")
print("  the awkward kind of rule: an operator who learned the safe order on")
print("  a reject-the-outsider table learned nothing that protects them on a")
print("  consume-the-outsider one. Detach first is right in all four cases")
print("  and the chapter does not say it.")

print()
print(bar)
print("3. the window, and which policy makes it visible")
print(bar)
print()
print("Between the move and the detach the stale holders are still receiving")
print("the table's updates. The job detaches them automatically, so the")
print("window is however long that takes - which is not published anywhere.")
print("What happens inside it is policy-shaped:")
print()
print("  %-22s %s" % ("reject the outsider",
                      "receives every update and drops it."))
print("  %-22s %s" % ("", "Visible only as traffic, and the rows"))
print("  %-22s %s" % ("", "it holds freeze at the move."))
print("  %-22s %s" % ("consume the outsider",
                      "receives every update and applies it."))
print("  %-22s %s" % ("", "Indistinguishable from an owner, which"))
print("  %-22s %s" % ("", "is the problem and the consolation."))
print()
print("  The consolation is that nothing is wrong while the window is open.")
print("  The problem is that nothing marks the moment it closes: a")
print("  consume-the-outsider node that is detached stops being current at")
print("  an instant nobody records, and from then on it is the first")
print("  policy's situation with none of the warning signs - no dropped")
print("  updates, no traffic to notice, just a copy that was right until it")
print("  was not.")

print()
print(bar)
print("4. what a reader gets from a stale holder")
print(bar)
print()
print("This is the question the chapter does not answer and the one an")
print("application notices. Two readings, and the difference is the whole")
print("value of the row:")
print()
print("  %-30s %-16s %s" % ("if a local read", "a stale holder",
                            "where that lives"))
print("  " + "-" * 70)
print("  %-30s %-16s %s" % ("prefers the local copy", "answers 7",
                            "unstated"))
print("  %-30s %-16s %s" % ("goes to the owner", "answers 8",
                            "chapter 27"))
print()
print("  Chapter 27 is named in this part as how a node reads and writes")
print("  rows it does not hold, which is the second reading. The first is")
print("  what a reader would expect of a PostgreSQL table that has the rows")
print("  in it - and a detached stale holder has exactly that: a local table")
print("  with rows in it and nothing arriving to correct them.")
print()
print("  Neither is claimed here. What is worth claiming is that the answer")
print("  decides whether an un-purged stale holder is a storage cost or a")
print("  correctness one, and that is a large difference to leave to a")
print("  chapter five ahead.")

print()
print(bar)
print("5. nobody runs a purge, so count what accumulates")
print(bar)
print()
print("A purge deletes nothing unless an operator explicitly asks, and the")
print("detach is automatic. So the default history of a table that has been")
print("re-placed a few times is this, on a four-node cluster with two")
print("holders at a time:")
print()
print("  %-8s %-10s %-14s %-14s %s"
      % ("moves", "owners", "stale (reject)", "stale (consume)", "copies"))
print("  " + "-" * 66)
for moves in range(0, 4):
    stale = min(2 * moves, len(NODES) - 2)
    print("  %-8d %-10d %-14d %-14d %d"
          % (moves, 2, stale, stale, 2 + stale))
print()
print("  The two stale columns are the same count and not the same thing.")
print("  Under reject-the-outsider those are copies that disagree with the")
print("  owner, one per move, kept until somebody asks for a purge. Under")
print("  consume-the-outsider they are copies that agreed with the owner")
print("  until the moment each was detached.")
print()
print("  On a four-node cluster the count saturates, because there is")
print("  nowhere left to be stale. On a larger one it does not: the ceiling")
print("  is the cluster, and a table re-placed often enough is a table")
print("  stored everywhere - which is the shape the chapter describes")
print("  consume-the-outsider as having DELIBERATELY, arrived at by")
print("  accident, one move at a time, with the copies wrong instead of")
print("  right.")
print()
print("  And this is the honest reading of \"a placement change is not a data")
print("  migration\". The chapter says it as a virtue, and it is one - the")
print("  system does not pretend to move data it has not moved. The cost of")
print("  that honesty is that the old copy is now the operator's problem,")
print("  and the only mechanism that solves it has to be asked for by name.")

print()
print(bar)
print("6. what this cannot show")
print(bar)
print()
print("* Nothing here is the product's code. The two policies, the retention")
print("  after a move, the automatic detach, the manual purge and the")
print("  sentence that the updates are still sent are the chapter's; the")
print("  inversion in part 1, the order enumeration in part 2, the window in")
print("  part 3 and the accumulation in part 5 are this file's.")
print("* The detach has no duration here, because it has none in the book.")
print("  Part 3's window is a shape, not a measurement.")
print("* What a local read of a stale holder returns is not stated anywhere")
print("  in this part. Part 4 gives both readings and claims neither, and it")
print("  is the single most useful thing the author could add.")
print("* Whether the purge is per table, per node or per rule is not")
print("  published either, so part 5 counts copies rather than purge")
print("  operations.")
print("* No row is written anywhere, and nothing is timed. move.sh in this")
print("  directory is the cluster-side version: it can see the stale copies")
print("  and the frozen values, and it cannot reach the detach or the purge,")
print("  because this book names no call for either.")
print()

# --- assertions ------------------------------------------------------------
# part 1: the careful-sounding policy is the one holding a wrong value
assert wrong_reject == 2 and wrong_consume == 0
# part 2: exactly one of the four combinations leaves rows behind
assert len(bad) == 1, bad
assert bad[0][0] == "consume the outsider"
assert bad[0][1] == "purge, then detach"
# part 5: the stale count saturates on this cluster
assert 2 + min(2 * 3, len(NODES) - 2) == len(NODES)
print("all assertions hold.")
print()
