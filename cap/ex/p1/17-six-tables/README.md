# 17-six-tables - the procedure as code, and then tested

**Class: Simulated** - `questions.py` is a self-contained program, no
database, run on the authoring machine, and the output below is its real
output. `schema.sql` runs on any PostgreSQL and `answers.sql` needs a cluster;
neither was **run**, and they show no output.
**Requires:** Python 3 for `questions.py`. `answers.sql` needs a cluster node
and six encoded values from the operator tool - `CFG_ZERO`, `CFG_ONE`,
`CFG_ONE_SC`, `CFG_ONE_SC_ZONE`, `CFG_HALF_SC`, `CFG_NONE`.

**Chapter:** 1.17, *Choosing a level per table*
**Supports:** §Six questions, in this order, §The schema, answered, and
§The rule the procedure cannot express, and must - the six-question procedure,
the answer table for six tables, and the seventh step that is not a question
about a table at all.

## What it shows

Replaying the chapter's answer table is worth something: it turns a table a
reader nods at into one a reader can check. It does not test the procedure,
and a procedure is the kind of thing worth testing. So `questions.py` encodes
the six questions as a function, runs the chapter's six tables through it, and
then runs **every combination of answers the questions admit** - 2 x 2 x 2 x 4
x 2 x 2 = 128.

Three findings came out of that, and two of them changed the chapter.

**`rates` does not derive.** Its answer row reads question 2 as *no* - nobody
computes a new rate from the rate they just read - and its level carries
sequential consistency **on**. No path through the six questions produces that,
and the difference is in the `sc` field alone: the mode and count derive
exactly. It is not an error in the level. It is a decision the six questions
cannot express, and the chapter now says so where it justifies that row: with
sequential consistency off, a majority party is *a* majority each time rather
than *the same* majority, so the node lagging on the dollar rate need not be
the node lagging on the euro rate, and the window stops being a property of a
node and becomes a property of each row. That is a real reason and it is not
question 2's reason.

**Question 1 is the one the worked schema never exercises**, and running it
through shows why that matters. All six tables answer it *no*, which the
chapter itself predicts - "it is rarer than it sounds". But of the 64
combinations that answer it *yes*, the procedure can decide only 16, and in
every one of those the answer is `all`. The reason is structural rather than a
gap in the chapter: **a count does not name which nodes.** `nodes` count 1 says
one peer acknowledged; it does not say the peer holding the other row is the
one that did. `half` has the same problem. So the only level that satisfies a
cross-node constraint out of this procedure alone is `all` - which is exactly
why the chapter's question 1 points at chapter 24's mechanism instead of at a
level. And the corner that follows: **a placed table with a cross-node
constraint has no legal level here at all**, because `all` is what the
constraint needs and `all` is what placement refuses.

**And one pair of answers is contradictory rather than cheap.** Question 1
*yes* with question 6 *no* - a constraint that must hold across rows on
different nodes, on a table not replicated to any other node - is 32 of the
128 combinations, and question 6's short circuit would otherwise answer
`none`. That is not a cheap answer but a wrong one. The six questions are not
independent, and that is the only pair in the set that is not.

**Part 4 then asks which questions move the answer**, which sharpens the
chapter's claim about order. Question 6 moves every combination, because a
*no* ends the procedure - an argument for asking it first, and the chapter asks
it last. That is not a contradiction: it is last because it cannot be answered
honestly until the others have been. What the sensitivity analysis shows is
that "the order is the whole trick" is a claim about how answers are
**obtained** and not about how the level is **computed** - the function is
pure in its six arguments and does not care what order they were gathered in.
The failure the chapter warns about, a schema uniformly at the strongest level
"to be safe", is a failure to answer the questions rather than to sort them.

**`schema.sql` carries the other half of question 1.** The constraints are not
decoration: the question cannot be answered about a schema whose constraints
live in the application. The file prints every constraint in the six tables
with its definition, and every one is satisfiable from a single row or from
rows a foreign key already ties to one parent. That is the chapter's "rarer
than it sounds" in a form that can be checked.

**`answers.sql` writes the six configuration rows and prints the chapter's
answer table beside what is in effect**, with a `NO CONFIGURATION IN EFFECT`
value for the case that costs the most. It also prints the transaction table,
with a note that nothing in SQL derives it - it depends on which tables each
transaction writes, which is in the application, and that is the seventh step
a schema review skips.

## `questions.py`, as run

