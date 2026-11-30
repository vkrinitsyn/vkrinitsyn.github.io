#!/usr/bin/env python3
# 19-denominator/party.py - the defect that made every scoped write fail,
# and the second one hiding behind it.
#
# Simulated: two implementations of one piece of arithmetic, enumerated. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter:
#
#   For a while the party was drawn from the node set and sized from the
#   cluster... Ten nodes, a table routed to one zone that holds two of them,
#   the default commit level of half. The arithmetic sized the party against
#   the whole cluster and asked for five peers. The scope offered one...
#   The same mistake lived one phase later... Even with the party fixed, the
#   prepare and the commit sized their acknowledgement thresholds from the
#   peer list too - so a correctly built party of one would have gone on to
#   wait for five acks and hung.
#
# Two bugs, one phase apart, and the second is invisible while the first is
# there. That is a claim about a pair of code paths, and a pair of code paths
# can be written down and run over every configuration.
#
#   Run: python3 party.py

# --- the five commit levels, from chapter 16 -------------------------------
#
# Each returns (slots, acks) - how many nodes the party seats, and how many
# acknowledgements the prepare and the commit wait for. The two are not the
# same number and §The subtlety at no peers is about where they diverge.
#
# `denom` is the quantity the whole chapter is about: the number the level is
# measured against. Passing the cluster size where the holder count belongs
# is the entire defect.

LEVELS = ["none", "nodes0", "nodes1", "nodes3", "half", "all"]
LEVEL_LABEL = {"none": "none", "nodes0": "nodes count 0",
               "nodes1": "nodes count 1", "nodes3": "nodes count 3",
               "half": "half", "all": "all"}


def thresholds(level, denom, fold_the_floors=False):
    """The shared arithmetic. `denom` is the set the level is measured
    against. `fold_the_floors` is the mistake that consolidating four copies
    into one invites: using one floor for both numbers."""
    if level == "none":
        slots, acks = 0, 0
    elif level == "nodes0":
        # The origin alone. A party slot floors at one, because a
        # transaction must have somewhere to be.
        slots, acks = 1, 0
    elif level.startswith("nodes"):
        n = int(level[5:])
        # The count includes the origin, and it is CAPPED at the holders
        # with a warning rather than refused - see part 4.
        n = min(n, denom)
        slots, acks = max(n, 1), max(n - 1, 0)
    elif level == "half":
        maj = denom // 2 + 1
        slots, acks = max(maj, 1), max(maj - 1, 0)
    elif level == "all":
        # Every node online now, floored at a majority of the node set.
        slots, acks = max(denom, 1), max(denom - 1, 0)
    else:
        raise ValueError(level)
    if fold_the_floors:
        # One floor for both: the ack count floors at one like the slot
        # count, and a sole holder waits for an acknowledgement from an
        # empty set.
        acks = max(acks, 1) if slots else 0
    return slots, acks


# --- the three versions of the code ----------------------------------------

def run(level, cluster, holders, version):
    """Returns (outcome, detail). Outcomes:

    ok       the write commits
    ABORT    party selection could not fill its slots
    HANG     the party was built and the prepare waits for acks that cannot
             arrive
    """
    peers_in_scope = holders - 1          # the origin is one of the holders

    if version == "as shipped":
        # The party drawn from the node set and sized from the CLUSTER.
        slots, acks = thresholds(level, cluster)
    elif version == "party fixed":
        # Sized from the holders at selection; the prepare and the commit
        # still size their thresholds from the whole peer list.
        slots, _ = thresholds(level, holders)
        _, acks = thresholds(level, cluster)
    elif version == "one definition":
        slots, acks = thresholds(level, holders)
    else:
        raise ValueError(version)

    if slots > holders:
        return "ABORT", ("asked %d, scope offered %d" % (slots - 1,
                                                         peers_in_scope))
    if acks > peers_in_scope:
        return "HANG", ("waits for %d acks, %s"
                        % (acks, "1 peer exists" if peers_in_scope == 1
                           else "%d peers exist" % peers_in_scope))
    return "ok", "%d seated, %d acks" % (slots, acks)


VERSIONS = ["as shipped", "party fixed", "one definition"]
bar = "=" * 76

