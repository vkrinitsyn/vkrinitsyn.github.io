# 18-move-the-leader - one command, and the bug only an operator could reach

**Class: Simulated** - `stepdown.py` is a self-contained state machine, no
cluster, no database, run on the authoring machine, and the output below is its
real output. `handover.sh` and `who-leads.sql` need a cluster, were **not run**,
and show no output.
**Requires:** Python 3 for `stepdown.py`. `handover.sh` needs three or more
nodes, an operator who can move leadership, and `NODES`, `TARGET` and `FROM` in
the environment. `who-leads.sql` needs one cluster node and should be run on
every node.

**Chapter:** 1.18, *Speedup: local leader, node 0, cluster WAL, HPC*
**Supports:** §The cheapest one is an operator command - the handover call, its
force flag, the verification from a third node, and the paragraph beginning
"**And it did not work the first time, for a reason worth the paragraph.**"

## What it shows

The chapter tells a story about a defect: a confirm used to repoint a node's
idea of who leads without standing the incumbent down, so the old leader went
on believing it led, logging a discrepancy, indefinitely. Automatic elections
almost never reached it; an operator handover reached it every time.

That is a claim about **reachability**, and reachability is checkable without a
cluster. `stepdown.py` writes both handlers - they differ by one sentence - and
runs them over every way a leader can be replaced.

**The one sentence is the whole fix, and the model shows it.** Two handlers,
one handover, printed side by side: the old one leaves `node1` holding the
leader role at term 7 while `node2` holds it at term 8, with `node1`'s
discrepancy log running; the new one leaves one leader and three nodes agreeing.

**Two paths of four reach the defect, and they are not the same kind of two.**
The operator handover reaches it *at the time*, every time, because the node
being replaced is healthy by construction - that is what an operator handover
is. The healed partition reaches it *later*: the incumbent never stopped
running, so the confirm it missed arrives on the heal, through the same handler,
while it still believes it leads. A crashed incumbent runs no handler at all,
and a node restarting learns its term from its peers on the way back - a
different path, and one the chapter does not describe as defective.

**And the third row is why the bug survived.** From the outside, a node coming
back from a partition and logging a leadership discrepancy looks like a symptom
of the partition. Everything about a healed partition is suspicious. So the one
automatic path that reached the defect reached it in the one state where its
own signal was camouflaged.

**Put a rate on it.** If a share q of automatic elections follow a crash and
the rest follow a partition, the automatic path reaches the defect at rate
`1 - q` and the operator path at rate 1, for every q. At q = 0.99 that is once
in a hundred elections against first run. The cost of the defect was never the
defect; it was the hundred elections. A system can be exercised correctly and
repeatedly for a long time and still leave one branch unvisited, because what
selects the branch is not the test's choice - it is whether the old leader
happened to be alive.

**The force flag, both halves.** The chapter says the promote request's force
flag bypasses the receiver's anti-bouncing guard and the candidate's own
eligibility gate, and that the automatic path never sets it - "which is the
right asymmetry". Model the guard as dropping a promote request within W of the
last leadership change, and put a flapping node beside an operator: the flapping
node gets 2 of its 8 nominations accepted instead of all 8, each of which would
cost the cluster an election; and **the operator's command without the flag is
dropped**. That is not a corner case - an operator moves leadership *because*
something just happened, so the command arrives inside the guard window almost
by definition. A handover feature without the flag would look intermittent,
which is worse than looking broken.

**What the flag costs, which the chapter does not price.** It bypasses two
gates and the chapter's sentence is about one. The other is the candidate's own
eligibility gate, so a node that would have refused to nominate itself can be
promoted anyway - and the honest statement of the asymmetry is longer than the
chapter's: an operator should not be second-guessed by a heuristic, **and** the
operator is now the only thing checking whether that node is a reasonable
leader. `who-leads.sql` section 3 is that check, out of chapter 15's own
payload, and it takes a second.

## `stepdown.py`, as run

