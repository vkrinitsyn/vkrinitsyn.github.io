#!/usr/bin/env python3
"""17-six-tables/questions.py - the procedure, as code, and then tested.

Class: Simulated. No database, no cluster, no network. It ran on the
authoring machine and its output is in README.md.

The chapter gives six questions in a fixed order and a worked answer for six
tables. Replaying that is worth something - it turns a table a reader nods
at into a table a reader can check - but it does not test the procedure, and
a procedure is the kind of thing worth testing.

So: the six questions as a function, the chapter's six tables run through
it, and then every combination of answers the questions admit - 2 x 2 x 2 x
4 x 2 x 2 = 128 - to see where the procedure determines a level, where it
refuses, and where it does not decide.

The third of those is the finding, and it concerns question 1.
"""

import itertools

# ---------------------------------------------------------------------------
# The answer space, in the chapter's own terms.
# ---------------------------------------------------------------------------

Q1 = ("no", "yes")          # must a constraint hold across rows on different
                            # nodes?
Q2 = ("no", "yes")          # is a read of this table ever an input to a
                            # write of it?
Q3 = ("one", "many")        # how many sources write a given row?
Q4 = ("zero", "origin_only", "two", "majority")   # copies surviving one loss
Q5 = ("everywhere", "placed")                      # placement
Q6 = ("yes", "no")                                 # replicate at all?

DETERMINED, REFUSED, UNDECIDED = "determined", "refused", "undecided"
CONTRADICTORY = "contradictory"


def derive(q1, q2, q3, q4, q5, q6):
    """The chapter's six questions, in the chapter's order.

    Returns (status, level, notes). `level` is (mode, count, sc) where count
    is None for the modes that do not take one from this procedure.
    """
    notes = []
    sc = "on" if q2 == "yes" else "off"

    # The six questions are not independent, and this pair cannot both be
    # answered this way: a constraint that must hold across rows on
    # different nodes needs those nodes to have the rows. A table that is
    # not replicated has no other node holding anything.
    #
    # The procedure does not say this, and question 6's short circuit would
    # otherwise answer `none` - which is the wrong answer rather than a
    # cheap one. So it is a status of its own.
    if q1 == "yes" and q6 == "no":
        return (CONTRADICTORY, None, [
            "Q1 and Q6 cannot both be answered this way: a cross-node "
            "constraint needs other nodes to hold the rows"])

    # 6. Is it worth replicating at all? A `no` here ends the procedure,
    # which is why the chapter calls it "the question nobody asks" and puts
    # it last rather than first: it can only be answered once 1 to 5 are.
    if q6 == "no":
        return (DETERMINED, ("none", None, "off"),
                ["Q6: registered, not replicated, commit hook - ch.28"])

    # 4. How many copies must survive the loss of one machine?
    mode, count = {
        "zero":        ("nodes", 0),
        "origin_only": ("nodes", 0),
        "two":         ("nodes", 1),
        "majority":    ("half", None),
    }[q4]

    # 3. How many sources write a given row? "More than one" closes the
    # cheapest level permanently - a two-source row under it has no right
    # copy and ends up blocked for an operator.
    if q3 == "many" and (mode, count) == ("nodes", 0):
        mode, count = "nodes", 1
        notes.append("Q3: two sources close `nodes` count 0")

    # 1. Must a constraint hold across rows on different nodes? This is the
    # only question whose yes forces two-phase commit - and a COUNT does not
    # name WHICH nodes, so a count-based party cannot promise that the node
    # holding the other row is in it.
    if q1 == "yes":
        if mode in ("nodes", "half"):
            notes.append(
                "Q1: a count or a majority does not name WHICH nodes, and "
                "the constraint needs the ones holding the other rows")
            if q5 == "placed":
                return (UNDECIDED, None, notes + [
                    "Q1 with placement: which nodes hold the other rows is "
                    "ch.20 and ch.21, not a level"])
            mode, count = "all", None
            notes.append("Q1: `all` is the only level that names them")

    # 5. Does every node need the rows, or only some? Placement decided
    # first REMOVES options from question 4 - ch.16's guardrail, refused
    # where the configuration row is written.
    if q5 == "placed" and mode in ("half", "all"):
        return (REFUSED, (mode, count, sc), notes + [
            "Q5: a placed table cannot take `half` or `all` - its party is "
            "sized from its holders"])

    return (DETERMINED, (mode, count, sc), notes)