```

==========================================================================
PART 1 - the chapter's six tables, through the procedure
==========================================================================

  table                 derived                  the chapter says         
  accounts, postings    nodes 1, sc on           nodes 1, sc on           ok
  sessions              nodes 0, sc off          nodes 0, sc off          ok
  products              nodes 1, sc off          nodes 1, sc off          ok
  events                none                     none                     ok
  patients              nodes 1, sc on           nodes 1, sc on, zone routing ok
  rates                 half, sc off             half, sc on              DIFFERS

  5 of 6 reproduce.

  This is a weaker check than it looks, and it still found
  something. The answers were read off the chapter's own answer
  table, so what it compares is the procedure as encoded here
  against the levels as written there - which catches a
  transcription error or an inconsistency between the chapter's
  two tables, and nothing about whether the reasoning is right.

  THE ONE THAT DIFFERS: `rates`. Its answer row reads question 2
  as `no` - nobody computes a new rate from the rate they just
  read - and its level carries sequential consistency ON. No
  path through the six questions produces that, and the
  difference is in the `sc` field alone: the mode and count
  derive exactly.

  It is not an error in the level. It is a decision the six
  questions do not reach, and the chapter now says so where it
  justifies that row: with sequential consistency off, a majority
  party is A majority each time rather than THE SAME majority, so
  the node lagging on one rate need not be the node lagging on
  another, and the window stops being a property of a node and
  becomes a property of each row. That is a real reason and it is
  not question 2's reason.

  Which is the useful kind of result from encoding a procedure:
  the one row that does not derive is the one carrying a decision
  the procedure cannot express. Part 3 is the other one.

==========================================================================
PART 2 - every combination of answers the questions admit
==========================================================================

  128 combinations:

    determined       76    59.4%
    refused           4     3.1%
    undecided        16    12.5%
    contradictory    32    25.0%

  and the levels the determined ones land on:

    none                       32
    nodes 1, sc off             8
    nodes 1, sc on              8
    all, sc off                 8
    all, sc on                  8
    nodes 0, sc off             4
    nodes 0, sc on              4
    half, sc off                2
    half, sc on                 2

  Two of those four statuses are findings rather than
  bookkeeping.

  CONTRADICTORY is the pair question 1 yes with question 6 no: a
  constraint that must hold across rows on different nodes, on a
  table that is not replicated to any other node. The six
  questions do not say this cannot happen, and question 6's
  short circuit would otherwise answer `none` - which is not a
  cheap answer but a wrong one. The questions are not
  independent, and that is the only pair in the set that is not.

  `nodes 0, sc on` in the list above is legal and nearly
  vacuous: chapter 16 says sequential consistency chooses the
  same set of nodes for a table's writes 'except under nodes=0
  or none, where there is no set to choose'. What is left of it
  there is the refusal - two writers still meet as 40409 - which
  matters exactly when question 3's 'one source' turns out to be
  wrong, and is the cheapest insurance in the table.

==========================================================================
PART 3 - question 1 is the one the worked schema never exercises
==========================================================================

  All six of the chapter's tables answer question 1 'no'. The
  chapter says as much - 'it is rarer than it sounds' - so that
  is consistent rather than an oversight. But it means the only
  question whose yes forces two-phase commit is never worked
  through, and running it through the procedure is informative:

    combinations with Q1 = yes                   64
    contradictory with Q6 = no                   32
    of the rest, the procedure cannot decide     16
    of the rest, it can, and the answer is all   16

  The reason is structural rather than a gap in the chapter. A
  COUNT does not name WHICH nodes. `nodes` count 1 says one peer
  acknowledges; it does not say the peer holding the other row is
  the one that did. `half` says a majority; same problem. So the
  only level that satisfies a cross-node constraint out of this
  procedure alone is `all`, and the chapter's question 1 points
  at chapter 24's mechanism precisely because a level is not the
  whole answer.

  And the corner that follows: a PLACED table with a cross-node
  constraint has no legal level here at all. `all` is what the
  constraint needs and `all` is what placement refuses. The
  resolution is not a level either - it is that the constrained
  rows have to be placed together, which is chapters 20 and 21.
  `patients` escapes this only because its constraint, like every
  other table's in the schema, is within one row's jurisdiction.

==========================================================================
PART 4 - which questions actually move the answer
==========================================================================

For each question, in how many of the 128 combinations does
changing that one answer change the derived level?

  question                      changes    share
  1 cross-node constraint           128   100.0%
  2 read feeds write                 48    37.5%
  3 sources per row                  16    12.5%
  4 copies after one loss            32    25.0%
  5 placement                        40    31.2%
  6 replicate at all                128   100.0%

  Question 6 moves every combination, because a `no` ends the
  procedure - which is an argument for asking it FIRST, and the
  chapter asks it last. That is not a contradiction: it is last
  because it cannot be answered honestly until 1 to 5 have been.
  'Is it worth replicating at all' is unanswerable before you
  know who writes it, who reads it and what survives a loss.

  Which sharpens what the chapter's claim about order is. 'The
  order is the whole trick' is a claim about how answers are
  OBTAINED, not about how the level is COMPUTED - the function
  above is a pure function of its six arguments and does not care
  what order they were gathered in. The failure the chapter warns
  about, a schema uniformly at the strongest level 'to be safe',
  is a failure to answer the questions, not a failure to sort
  them.

==========================================================================
PART 5 - what 'uniformly strongest to be safe' would cost
==========================================================================

The chapter calls uniform configuration at the strongest level
'the expensive mistake chapter 16 priced'. For the six tables, on
the book's own measured figures:

  table                 derived level              ms
  accounts, postings    nodes 1, sc on     15.590 (bracketed)
  sessions              nodes 0, sc off         2.577
  products              nodes 1, sc off    15.590 (bracketed)
  events                none               0 (not replicated)
  patients              nodes 1, sc on     15.590 (bracketed)
  rates                 half, sc off           18.257

  total, one write each as derived             67.603
                        all at `half`         109.542
                        ratio                    1.62x

  That total is a toy: it weights six tables equally when the
  schema's actual traffic is overwhelmingly `sessions` and
  `events` - the two cheapest - so the real ratio is larger and
  this arithmetic understates it. `half` for everything also
  understates the mistake, since 'to be safe' usually means
  `all`, which this book has no measured figure for.

all assertions passed

```