print()
print(bar)
print("1. the chapter's own case, step by step")
print(bar)
print()
CLUSTER, HOLDERS = 10, 2
print("  ten nodes, a table routed to a zone holding two of them, level half")
print()
print("  %-16s %-8s %s" % ("version", "outcome", "why"))
print("  " + "-" * 62)
for v in VERSIONS:
    outcome, detail = run("half", CLUSTER, HOLDERS, v)
    print("  %-16s %-8s %s" % (v, outcome, detail))
print()
print("  The first row is the bug report: the arithmetic sized the party")
print("  against ten nodes and asked for five peers, the scope offered one.")
print("  The message the operator saw said the cluster did not have enough")
print("  working nodes, which was false - all ten were up, and the table's")
print("  own configuration had made five impossible.")
print()
print("  The second row is the fix that would have been shipped if the")
print("  visible half had been patched on its own: the party is right and")
print("  the prepare waits forever. Same wrong denominator, one phase later.")

print()
print(bar)
print("2. how much each version breaks")
print(bar)
print()
print("Every combination of cluster size, holder count and commit level.")
print("A scoped table is one where the holders are fewer than the cluster -")
print("which is the only case where the two denominators differ, and the")
print("reason the defect was latent rather than a regression.")
print()
CLUSTERS = [1, 3, 5, 10, 25]
rows = []
for v in VERSIONS:
    tot = scoped = broken = scoped_broken = 0
    kinds = {"ABORT": 0, "HANG": 0}
    for cluster in CLUSTERS:
        for holders in range(1, cluster + 1):
            for level in LEVELS:
                outcome, _ = run(level, cluster, holders, v)
                tot += 1
                is_scoped = holders < cluster
                scoped += 1 if is_scoped else 0
                if outcome != "ok":
                    broken += 1
                    kinds[outcome] += 1
                    if is_scoped:
                        scoped_broken += 1
    rows.append((v, tot, scoped, broken, scoped_broken, dict(kinds)))
    print("  %-16s %4d of %d fail; of %d scoped, %d fail (%.1f%%)"
          % (v, broken, tot, scoped, scoped_broken,
             scoped_broken / scoped * 100.0))
    print("  %-16s     aborts %d, hangs %d" % ("", kinds["ABORT"],
                                               kinds["HANG"]))
print()
flat_ok = all(run(lv, c, c, v)[0] == "ok"
              for v in VERSIONS for c in CLUSTERS for lv in LEVELS)
print("  And the line that explains why this shipped: every unscoped table")
print("  works in all three versions - %s." % ("checked, true" if flat_ok
                                               else "NOT TRUE"))
print("  A table with no zone rule and no shard rule has no scope to")
print("  disagree with, so the flat path was unchanged and the test estate")
print("  was green. The feature was unusable and nothing else was.")
print()
same = (rows[0][3] == rows[1][3])
print("  Note what the middle row is not. 'party fixed' fails EXACTLY AS")
print("  MANY combinations as 'as shipped' - %s - and they are"
      % ("checked, %d each" % rows[0][3] if same else "NOT TRUE"))
print("  the same ones. What it changes is the symptom: an abort with a")
print("  misleading message becomes a hang with no message at all. Which is")
print("  the chapter's point about fixing the visible half, with a count on")
print("  it: zero of the %d broken configurations are repaired by it."
      % rows[0][3])

print()
print(bar)
print("3. the two floors, and the one place they diverge")
print(bar)
print()
print("The chapter says there is a unit test whose name is the assertion:")
print("that the slot count and the ack count diverge ONLY where the node set")
print("has no peer. That is checkable.")
print()
print("  %8s %-16s %7s %6s %11s %s"
      % ("holders", "level", "slots", "acks", "acks folded", "outcome"))
print("  " + "-" * 70)
folded_hangs = []
for holders in (1, 2, 3, 5):
    for level in ("nodes0", "nodes3", "half", "all"):
        slots, acks = thresholds(level, holders)
        _fslots, facks = thresholds(level, holders, fold_the_floors=True)
        hangs = facks > holders - 1
        if hangs:
            folded_hangs.append((holders, level))
        print("  %8d %-16s %7d %6d %11d %s"
              % (holders, LEVEL_LABEL[level], slots, acks, facks,
                 "HANGS" if hangs else "ok"))