def show(level):
    if level is None:
        return "-"
    mode, count, sc = level
    base = mode if count is None else "%s %d" % (mode, count)
    return base if sc == "off" and mode == "none" else "%s, sc %s" % (base, sc)


# ---------------------------------------------------------------------------
# The chapter's own six tables, read off its answer table.
# ---------------------------------------------------------------------------

SCHEMA = [
    #  table                  q1    q2     q3      q4             q5          q6
    ("accounts, postings", "no", "yes", "many", "two", "everywhere", "yes",
     "nodes 1, sc on"),
    ("sessions", "no", "no", "one", "origin_only", "everywhere", "yes",
     "nodes 0, sc off"),
    ("products", "no", "no", "one", "two", "everywhere", "yes",
     "nodes 1, sc off"),
    ("events", "no", "no", "one", "zero", "everywhere", "no",
     "none"),
    ("patients", "no", "yes", "one", "two", "placed", "yes",
     "nodes 1, sc on, zone routing"),
    ("rates", "no", "no", "one", "majority", "everywhere", "yes",
     "half, sc on"),
]


def line(ch="-", n=74):
    print(ch * n)


def main():
    print()
    line("=")
    print("PART 1 - the chapter's six tables, through the procedure")
    line("=")
    print()
    print("  %-21s %-24s %-24s %s" % ("table", "derived", "the chapter says",
                                      ""))
    agree = 0
    for row in SCHEMA:
        name, q1, q2, q3, q4, q5, q6, stated = row
        status, level, notes = derive(q1, q2, q3, q4, q5, q6)
        got = show(level)
        # The chapter's string carries placement as well, which is not a
        # level; compare the level part only.
        ok = stated.startswith(got) or got in stated
        agree += 1 if ok else 0
        print("  %-21s %-24s %-24s %s"
              % (name, got, stated, "ok" if ok else "DIFFERS"))
    print()
    print("  %d of %d reproduce." % (agree, len(SCHEMA)))
    print()
    print("  This is a weaker check than it looks, and it still found")
    print("  something. The answers were read off the chapter's own answer")
    print("  table, so what it compares is the procedure as encoded here")
    print("  against the levels as written there - which catches a")
    print("  transcription error or an inconsistency between the chapter's")
    print("  two tables, and nothing about whether the reasoning is right.")
    print()
    print("  THE ONE THAT DIFFERS: `rates`. Its answer row reads question 2")
    print("  as `no` - nobody computes a new rate from the rate they just")
    print("  read - and its level carries sequential consistency ON. No")
    print("  path through the six questions produces that, and the")
    print("  difference is in the `sc` field alone: the mode and count")
    print("  derive exactly.")
    print()
    print("  It is not an error in the level. It is a decision the six")
    print("  questions do not reach, and the chapter now says so where it")
    print("  justifies that row: with sequential consistency off, a majority")
    print("  party is A majority each time rather than THE SAME majority, so")
    print("  the node lagging on one rate need not be the node lagging on")
    print("  another, and the window stops being a property of a node and")
    print("  becomes a property of each row. That is a real reason and it is")
    print("  not question 2's reason.")
    print()
    print("  Which is the useful kind of result from encoding a procedure:")
    print("  the one row that does not derive is the one carrying a decision")
    print("  the procedure cannot express. Part 3 is the other one.")
    print()

    line("=")
    print("PART 2 - every combination of answers the questions admit")
    line("=")
    print()
    space = list(itertools.product(Q1, Q2, Q3, Q4, Q5, Q6))
    outcomes = {DETERMINED: 0, REFUSED: 0, UNDECIDED: 0, CONTRADICTORY: 0}
    levels = {}
    for combo in space:
        status, level, notes = derive(*combo)
        outcomes[status] += 1
        if status == DETERMINED:
            levels[show(level)] = levels.get(show(level), 0) + 1
    print("  %d combinations:" % len(space))
    print()
    for k in (DETERMINED, REFUSED, UNDECIDED, CONTRADICTORY):
        print("    %-14s %4d   %5.1f%%"
              % (k, outcomes[k], outcomes[k] / len(space) * 100))
    print()
    print("  and the levels the determined ones land on:")
    print()
    for lvl, n in sorted(levels.items(), key=lambda kv: -kv[1]):
        print("    %-24s %4d" % (lvl, n))
    print()
    print("  Two of those four statuses are findings rather than")
    print("  bookkeeping.")
    print()
    print("  CONTRADICTORY is the pair question 1 yes with question 6 no: a")
    print("  constraint that must hold across rows on different nodes, on a")
    print("  table that is not replicated to any other node. The six")
    print("  questions do not say this cannot happen, and question 6's")
    print("  short circuit would otherwise answer `none` - which is not a")
    print("  cheap answer but a wrong one. The questions are not")
    print("  independent, and that is the only pair in the set that is not.")
    print()
    print("  `nodes 0, sc on` in the list above is legal and nearly")
    print("  vacuous: chapter 16 says sequential consistency chooses the")
    print("  same set of nodes for a table's writes 'except under nodes=0")
    print("  or none, where there is no set to choose'. What is left of it")
    print("  there is the refusal - two writers still meet as 55409 - which")
    print("  matters exactly when question 3's 'one source' turns out to be")
    print("  wrong, and is the cheapest insurance in the table.")
    print()

    line("=")
    print("PART 3 - question 1 is the one the worked schema never exercises")
    line("=")
    print()
    q1_yes = [c for c in space if c[0] == "yes"]
    q1_und = [c for c in q1_yes if derive(*c)[0] == UNDECIDED]
    q1_all = [c for c in q1_yes
              if derive(*c)[0] == DETERMINED and derive(*c)[1][0] == "all"]
    print("  All six of the chapter's tables answer question 1 'no'. The")
    print("  chapter says as much - 'it is rarer than it sounds' - so that")
    print("  is consistent rather than an oversight. But it means the only")
    print("  question whose yes forces two-phase commit is never worked")
    print("  through, and running it through the procedure is informative:")
    print()
    q1_contra = [c for c in q1_yes if derive(*c)[0] == CONTRADICTORY]
    print("    combinations with Q1 = yes                 %4d" % len(q1_yes))
    print("    contradictory with Q6 = no                 %4d" % len(q1_contra))
    print("    of the rest, the procedure cannot decide   %4d" % len(q1_und))
    print("    of the rest, it can, and the answer is all %4d" % len(q1_all))
    print()
    print("  The reason is structural rather than a gap in the chapter. A")
    print("  COUNT does not name WHICH nodes. `nodes` count 1 says one peer")
    print("  acknowledges; it does not say the peer holding the other row is")
    print("  the one that did. `half` says a majority; same problem. So the")
    print("  only level that satisfies a cross-node constraint out of this")
    print("  procedure alone is `all`, and the chapter's question 1 points")
    print("  at chapter 24's mechanism precisely because a level is not the")
    print("  whole answer.")
    print()
    print("  And the corner that follows: a PLACED table with a cross-node")
    print("  constraint has no legal level here at all. `all` is what the")
    print("  constraint needs and `all` is what placement refuses. The")
    print("  resolution is not a level either - it is that the constrained")
    print("  rows have to be placed together, which is chapters 20 and 21.")
    print("  `patients` escapes this only because its constraint, like every")
    print("  other table's in the schema, is within one row's jurisdiction.")
    print()

    line("=")
    print("PART 4 - which questions actually move the answer")
    line("=")
    print()
    print("For each question, in how many of the %d combinations does"
          % len(space))
    print("changing that one answer change the derived level?")
    print()
    names = ["1 cross-node constraint", "2 read feeds write",
             "3 sources per row", "4 copies after one loss",
             "5 placement", "6 replicate at all"]
    domains = [Q1, Q2, Q3, Q4, Q5, Q6]
    print("  %-26s %10s %8s" % ("question", "changes", "share"))
    for i, (nm, dom) in enumerate(zip(names, domains)):
        changed = 0
        for combo in space:
            here = derive(*combo)
            for alt in dom:  # noqa: any one alternative answer is enough
                if alt == combo[i]:
                    continue
                other = list(combo)
                other[i] = alt
                there = derive(*other)
                if (here[0], show(here[1])) != (there[0], show(there[1])):
                    changed += 1
                    break
        print("  %-26s %10d %7.1f%%"
              % (nm, changed, changed / len(space) * 100))
    print()
    print("  Question 6 moves every combination, because a `no` ends the")
    print("  procedure - which is an argument for asking it FIRST, and the")
    print("  chapter asks it last. That is not a contradiction: it is last")
    print("  because it cannot be answered honestly until 1 to 5 have been.")
    print("  'Is it worth replicating at all' is unanswerable before you")
    print("  know who writes it, who reads it and what survives a loss.")
    print()
    print("  Which sharpens what the chapter's claim about order is. 'The")
    print("  order is the whole trick' is a claim about how answers are")
    print("  OBTAINED, not about how the level is COMPUTED - the function")
    print("  above is a pure function of its six arguments and does not care")
    print("  what order they were gathered in. The failure the chapter warns")
    print("  about, a schema uniformly at the strongest level 'to be safe',")
    print("  is a failure to answer the questions, not a failure to sort")
    print("  them.")
    print()

    line("=")
    print("PART 5 - what 'uniformly strongest to be safe' would cost")
    line("=")
    print()
    # Chapter 01's measured round, leader local.
    PRICE = {"nodes 0": 2.577, "half": 18.257, "none": 0.0}
    print("The chapter calls uniform configuration at the strongest level")
    print("'the expensive mistake chapter 16 priced'. For the six tables, on")
    print("the book's own measured figures:")
    print()
    print("  %-21s %-18s %10s" % ("table", "derived level", "ms"))
    derived_total = 0.0
    for row in SCHEMA:
        name, q1, q2, q3, q4, q5, q6, stated = row
        status, level, notes = derive(q1, q2, q3, q4, q5, q6)
        mode = level[0] if level else "-"
        count = level[1] if level else None
        if mode == "none":
            ms = 0.0
            shown = "0 (not replicated)"
        elif mode == "nodes" and count == 0:
            ms = PRICE["nodes 0"]
            shown = "%.3f" % ms
        elif mode == "nodes" and count == 1:
            # ex/p1/17-the-fourth-row brackets this; the midpoint is used
            # here only to total something, and the total is not the point.
            ms = (12.922 + 18.257) / 2
            shown = "%.3f (bracketed)" % ms
        else:
            ms = PRICE["half"]
            shown = "%.3f" % ms
        derived_total += ms
        print("  %-21s %-18s %10s" % (name, show(level), shown))
    uniform_total = PRICE["half"] * len(SCHEMA)
    print()
    print("  %-21s %-18s %10.3f" % ("total, one write each", "as derived",
                                    derived_total))
    print("  %-21s %-18s %10.3f" % ("", "all at `half`", uniform_total))
    print("  %-21s %-18s %10.2fx" % ("", "ratio",
                                     uniform_total / derived_total))
    print()
    print("  That total is a toy: it weights six tables equally when the")
    print("  schema's actual traffic is overwhelmingly `sessions` and")
    print("  `events` - the two cheapest - so the real ratio is larger and")
    print("  this arithmetic understates it. `half` for everything also")
    print("  understates the mistake, since 'to be safe' usually means")
    print("  `all`, which this book has no measured figure for.")
    print()

    # `rates` is the known and documented exception, and the difference
    # must stay confined to the sc field: if the MODE ever stops deriving,
    # that is a different and worse problem and this should fail.
    assert agree == len(SCHEMA) - 1, (
        "exactly one row - `rates` - is expected not to derive; if that "
        "count moves, the chapter and this file have drifted apart")
    rates = [r for r in SCHEMA if r[0] == "rates"][0]
    rates_level = derive(*rates[1:7])[1]
    assert rates_level[0] == "half" and rates_level[2] == "off", (
        "the `rates` difference must be the sc field alone - mode `half` "
        "derives, sequential consistency does not")
    assert outcomes[UNDECIDED] > 0, (
        "if nothing were undecided, part 3 would have no subject")
    q1_contra = [c for c in q1_yes if derive(*c)[0] == CONTRADICTORY]
    assert len(q1_und) + len(q1_all) + len(q1_contra) == len(q1_yes), (
        "every Q1=yes combination should end up undecided, at `all`, or "
        "contradictory")
    assert uniform_total > derived_total
    print("all assertions passed")
    print()


if __name__ == "__main__":
    main()