## How to run it

```sh
python3 questions.py               # needs nothing

psql -f schema.sql                 # any PostgreSQL

export CFG_ZERO=... CFG_ONE=... CFG_ONE_SC=... \
       CFG_ONE_SC_ZONE=... CFG_HALF_SC=... CFG_NONE=...
psql -f answers.sql -v zero="$CFG_ZERO" -v one="$CFG_ONE" \
     -v one_sc="$CFG_ONE_SC" -v one_zone="$CFG_ONE_SC_ZONE" \
     -v half_sc="$CFG_HALF_SC" -v cfgnone="$CFG_NONE"
```

## What to look for

- **The `DIFFERS` line in part 1 is the point of part 1**, not a defect in it.
  A procedure encoded faithfully should reproduce a worked example; the row
  that does not is the row carrying a decision the procedure cannot express.
- **Part 2's `contradictory` count.** 32 of 128, from one pair of answers, and
  the procedure as written would have answered them with a level.
- **`nodes 0, sc on` in part 2's level list is legal and nearly vacuous**, and
  the program says why: chapter 16 excepts `nodes=0` and `none` from the
  same-set-of-nodes rule, so what is left of sequential consistency there is
  the refusal - two writers still meet as `40409`. Which matters exactly when
  question 3's "one source" turns out to be wrong, and is the cheapest
  insurance in the table.
- **Part 4's question 6 row, at 100%.** Then read the paragraph under it: the
  question that moves everything is the one asked last, for a reason that is
  about people rather than about logic.
- **In `answers.sql`, `patients` is the row to watch while it runs.** Chapter
  16's guardrail refuses placement with `half` or `all` *where the row is
  written*, so a wrong encoded value raises there rather than at some later
  commit. It is one of the few places in this chapter where a wrong answer is
  caught for you.
- **`NO CONFIGURATION IN EFFECT` is the most expensive outcome on that page**,
  and it is listed first in the reading order for that reason - it is the
  chapter's §Where the argument fails, which is a row that was written and is
  not read.

## What it cannot show

- **`schema.sql` and `answers.sql` were not run.** The authoring machine has
  no PostgreSQL, no cluster and no container runtime. Only `questions.py` ran.
- **Part 1 is a weak check and the file says so.** The answers were read off
  the chapter's own answer table, so what it compares is this encoding of the
  procedure against those levels. It catches a transcription error or an
  internal inconsistency - which is how `rates` surfaced - and says nothing
  about whether the reasoning behind any answer is right.
- **The encoding of the procedure is an interpretation.** The chapter is prose;
  the mapping from "how many copies must survive the loss of one machine" to a
  mode and a count is this file's reading of it. Another reading could
  plausibly map `zero` copies to `none` rather than to `nodes` count 0, and the
  128-combination counts would move. The findings that survive that are the
  structural ones in parts 3 and 4, which do not depend on the mapping of
  question 4.
- **The answer space is this file's too.** Four values for question 4 and two
  for the rest is the chapter's own vocabulary, and a real schema has answers
  that are neither - "one source, probably", "a majority of the nodes in one
  zone". `ex/p1/17-second-writer` is about the first of those.
- **Part 5's total is a toy and is labelled as one.** It weights six tables
  equally where the schema's traffic is overwhelmingly `sessions` and `events`,
  the two cheapest, so the real ratio is larger than 1.62x. `half` for
  everything also understates the mistake, since "to be safe" usually means
  `all`, for which this book has no measured figure.
- It does not check that any configuration row has the mode its variable name
  claims. The encoded values are opaque, and `answers.sql` prints what is in
  effect precisely because the name of a shell variable is not evidence.

## Source

§Six questions, in this order, §The schema, answered, §Why each one, in a
sentence and §The rule the procedure cannot express, and must are the
chapter's own, including the six tables, the answer table, the transaction
table and the statement that a question 1 yes is rarer than it sounds. The
guardrail refusing placement with `half` or `all` where the row is written,
and sequential consistency's exception under `nodes=0` and `none`, are chapter
16's. The 2.577 and 18.257 ms figures in part 5 are chapter 01's measured
round, and the bracket for `nodes` count 1 is `ex/p1/17-the-fourth-row`'s. The
encoding of the procedure, the exhaustive enumeration, the contradictory pair,
the sensitivity analysis and the `all`-is-the-only-answer result for question 1
are written for the book and are **derived** rather than measured.