print()
only_one = sorted(set(h for h, _l in folded_hangs))
print("  holder counts where one floor for both numbers hangs the write:")
print("  %s" % only_one)
print()
print("  One value, and it is the sole-holder case. A party slot floors at")
print("  ONE, because a transaction must have somewhere to be; an")
print("  acknowledgement threshold floors at ZERO, because there is nobody")
print("  to acknowledge and waiting for one ack from an empty set is waiting")
print("  forever.")
print()
print("  The `acks folded` column is what consolidating four copies into")
print("  one")
print("  invites: a single floor for both numbers, which hangs every write")
print("  on a sole-holder node and nothing else anywhere. A defect that")
print("  appears only on a single-node cluster or a single-holder table is")
print("  a defect that a three-node test estate cannot see, which is why")
print("  that unit test is worth its name.")

print()
print(bar)
print("4. the one level that can outrun its scope")
print(bar)
print()
print("Four of the five levels are relative - a fraction of the holders, or")
print("all of them - and a fraction cannot exceed its own denominator. One")
print("is absolute: n nodes, counted. So an operator can ask for three nodes")
print("on a table routed to two, and the decision is to CAP AND WARN rather")
print("than refuse.")
print()
print("  %8s %10s %10s %12s %s"
      % ("asked", "holders", "seated", "shortfall", "what the operator has"))
print("  " + "-" * 70)
for holders in (1, 2, 3, 5, 10):
    asked = 3
    slots, acks = thresholds("nodes3", holders)
    short = asked - slots
    note = ("capped, warning filed" if short > 0 else "as asked")
    print("  %8d %10d %10d %12s %s"
          % (asked, holders, slots, short if short > 0 else "-", note))
print()
print("  The capped rows are the interesting ones, and what makes them")
print("  defensible is that `n nodes` is an INSTRUCTION the cluster can")
print("  partly follow. Compare chapter 16's guardrail from the other side:")
print("  a placed table asking for `half` or `all` is REFUSED where the")
print("  configuration row is written, because those levels promise")
print("  durability across a failure placement cannot survive. Refuse the")
print("  promise it cannot keep; cap the instruction it can only partly")
print("  follow.")
print()
print("  And the cost of capping, stated: the operator asked for three")
print("  copies and has two. The FRACTION went up - two of two holders is")
print("  everything, where three of ten would have been less - and the")
print("  COUNT went down, and durability is counted in copies. A warning in")
print("  a log is the only thing that says so.")

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* The level arithmetic is this file's reading of chapter 16, not the")
print("  product's code. `half` as a majority of the holders, `all` as every")
print("  holder, `n` as a count including the origin: each is the chapter's")
print("  own definition, and if one of them is wrong here it is wrong in the")
print("  same way for all three versions - which is enough for the")
print("  comparison and not enough to call the absolute numbers right.")
print("* The three versions are reconstructions from a prose description of")
print("  a defect that was found and fixed. They show that code shaped this")
print("  way fails this way; they are not evidence about any build.")
print("* Nothing here is timed. A HANG is a hang in the model, and what a")
print("  real one does - whether it eventually times out, and what the")
print("  caller sees - is not modelled.")
print("* The ABORT message is quoted from the chapter, not reproduced.")
print("* Spares, Down members and the switched-off are left out. Chapter 16")
print("  says `half` counts Down members in the denominator and excludes")
print("  Spares, and chapter 13 has the roster; this file varies only the")
print("  holder count, because that is the variable the defect was about.")
print()

# --- assertions ------------------------------------------------------------
# the chapter's case, reproduced exactly
out, detail = run("half", 10, 2, "as shipped")
assert out == "ABORT" and detail == "asked 5, scope offered 1", detail
out, detail = run("half", 10, 2, "party fixed")
assert out == "HANG" and "waits for 5 acks" in detail, detail
assert run("half", 10, 2, "one definition")[0] == "ok"

# the fixed version never fails on any combination
for cluster in CLUSTERS:
    for holders in range(1, cluster + 1):
        for level in LEVELS:
            assert run(level, cluster, holders, "one definition")[0] == "ok", \
                (level, cluster, holders)

# and both bad versions fail only where the table is scoped
for v in ("as shipped", "party fixed"):
    for cluster in CLUSTERS:
        for level in LEVELS:
            assert run(level, cluster, cluster, v)[0] == "ok", (v, cluster,
                                                                level)

# the floors diverge at one holder and nowhere else
assert only_one == [1], only_one
# and it hangs there for every level that seats anybody
assert len(folded_hangs) == 4, folded_hangs
assert rows[0][3] == rows[1][3] and rows[2][3] == 0
print("all assertions hold.")
print()