```

==========================================================================
1. one handover, two handlers
==========================================================================

node1 leads at term 7. The operator promotes node2. The cluster
confirms node2 at term 8, and every live node is told.

  as it was:
      node1(leader, term 7, thinks node2 leads)
      node2(leader, term 8, thinks node2 leads)
      node3(follower, term 7, thinks node2 leads)
      two nodes hold the leader role: True
      node1's discrepancy log:        1 and counting

  as it is:
      node1(follower, term 8, thinks node2 leads)
      node2(leader, term 8, thinks node2 leads)
      node3(follower, term 8, thinks node2 leads)
      two nodes hold the leader role: False
      node1's discrepancy log:        silent

  The second handler differs by one sentence. That sentence is the
  whole fix, and the chapter is right that it is one sentence.

==========================================================================
2. which paths reach the handler at all
==========================================================================

The defect needs the incumbent to RUN the confirm handler while it
still believes it leads. A crashed node runs nothing. So the
question for each way of replacing a leader is simply whether the
incumbent is up when the confirm arrives.

  how leadership changed                        at the  and then     two
                                                  time     later leaders
  ----------------------------------------------------------------------
  operator handover, incumbent healthy             yes         -     YES
  automatic election, incumbent crashed             no    learns      no
  automatic election, incumbent partitioned         no       yes     YES
  operator handover, incumbent restarting           no    learns      no

  Two rows of four reach it, and they are not the same kind of two.

  The operator handover reaches it AT THE TIME, every time, because
  the node being replaced is healthy by construction - that is what
  an operator handover IS.

  The healed partition reaches it LATER, and only in the one
  automatic case where the incumbent never actually stopped running.
  Note what that row looks like from the outside: a node comes back
  from a partition and logs a leadership discrepancy. Everything
  about a healed partition is suspicious, so the discrepancy reads as
  a symptom of the partition rather than as a defect of its own.

  Which is the chapter's point and the general lesson under it: a
  feature that walks an existing path in a new order is the cheapest
  bug-finder a project has - not because it tries harder, but
  because it reaches a state the old paths reached only while
  everything else was also broken.

==========================================================================
3. how often the automatic path would have found it
==========================================================================

Automatic elections happen because something went wrong with the
leader. Say a share q of them follow a crash - a node that is gone,
runs no handler, logs nothing - and the rest follow a partition, where
the incumbent is alive and gets the confirm when the partition heals.

Then the automatic path reaches the defect at rate 1 - q, and the
operator path reaches it at rate 1. No value of q makes those equal.

           q      automatic reaches       operator reaches
  --------------------------------------------------------
        0.99                     1%                   100%
        0.95                     5%                   100%
        0.90                    10%                   100%
        0.75                    25%                   100%
        0.50                    50%                   100%

  The first row is the one worth sitting with. At q = 0.99 the
  automatic path reaches the defect once in a hundred elections, and
  the handover feature reached it on its first run. Those two
  sentences are about the same code.

  So the cost of the defect was never the defect. It was the hundred
  elections: a system can be exercised correctly, repeatedly, for a
  long time, and still leave one branch unvisited, because the thing
  that selects the branch is not the test's choice - it is whether
  the old leader happened to be alive.

  Note what is NOT claimed: no value of q is published anywhere in
  this book, and the table is a sensitivity, not a measurement. What
  the model shows is the shape - the operator path is at 100% for
  every q - and the shape is the chapter's claim.

==========================================================================
4. the force flag, and why both halves of it are right
==========================================================================

The promote request carries a force flag that bypasses the
receiver's anti-bouncing guard and the candidate's own eligibility
gate, and the automatic path never sets it.

Model the guard as the chapter describes its purpose: a promote
request is dropped if leadership changed within the last W seconds.
Then take a node that is flapping - coming back and nominating itself
every few seconds - and an operator who issues one command.

  guard window W           10 s
  flapping node nominates  every 2.5 s

       t  who                      forced    outcome
  ----------------------------------------------------
     0.0  flapping node                no   accepted
     1.0  operator, forced            yes   accepted
     1.0  operator, unforced           no    dropped
     2.5  flapping node                no    dropped
     5.0  flapping node                no    dropped
     7.5  flapping node                no    dropped
    10.0  flapping node                no   accepted
    12.5  flapping node                no    dropped
    15.0  flapping node                no    dropped
    17.5  flapping node                no    dropped

  the flapping node: 2 accepted, 6 dropped in 18 s
  the operator, with the flag:    accepted
  the operator, without the flag: dropped

  Both halves of the asymmetry earn their place, and the second half
  is the one that is easy to get wrong:

  * WITHOUT the guard, the flapping node takes leadership 8 times
    instead of 2, and every one of those is an election the cluster
    pays for - about twelve seconds of settling each, by the
    chapter's own measurement.
  * WITHOUT the force flag, the operator's command is dropped exactly
    when it is most needed. An operator moves leadership BECAUSE
    something just happened, so the command arrives inside the guard
    window almost by definition. A handover feature without the flag
    would look broken and intermittent, which is worse than looking
    broken.

==========================================================================
5. what the flag costs, which the chapter does not price
==========================================================================

The flag bypasses two gates, and the chapter's sentence is about the
first one. The second is the candidate's own eligibility gate: a node
that would have refused to nominate itself can be promoted anyway.

So the honest statement of the asymmetry is longer than the
chapter's:

  an operator saying 'that node, now' should not be second-guessed
  by a heuristic - AND the operator is now the only thing checking
  whether that node is a reasonable leader.

Which is a real cost, and the book has the two tools for it already:
chapter 13's roster is where a node's standing is readable, and
chapter 15's version payload is where 'how far behind is it' is
readable. who-leads.sql reads both before the handover rather than
after, because reading them after is how you find out.

No measurement here. The cost of promoting a node that is behind is
not published, and the size of it depends on how far behind.

==========================================================================
6. what this model cannot show
==========================================================================

* It is written from the chapter's prose and not from the code. It
  shows that a protocol described this way HAS the defect and that
  the operator path reaches it every time. It is not evidence about
  what any particular build did - the project's own test is, and the
  chapter cites it.
* The term mechanics are deliberately thin. Whether a forced election
  bumps the term, and by how much, is not something this book
  specifies; the model keeps the incumbent's term untouched by a
  confirm, which is the behaviour the chapter describes, and does not
  guess at the rest.
* The recovery path is assumed sound. A node that was down when the
  confirm went out learns the term from its peers on the way back,
  and nothing in the chapter says that path was defective. If it
  were, row 2 of part 2 would change and the whole argument would
  change with it.
* The guard window W, the flapping interval and q are all invented
  for the illustration. None is published.
* Twelve seconds of settling is a measurement, not a model output.
  Nothing here derives it, and handover.sh is where it would be
  checked.

all assertions hold.
```

