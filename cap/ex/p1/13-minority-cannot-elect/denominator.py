#!/usr/bin/env python3
"""13-minority-cannot-elect - the denominator, and three ways to shrink it.

Chapter 1.13 §Who may vote. Chapter 12's example proved that at most one side
of a cut can hold a majority as long as every side counts the same
denominator. This one is about the denominator itself: every way the chapter
names of ending up with the wrong one, enumerated.

The chapter's four questions are kept apart here for the same reason it keeps
them apart - conflating any two of them is a bug the Jepsen suite has already
found:

    Is this node a member?        a row in the roster
    Can we reach it right now?    the ping
    May it vote?                  the roster, and its position
    Does a write wait for it?     the per-table level, and the node's state

This is a SIMULATION. No cluster, no messages, no votes cast. It computes who
COULD elect under a given counting rule, which is arithmetic, and says nothing
about whether any real election would happen.

Run: python3 denominator.py
"""

import itertools
import sys

NODES = list("ABCDE")


def majority_of(denominator):
    """Strictly more than half."""
    return denominator // 2 + 1


def two_way_cuts(nodes):
    """Every way of cutting `nodes` into two non-empty sides, counted once."""
    rest = nodes[1:]
    for r in range(len(rest) + 1):
        for combo in itertools.combinations(rest, r):
            a = [nodes[0]] + list(combo)
            b = [n for n in rest if n not in combo]
            if b:
                yield a, b


def subsets(nodes):
    for r in range(len(nodes) + 1):
        for combo in itertools.combinations(nodes, r):
            yield set(combo)


def part1():
    print("PART 1: four questions, five nodes, one answer each")
    print("-" * 78)
    print("Every node below has a row in the roster, so every one of them is a")
    print("member. Nothing else about them is the same.")
    print("")

    # state: what is actually true of each node, which is NOT the same as what
    # any question above returns.
    estate = [
        ("A", "up",         "reachable"),
        ("B", "up",         "reachable"),
        ("C", "up",         "ping fails"),
        ("D", "up",         "name has not resolved"),
        ("E", "Spare",      "joining, still copying"),
    ]

    print("%-6s %-8s %-24s %-9s %-11s %-11s %s"
          % ("node", "state", "condition", "member?", "reachable?",
             "may vote?", "write waits?"))
    for name, state, cond in estate:
        member = "yes"                      # a row says so. Nothing else.
        if cond == "reachable":
            reach = "yes"
        elif cond == "ping fails":
            reach = "no"
        elif cond.startswith("name"):
            reach = "UNKNOWN"
        else:
            reach = "yes"
        # Position, not reachability. An unresolved node counts IN.
        vote = "no (Spare)" if state == "Spare" else "yes"
        if state == "Spare":
            waits = "yes TODAY"
        else:
            waits = "by level"
        print("%-6s %-8s %-24s %-9s %-11s %-11s %s"
              % (name, state, cond, member, reach, vote, waits))

    voters = [n for n, s, _ in estate if s != "Spare"]
    print("")
    print("roster rows:                  %d" % len(estate))
    print("counted for quorum:           %d   (a Spare is not)" % len(voters))
    print("so a candidate needs:         %d" % majority_of(len(voters)))
    print("reachable right now:          %d   (A, B)"
          % sum(1 for _, _, c in estate if c == "reachable"))
    print("")
    print("C cannot be reached and still counts. D's state is unknown and")
    print("still counts. Neither of those is a vote anybody can collect, and")
    print("that is the point: the number to reach does not fall because the")
    print("nodes needed to reach it went quiet. Going quiet changes a node's")
    print("state, which is measured. It does not change the roster, which is")
    print("declared.")
    print("")
    print("E's last column is the one honest 'wrong' in the table. A Spare")
    print("still copying is counted as up by today's write-side code, so a")
    print("write can wait for a node that cannot usefully answer yet. The fix")
    print("is specified and is DESIGN, NO CODE WRITTEN, which is why the")
    print("column says TODAY.")
    print("")


