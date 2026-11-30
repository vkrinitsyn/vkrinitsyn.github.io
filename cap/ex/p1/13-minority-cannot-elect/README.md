# 13-minority-cannot-elect - the denominator, and three ways to shrink it

**Class: Simulated** - a self-contained program, no cluster, run on the
authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else.

**Chapter:** 1.13, *Roster, membership, rank*
**Supports:** §Who may vote, the four questions of §Membership is a list, not
a guess, and three of the four Jepsen findings in §Unconfirmed, and the
operator's part.

## What it models, and what it does not

Chapter 12's example proved that at most one side of a cut can hold a majority
**as long as every side counts the same denominator**. This one is about the
denominator. Every way the chapter names of ending up with the wrong one, with
the cases counted rather than described.

No messages, no timeouts, no votes cast: it computes who *could* elect under a
given counting rule, which is arithmetic. A rule that permits a leader is not
a prediction that one appears.

## The output

**Part 1 - the four questions, and five nodes that answer them differently.**
Every node has a roster row, so every one is a member. Nothing else about them
agrees:

```
node   state    condition                member?   reachable?  may vote?   write waits?
A      up       reachable                yes       yes         yes         by level
B      up       reachable                yes       yes         yes         by level
C      up       ping fails               yes       no          yes         by level
D      up       name has not resolved    yes       UNKNOWN     yes         by level
E      Spare    joining, still copying   yes       yes         no (Spare)  yes TODAY

roster rows:                  5
counted for quorum:           4   (a Spare is not)
so a candidate needs:         3
reachable right now:          2   (A, B)
```

**Part 2 - Jepsen finding 46, enumerated.** Every two-way cut of five nodes
against every set of nodes whose state is undetermined, under two counting
rules: 480 combinations, 930 sides.

```
sides that led on FEWER VOTES than the roster's majority needs:
  under the correct rule:  0     (it is arithmetic - it cannot)
  under finding 46's rule: 265   of 930
of those, with a real majority sitting on the other side: 65

the fewest undetermined nodes that suffice, which is the
finding as it was reported:
  side AB             2 node(s), of which 2 answered
  undetermined:        C, D
  denominator used:    3, so 2 votes looked like a majority
  denominator in fact: 5, needing 3
  so: leader on 2 votes out of 5.
```

**Part 3 - `min_cluster_size`, for a roster of five:**

```
 floor cuts where one side may start          cuts where BOTH may
     1                           15                           15
     2                           15                           10
     3                           15                            0
     4                            5                            0
     5                            0                            0
```

**Part 4** names the three mistakes side by side and says why they are one
mistake.

## What to look for

- **Part 1's four columns never agree, and that is the chapter's whole
  argument.** C cannot be reached and still counts. D's state is unknown and
  still counts. Neither is a vote anybody can collect. The number to reach
  does not fall because the nodes needed to reach it went quiet - going quiet
  changes a node's *state*, which is measured, not the *roster*, which is
  declared.
- **E's last column is the one honest wrong in the table.** A Spare still
  copying is counted as up by today's write-side code, so a write can wait for
  a node that cannot usefully answer yet. The fix is specified and is **design,
  no code written**, which is why the column says TODAY rather than yes.
- **265 of 930, against a rule that cannot do it even once.** That is the
  difference between the two counting rules stated as a count. The correct
  rule's zero is not a measurement; it is arithmetic, and the assertion at the
  bottom of the file checks it over the same enumeration rather than trusting
  the reasoning.
- **The reported case is reached with only two nodes undetermined**, and it is
  the finding verbatim: a two-node side, both answering, a denominator of three
  instead of five, and a leader on two votes out of five. It does not take an
  exotic failure - two containers not up yet will do.
- **No two sides can lead at the same instant, and that is not a consolation.**
  The arithmetic will not allow it, because the sides share the nodes that
  answer. The 65 cases with a majority on the other side are the ones that end
  as two leaders anyway: one side leads now on a shrunken denominator, the
  names resolve, and a disjoint majority elects properly. Two authorities
  separated in time and overlapping in what they believe they may decide. An
  example that only looked for simultaneous leaders would have reported zero
  and missed the defect.
- **Part 3's right-hand column is a decision, not a diagnostic.** At a floor of
  3 on a roster of 5 no cut lets both halves start, because 3 and 3 do not fit
  in 5. At 2, ten of the fifteen cuts let each half come up believing it is the
  cluster. The chapter says to set that number deliberately; this is the
  arithmetic behind the warning.
- **The floor is the one number in the chapter that is not a majority**, and it
  is not on the write path, so it never changes who a write waits for. Mixing
  it up with the quorum rule is the easiest way to misread the chapter, which
  is why it gets a part of its own.

## What it cannot show

- **It models no protocol.** Terms, timeouts, candidate state, vote
  persistence, the voter's refusal of a candidate behind its own position -
  none of it is here. What is here is the counting these mechanisms protect.
- **The findings are reconstructions, not reproductions.** Finding 46 is
  modelled as "the undetermined nodes are subtracted from the denominator",
  which is what the chapter's one-line description implies; the actual defect
  was in code this program has not seen. The same holds for finding 11, which
  part 3 approaches through the floor's arithmetic rather than through the
  packaged image. That they are already fixed is the chapter's record, not this
  program's.
- It says nothing about **who a write waits for** beyond part 1's one column.
  That question belongs to the per-table level of chapter 17 and to each node's
  state, and the honest narrow description of today's code - the count treats
  any peer not marked unreachable or in collision as up - is the chapter's,
  measured there.
- Five nodes throughout. The argument is general and the enumeration is not,
  for the reason chapter 12's example gives: the subsets grow faster than the
  result changes.
- Nothing here touches **rank**. The field ships frozen with its live
  computation behind two configuration gates that default off, so the roster's
  decisions are made on position and state, and a reader building a dashboard
  should treat `rank` as reserved. That is the chapter's status statement and
  not something this program could check.

## Source

§Who may vote, the four questions, the Spare not being counted for quorum, the
floor's scope and the four Jepsen findings are the chapter's own. Findings 46
and 11 are published by the project and are the stated exception to this book's
rule about not printing defects. The enumerations, the 265, the 65 and the
floor table are **derived** - no figure here comes from the test record.