## How to run it

```sh
python3 stepdown.py                # no arguments, no dependencies

psql -f who-leads.sql              # on EVERY node, not one

export NODES="node-a node-b node-c"
export TARGET=node-b               # who should lead at the end
export FROM=node-c                 # who issues it - not the target
export PGDATABASE=... PGUSER=...
./handover.sh
```

## What to look for

- **In `stepdown.py`, that part 2's table has two `YES` rows and part 3
  explains why only one of them was ever noticed.** The healed-partition row
  is the model's own addition - the chapter says automatic elections "almost
  never" reach the defect, and this is which automatic election does.
- **The guard and the flag are a pair.** Removing either one breaks something:
  without the guard a flapping node buys the cluster four times as many
  elections, and without the flag the operator's command fails exactly when it
  is needed. Part 4 prints both outcomes from one timeline.
- **In `handover.sh`, that "agreed within 12 seconds" and "stayed stable" are
  two claims.** The script times the first and then watches for `WATCH`
  seconds doing nothing, counting changes. A cluster that agrees and then
  changes its mind has not finished.
- **That the script refuses to run with `FROM` equal to `TARGET`.** Running the
  call on the target forces an election locally, which is legal and is the
  *other* code path - not the one the chapter's verification exercised.
- **In `who-leads.sql`, that section 2 prints the payload unfiltered.** Section
  1's filter matches on field names and field names are a build detail;
  `ex/p1/13-roster-rows` is where that convention comes from. If `handover.sh`
  never sees the target named, a wrong field name is the first thing to
  suspect.
- **Section 3's question, asked before the handover rather than after.** A node
  with anything missing is a node that would have refused itself.

## What it cannot show

- **`stepdown.py` is written from the chapter's prose, not from the code.** It
  shows that a protocol described this way has the defect and that the operator
  path reaches it every time. It is not evidence about what any build did - the
  project's own dated test is, and the chapter cites it.
- **The term mechanics are deliberately thin.** Whether a forced election bumps
  the term, and by how much, is not something this book specifies. The model
  leaves the incumbent's term untouched by a confirm, which is the behaviour
  the chapter describes, and guesses at nothing else.
- **The recovery path is assumed sound.** If learning the term on the way back
  were also defective, row 2 of part 2 changes and the whole argument changes
  with it.
- **W, the flapping interval and q are invented for the illustration.** None is
  published, and part 3 is a sensitivity rather than a measurement.
- **Nothing here measures the twelve seconds.** It is the chapter's figure;
  `handover.sh` is where it would be checked, and it was not run.
- **Nothing here prices a bad promotion.** The cost of promoting a node that is
  behind depends on how far behind, and this book publishes no measurement of
  it.
- **No log is read.** The chapter reads the settling out of the logs; these
  files read it out of `yt_info('E')` instead, because a log line carries
  statement text and row contents and leadership is available as data.

## Source

The handover call, its three forms of node identifier, the force flag and the
two gates it bypasses, the verification from a third node, the twelve seconds of
agreement and stability, and the step-down defect with its explanation are
chapter 18's §The cheapest one is an operator command, from
`yt-cluster-lite/tests/cluster-test2.md`'s appendix. The convention of printing the
`yt_info('E')` payload rather than parsing it, and the roster digest, are
`ex/p1/13-roster-rows`'. The "how far behind" fields are chapter 15's and
`ex/p1/15-how-far-behind`'s. That nothing is lost while an election runs is
chapter 12's. The two handlers, the four scenarios, the q table and the guard
timeline are this file's and are **derived**.