def part2():
    print("PART 2: Jepsen finding 46 - the unresolved node left out")
    print("-" * 78)
    print("A host whose state could not be determined was being left out of")
    print("the majority count. Below: every two-way cut of five nodes against")
    print("every set of nodes whose state is undetermined, under two rules.")
    print("")
    print("  correct: denominator is the roster, 5, whatever is resolved")
    print("  finding 46: denominator is 5 minus the undetermined nodes")
    print("")

    combos = 0
    examined = 0
    minority_led = 0
    with_rival_majority = 0
    reported = None

    for side_a, side_b in two_way_cuts(NODES):
        for undetermined in subsets(NODES):
            combos += 1
            for mine, theirs in ((side_a, side_b), (side_b, side_a)):
                # Votes this side can actually collect: its own members whose
                # state is known. An undetermined node answers nothing.
                votes = len([n for n in mine if n not in undetermined])
                correct_need = majority_of(len(NODES))
                buggy_denom = len(NODES) - len(undetermined)
                if buggy_denom <= 0:
                    continue
                buggy_need = majority_of(buggy_denom)

                leads_correctly = votes >= correct_need
                leads_buggily = votes >= buggy_need
                # The defect: it leads on fewer votes than a majority of the
                # ROSTER requires. Note that this is about the votes it
                # collected and not about how many nodes are on its side of
                # the cut - a large side whose members are undetermined
                # collects few votes, and a large side is exactly where this
                # is easiest to miss.
                if leads_buggily and not leads_correctly:
                    minority_led += 1
                    # The case worth printing is the one closest to how the
                    # finding was reported: the FEWEST undetermined nodes
                    # that still let a minority lead, and among those the
                    # most votes. Picking the minimum votes instead lands on
                    # the silliest corner - four of five undetermined, a
                    # denominator of one - which is arithmetically true and
                    # tells a reader nothing.
                    key = (len(undetermined), -votes, len(mine))
                    if reported is None or key < reported[0]:
                        reported = (key, votes, buggy_denom, list(mine),
                                    sorted(undetermined))
                    # And the dangerous half: is there a real majority
                    # somewhere else, which the correct rule would let elect?
                    if len(theirs) >= correct_need:
                        with_rival_majority += 1
                examined += 1

    print("cuts x undetermined sets enumerated:  %d" % combos)
    print("sides examined:                        %d" % examined)
    print("  (not 960: where every node is undetermined there is no")
    print("   denominator left to take a majority of)")
    print("")
    print("sides that led on FEWER VOTES than the roster's majority needs:")
    print("  under the correct rule:  0     (it is arithmetic - it cannot)")
    print("  under finding 46's rule: %d   of %d" % (minority_led, examined))
    print("of those, with a real majority sitting on the other side: %d"
          % with_rival_majority)
    print("")
    if reported:
        _, votes, denom, side, und = reported
        print("the fewest undetermined nodes that suffice, which is the")
        print("finding as it was reported:")
        print("  side %-14s %d node(s), of which %d answered"
              % ("".join(side), len(side), votes))
        print("  undetermined:        %s" % ", ".join(und))
        print("  denominator used:    %d, so %d votes looked like a majority"
              % (denom, majority_of(denom)))
        print("  denominator in fact: %d, needing %d"
              % (len(NODES), majority_of(len(NODES))))
        print("  so: leader on %d votes out of %d." % (votes, len(NODES)))
    print("")
    print("No two sides can lead at the same instant here, and that is not a")
    print("consolation: the %d cases with a majority on the other side are the"
          % with_rival_majority)
    print("ones that end as two leaders, and they do not need to be")
    print("simultaneous to hurt. One side leads now on a shrunken")
    print("denominator; the names resolve; a disjoint majority elects")
    print("properly. Two authorities, separated in time and overlapping in")
    print("what they believe they may decide.")
    print("")
    print("Not knowing about a node is not the same as knowing it is gone.")
    print("")


def part3():
    print("PART 3: min_cluster_size, the one number that is not a majority")
    print("-" * 78)
    print("The cold-start floor. It decides who may bring a cluster UP, is")
    print("not on the write path, and so never changes who a write waits")
    print("for. For a roster of %d, what each setting permits:" % len(NODES))
    print("")
    print("%6s %28s %28s"
          % ("floor", "cuts where one side may start", "cuts where BOTH may"))

    cuts = list(two_way_cuts(NODES))
    for floor in range(1, len(NODES) + 1):
        one = sum(1 for a, b in cuts
                  if len(a) >= floor or len(b) >= floor)
        both = sum(1 for a, b in cuts
                   if len(a) >= floor and len(b) >= floor)
        print("%6d %28d %28d" % (floor, one, both))

    print("")
    print("Read the right-hand column as the decision it is. At a floor of 3")
    print("on a roster of 5 no cut lets both halves start, because 3 and 3 do")
    print("not fit in 5. Lower it to 2 and %d of the %d cuts let each half"
          % (sum(1 for a, b in cuts if len(a) >= 2 and len(b) >= 2), len(cuts)))
    print("come up believing it is the cluster.")
    print("")
    print("The chapter says to set that number deliberately, and this is the")
    print("arithmetic behind the warning: on a cluster of five, a floor of 2")
    print("is a choice to allow a cluster of two, not an oversight. It is")
    print("also why the floor is a cluster fact in the configuration rather")
    print("than an image default - Jepsen finding 11, where a packaged image")
    print("carried it on every node and each half of a split could consider")
    print("itself seeded and whole.")
    print("")


def part4():
    print("PART 4: the general form, and why the roster is rows")
    print("-" * 78)
    print("Three ways to get the denominator wrong have now been counted:")
    print("")
    print("  a stale roster      each side counts a different list")
    print("                      ex/p1/12-election-denominator, part 4")
    print("  an unresolved node  left out of the count, shrinking the list")
    print("                      part 2 above, Jepsen finding 46")
    print("  a local floor       each image carries its own idea of the size")
    print("                      part 3 above, Jepsen finding 11")
    print("")
    print("They are the same mistake three times: the denominator came from")
    print("somewhere other than one agreed list. Infer membership from who")
    print("answers and a partition hands each side a smaller cluster that each")
    print("side believes is whole.")
    print("")
    print("Which is the argument for the shape the chapter describes rather")
    print("than for its details. A node is a member because a row says so. It")
    print("stops being one when the row is deleted. There is no timeout that")
    print("retires anybody, and a new node's arrival is an operator's decision")
    print("rather than a default's - because anything that lets a node assert")
    print("its own membership lets an image, a clone or a mis-copied")
    print("configuration assert it too.")


def main():
    part1()
    part2()
    part3()
    part4()

    # The assertion, rather than a printed summary: under the correct rule a
    # minority can never lead, over every combination enumerated in part 2.
    for side_a, side_b in two_way_cuts(NODES):
        for undetermined in subsets(NODES):
            for mine in (side_a, side_b):
                votes = len([n for n in mine if n not in undetermined])
                if votes >= majority_of(len(NODES)):
                    assert len(mine) * 2 > len(NODES), (mine, undetermined)
    return 0


if __name__ == "__main__":
    sys.exit(main())
