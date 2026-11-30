#!/usr/bin/env python3
# 19-min-across-tables/pair.py - two rules that point opposite ways, and the
# four ways to get them wrong.
#
# Simulated: an enumeration over transactions touching several tables. No
# cluster, no database. Run it and the output below is what you get.
#
# The chapter:
#
#   A transaction takes the STRONGEST LEVEL of its tables and the SMALLEST
#   NODE SET of its tables, and both choices are the safe direction: the
#   level decides how careful to be, so the most careful table wins; the
#   denominator decides how many nodes must answer, so the table with the
#   fewest available holders wins. Take the maximum in the second case and
#   the transaction cannot commit at all; take the minimum in the first and
#   a table silently loses the guarantee it was configured for.
#
# That is two independent choices, so there are four combinations, and the
# chapter names the failure of two of them in one sentence each. Both
# sentences are checkable: one produces a hang, the other produces a write
# that committed at a weaker level than its table asked for. They are not the
# same kind of wrong, and the difference is the whole reason the rules point
# opposite ways.
#
# And then the pinning rule, which is the same defect in a slower form.
#
#   Run: python3 pair.py

# --- levels, ordered by strength, from chapter 16 ---------------------------

ORDER = ["none", "nodes0", "nodes1", "half", "all"]
STRENGTH = {lv: i for i, lv in enumerate(ORDER)}
LABEL = {"none": "none", "nodes0": "nodes 0", "nodes1": "nodes 1",
         "half": "half", "all": "all"}


def acks_for(level, holders):
    """How many acknowledgements this level asks for, out of `holders`
    nodes. Chapter 16's definitions; ex/p1/19-denominator is the file about
    getting the denominator wrong."""
    if level == "none":
        return 0
    if level == "nodes0":
        return 0
    if level == "nodes1":
        return max(min(1, holders) - 1, 0)
    if level == "half":
        return max(holders // 2 + 1 - 1, 0)
    if level == "all":
        return max(holders - 1, 0)
    raise ValueError(level)


# --- the schema: three tables a transaction might touch together -----------
#
# The node sets differ because the placement rules differ, which is chapter
# 19's intersection; the levels differ because chapter 17 chose them per
# table.

TABLES = {
    # name        level      holders   why it is placed that way
    "ledger":    ("half",    9, "replicated everywhere, majority commit"),
    "patients":  ("nodes1",  2, "routed to one jurisdiction's zone"),
    "telemetry": ("nodes0",  9, "everywhere, origin-only commit"),
}

CLUSTER = 9


def resolve(names, level_rule, set_rule):
    """Resolve a transaction over several tables under one of the four
    combinations of rules."""
    levels = [TABLES[n][0] for n in names]
    holders = [TABLES[n][1] for n in names]
    level = (max(levels, key=lambda lv: STRENGTH[lv]) if level_rule == "strongest"
             else min(levels, key=lambda lv: STRENGTH[lv]))
    hold = min(holders) if set_rule == "min" else max(holders)
    asked = acks_for(level, hold)
    # The acknowledgements have to come from nodes that actually hold every
    # table the transaction writes - which is the minimum, whatever rule was
    # used to size the request.
    available = min(holders) - 1
    if asked > available:
        return level, hold, asked, available, "HANG"
    # Did any table get less than its own level asked for?
    weakened = [n for n in names
                if STRENGTH[TABLES[n][0]] > STRENGTH[level]]
    if weakened:
        return level, hold, asked, available, "WEAKENED " + "+".join(
            n[:4] for n in weakened)
    return level, hold, asked, available, "ok"


TXS = [
    ("ledger + telemetry", ["ledger", "telemetry"]),
    ("ledger + patients", ["ledger", "patients"]),
    ("patients + telemetry", ["patients", "telemetry"]),
    ("all three", ["ledger", "patients", "telemetry"]),
]

RULES = [("strongest", "min"), ("strongest", "max"),
         ("weakest", "min"), ("weakest", "max")]

bar = "=" * 76
print()
print(bar)
print("1. the three tables, and why their node sets differ")
print(bar)
print()
print("  %-11s %-9s %8s   %s" % ("table", "level", "holders", "why"))
print("  " + "-" * 72)
for name, (level, holders, why) in TABLES.items():
    print("  %-11s %-9s %8d   %s" % (name, LABEL[level], holders, why))
print()
print("  A %d-node cluster. `patients` is routed to a two-node zone, which" % CLUSTER)
print("  is the intersection this chapter is about; the other two are flat.")

print()
print(bar)
print("2. four combinations of the two rules")
print(bar)
print()
for label, names in TXS:
    print("  %s - writes %s" % (label, ", ".join(names)))
    print("    %-12s %-10s %-9s %8s %8s   %s"
          % ("level rule", "set rule", "level", "asks", "can get", "outcome"))
    for lr, sr in RULES:
        level, hold, asked, avail, outcome = resolve(names, lr, sr)
        print("    %-12s %-10s %-9s %8d %8d   %s"
              % (lr, sr, LABEL[level], asked, avail, outcome))
    print()

print("  The shipped rule is the first row of each block - strongest level,")
print("  smallest node set - and it is the only one that is `ok` everywhere.")
print()
counts = {}
for lr, sr in RULES:
    bad = sum(1 for _l, names in TXS if resolve(names, lr, sr)[4] != "ok")
    counts[(lr, sr)] = bad
    print("    %-12s %-6s %d of %d transactions go wrong"
          % (lr, sr, bad, len(TXS)))

print()
print(bar)
print("3. the two failures are not the same kind of failure")
print(bar)
print()
print("The chapter's two sentences, each with its own symptom:")
print()
print("  TAKE THE MAXIMUM NODE SET and the transaction cannot commit at all.")
print("  The request is sized against a table with nine holders while the")
print("  acknowledgements can only come from nodes holding every table in")
print("  the transaction, which is two. It waits forever.")
print()
print("  TAKE THE WEAKEST LEVEL and a table silently loses the guarantee it")
print("  was configured for. Nothing waits, nothing errors, and the ledger")
print("  row that was configured for a majority commit got an origin-only")
print("  one because a telemetry write was in the same transaction.")
print()
print("Which is why the rules point opposite ways, and the asymmetry is")
print("about WHO FINDS OUT:")
print()
print("  %-16s %-22s %s" % ("wrong rule", "symptom", "who notices"))
print("  " + "-" * 68)
print("  %-16s %-22s %s" % ("maximum node set", "the commit hangs",
                            "the caller, immediately"))
print("  %-16s %-22s %s" % ("weakest level", "nothing at all",
                            "nobody, until a node is lost"))
print()
print("  A hang is a bad failure that reports itself. A silently weakened")
print("  guarantee is a worse failure that reports nothing, and it reports")
print("  nothing for exactly as long as the cluster stays healthy - which is")
print("  the whole period during which the mistake is cheap to fix.")
print()
print("  Chapter 16 reaches the same conclusion from the other end: it is")
print("  the Jepsen finding that closed the strongest-level rule, and this")
print("  is the second half of the same argument - a level is a promise, so")
print("  take the strongest; a denominator is a requirement, so take the")
print("  smallest.")

print()
print(bar)
print("4. pinned at the first statement, or recomputed")
print(bar)
print()
print("The chapter: the set is pinned at the first statement and travels")
print("with the transaction, so the prepare asks for the number that")
print("check-in sized the party to. Recomputing it later would let two")
print("phases of one transaction disagree about who is participating.")
print()
print("Which is ex/p1/19-denominator's defect in a slower form, so model it")
print("the same way: a node leaves the zone between the first statement and")
print("the prepare.")
print()
names = ["ledger", "patients"]
print("  a transaction over %s" % ", ".join(names))
print("  `patients` holds 2 nodes at the first statement and 1 at the prepare")
print()
first_level, first_hold, first_asked, _a, _o = resolve(names, "strongest",
                                                       "min")
print("  The resolved level is %s, the stronger of the two tables, and it is"
      % LABEL[first_level])
print("  sized against the SMALLER holder count - which is 2 when the first")
print("  statement runs and 1 by the time the prepare does.")
print()
print("  %-24s %-10s %8s %8s   %s"
      % ("", "sized at", "asks", "can get", "outcome"))
print("  " + "-" * 66)
pinned_out = "ok" if first_asked <= 0 else "CANNOT COMPLETE"
print("  %-24s %-10s %8d %8d   %s"
      % ("pinned at statement 1", "2 holders", first_asked, 0, pinned_out))
# Recomputed at the prepare, with one holder left
re_asked = acks_for(first_level, 1)
recomp_out = "commits" if re_asked <= 0 else "CANNOT COMPLETE"
print("  %-24s %-10s %8d %8d   %s"
      % ("recomputed at prepare", "1 holder", re_asked, 0, recomp_out))
print()
print("  Which is not where the chapter's wording points, and it is the")
print("  finding: PINNING IS THE ONE THAT FAILS HERE. It asked for an")
print("  acknowledgement from a set that no longer has one to give. The")
print("  version that recomputes survives - and survives by asking NOBODY,")
print("  having been sized for a majority of two a moment earlier.")
print()
print("  So pinning does not make the departure harmless. It makes it")
print("  VISIBLE. The transaction that pinned fails somewhere a caller finds")
print("  out; the one that recomputed returns success and has quietly")
print("  delivered a weaker guarantee than its own first statement was sized")
print("  for. That is part 3's asymmetry arriving through timing rather than")
print("  through a rule, and it is a better reason to pin than the one the")
print("  chapter gives - which is that two phases should not disagree.")
print()
print("  Now hold the departure fixed and vary the level, to see which levels")
print("  can be repriced by it at all:")
print()
print("  %-10s %10s %10s %10s %10s"
      % ("level", "at stmt 1", "at prepare", "pinned", "recomputed"))
print("  " + "-" * 56)
diverge = []
for level in ORDER:
    a2 = acks_for(level, 2)
    a1 = acks_for(level, 1)
    pinned = "asks %d" % a2
    recomp = "asks %d" % a1
    if a1 != a2:
        diverge.append(level)
    print("  %-10s %10d %10d %10s %10s"
          % (LABEL[level], a2, a1, pinned, recomp))
print()
print("  The levels where the two phases would disagree: %s"
      % (", ".join(LABEL[lv] for lv in diverge) if diverge else "none"))
print()
print("  Two of the five, and they are the two that count holders. Which is")
print("  the whole mechanism: a level asking for a FRACTION of the holders")
print("  is a level a departure can reprice, and a level asking for a fixed")
print("  number or for nothing is not. Chapter 16 refuses `half` and `all`")
print("  on a placed table, and this is a second reason for that rule - a")
print("  table whose holder count moves is a table whose fractional levels")
print("  move with it.")
print()
print("  Recomputing UPWARD - a node joined, so more acknowledgements - is")
print("  the direction this model does not reach, and it fails a third way:")
print("  it hangs, because the extra holder is in the fan-out and not yet in")
print("  the denominator. That is the chapter's union-versus-intersection")
print("  paragraph: a node joining a table's placement receives records")
print("  before it is counted on, and a prepare that counted it would wait")
print("  for an acknowledgement the protocol does not expect it to send.")

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* The three tables and their holder counts are an illustration")
print("  chosen to make the arithmetic visible - nine nodes and a two-node")
print("  zone, which are chapter 19's own numbers for the defect it")
print("  describes. No schema anywhere was measured.")
print("* The level arithmetic is this file's reading of chapter 16, as it")
print("  is in ex/p1/19-denominator, and the same caveat applies: if a")
print("  definition is wrong here it is wrong the same way in all four")
print("  rule combinations.")
print("* `WEAKENED` is detected by comparing each table's own level against")
print("  the transaction's. That is the right test for the rule, and it is")
print("  not a test of what the cluster would actually do with the weaker")
print("  level - a write at `nodes0` is not a weaker version of a write at")
print("  `half`, it is a different protocol, which chapter 16 insists on.")
print("* Nothing is timed and nothing is observed. The transaction's")
print("  resolved level and node set are not readable from SQL, which is")
print("  the gap ex/p1/19-denominator and ex/p1/19-party-per-statement both")
print("  name; mixed.sh here prices the pair instead.")
print("* Part 4 models a holder leaving between two phases. How long that")
print("  window is, and how often a zone changes inside it, is not")
print("  published.")
print("* And part 4s CANNOT COMPLETE is arithmetic, not observed behaviour.")
print("  A prepare that cannot reach its acknowledgement count might hang,")
print("  might time out, might refuse with one of the codes")
print("  ex/p1/16-every-refusal lists - which of those happens is not")
print("  published anywhere in this book. What the model establishes is")
print("  only that the count cannot be met, which is the part the choice")
print("  between pinning and recomputing turns on.")
print()

# --- assertions ------------------------------------------------------------
# the shipped rule is the only one that is right on every transaction
assert counts[("strongest", "min")] == 0, counts
for rule in RULES:
    if rule != ("strongest", "min"):
        assert counts[rule] > 0, (rule, counts[rule])

# the maximum node set hangs, and the weakest level weakens - different kinds
_l, _h, _a, _v, o_max = resolve(["ledger", "patients"], "strongest", "max")
assert o_max == "HANG", o_max
_l, _h, _a, _v, o_weak = resolve(["ledger", "telemetry"], "weakest", "min")
assert o_weak.startswith("WEAKENED"), o_weak

# recomputing the denominator changes what the prepare asks for, and only
# for the levels that depend on the holder count
assert diverge == ["half", "all"], diverge

# part 4's finding, which is the opposite of the comfortable reading: the
# pinned transaction is the one that cannot complete, and the one that
# recomputes commits having asked for nothing
assert first_asked > 0, first_asked
assert re_asked == 0, re_asked
print("all assertions hold.")
print()
