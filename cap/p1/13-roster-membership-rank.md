---
layout: book
book: cap
lang: en
kind: chapter
part: 1
chapter: "13"
order: 113
title: "Roster, membership, rank"
permalink: /cap/1/13-roster-membership-rank/
---

# 13. Roster, membership, rank

> A majority is a fraction, and chapter 12 spent it without saying what the
> denominator is made of. It is a list of rows, written only by the leader,
> and a node's presence in it is a different question from whether the node is
> reachable, whether it may vote, and whether a write waits for it. This
> chapter separates those four and says which of them is a row, which is a
> measurement, and which is still a design.

## Membership is a list, not a guess

The temptation, in a system where nodes come and go, is to let membership be
inferred: whoever answers is in, whoever stops answering is out. It is
appealing because it needs no operator and no state, and it is fatal for the
same reason, because it lets the denominator move. A partition that cuts three
nodes from two gives each side a smaller cluster that each side believes is
whole, and both sides count a majority of themselves.

So membership here is a written list. A node is a member because there is a
row saying so, and it stops being a member when that row is deleted - never
because it went quiet. Going quiet changes its *state*, which is measured;
it does not change the *roster*, which is declared.

Four questions, which this chapter keeps apart because conflating any two of
them is a bug the Jepsen suite has already found:

| Question | Answered by | Changes when |
|---|---|---|
| Is this node a member? | a row in the roster | an operator adds or deletes the row |
| Can we reach it right now? | the ping | the network or the node changes |
| May it vote? | the roster, and its position | never, except by the row |
| Does a write wait for it? | the per-table level, and the node's state | per statement |

## The roster as rows

The cluster's configuration lives in lettered modules, and the roster is
module **N**. A row is a node:

```
<uuid> = host:port[;mac;descr]
```

The uuid is the node's identity - the same one `yt.node` carries in chapter
11's configuration file - and the rest is how to reach it and what to call it
in a console. The rules around the rows are the load-bearing part.

**Only the leader writes module N.** A member that wants to join or change its
own row asks; it does not write. That is what makes the roster a single
agreed-upon list rather than a set of local opinions.

**A node is never removed from the list by the nodes that cannot see it.** The
previous section's rule, as code: an unreachable member keeps its row, keeps
being counted in the denominator, and keeps being pinged. There is no timeout
that retires anyone.

**Retirement is a deleted row, and it takes effect at once.** When the row
goes, members stop pinging that node, stop counting it, and stop waiting for
it - no drain interval, no tombstone to expire. Chapter 11's way out starts
with exactly this step, and the reason it is step 2 rather than step 4 is that
every later step is quieter once the row is gone.

The neighbouring modules are worth naming only so the reader knows what a
module is: **K** holds the keys of approved nodes, **Z** maps each node to its
availability zone with its tier and level, **G** the shard groups, **A** the
per-table configuration of chapter 17, **J** the joins waiting for approval,
**U** the databases to replicate. The configuration chapter in Part 5 is where
they are set out; here only N, K and J matter.

*Example: `ex/p1/13-roster-rows/`.*

## Two ways in: a cold start, and a cluster already running

A node becomes a member one of two ways, and the second is not a variation of
the first.

**A cold start.** Every node has the list of every server before anything is
running - from its configuration and its peer list - and on startup each one
dials the others and the first election runs from there. Nobody is admitted,
because nobody is yet a member in the sense the rest of this chapter means:
the roster is the list they all already carry. Two details of it matter later.
The election waits a configured interval for the others to appear rather than
racing them. And the term it opens is not 1 but the next above the highest any
participant holds - its own, the terms it holds data of, and every term its
members named in the last round of pings - so a cluster restarted whole
resumes above its old terms instead of reissuing them. That rule was bought:
a node back from a kill in term 8 asked for term 9 while three members already
stood in term 9, won, and issued that term's subterm numbers a second time.

The floor for that election is `min_cluster_size`, and it is the one place a
number other than a majority decides who may elect. It also refuses a pause,
refuses a zone split, and governs single-node mode. It is **not** on the write
path, so it never changes who a write waits for - and the next section is
where the difference bites.

**Admission to a running cluster.** This is the path the rest of the chapter
describes: the join waits as a row in module J, the leader approves it, the
node's row is written into module N, and the node copies what it lacks as a
Spare until the leader admits it. The operational difference is that a cold
start trusts the configuration it was given, while a runtime join has to be
*granted*. What makes a grant more than a formality - the node's key, the
approval that turns a key into eligibility, the signature on what a joining
node sends - is the subject of the security part, and this chapter stops at
the J row and the N row. A cold start's members are promoted in the ping loop
and never ask, so nothing in that mechanism gates them; that asymmetry is
worth knowing before Part 3 explains it.

## Who may vote

The election denominator is the roster, and a candidate needs a strict
majority of it counting itself. Three consequences, and the third is the one
that is easy to get wrong:

- **A minority cannot elect** - as long as the number to reach is a majority
  of the roster. Not because trying is forbidden, but because two nodes out of
  five count two. The exception is the one named above and it is configured
  rather than accidental: a cold start counts against `min_cluster_size`, so a
  five-node cluster whose floor is set to 2 has decided that two of its nodes
  may bring it up. Set that number deliberately; on a cluster of five it is a
  choice to allow a cluster of two, not an oversight.
- **An even cluster has no free lunch.** Four nodes need three. A two-two
  split elects nobody, which is correct and is also why the deployment
  chapters push for odd counts.
- **An unresolved node counts in the denominator, not out of it.** This is
  Jepsen finding 46: a host whose state could not be determined - a name that
  had not resolved yet, a container not up - was being left out of the
  majority count, which shrank the denominator and let a node
  become leader on two votes out of five. Not knowing about a node is not the
  same as knowing it is gone.

To that, chapter 12's rule: a voter also refuses a candidate whose position is
behind its own. Membership entitles a node to be *asked*; it does not entitle
it to win.

*Example: `ex/p1/13-minority-cannot-elect/`.*

## Who a write waits for

This is the question the roster does *not* answer, and the distinction matters
because a reader who assumes otherwise will mis-predict latency.

A write's parties come from the per-table level of chapter 17 - all nodes,
half, none - and from each node's current state. The honest description of
today's code is narrow: the count treats any peer that is not marked
unreachable or in collision as up, and the total is the length of the peer
list. That is simple and it is wrong at one edge: **a Spare that is still
copying tables counts as up**, so a write can wait for a node that cannot
usefully answer yet.

The designed fix is specified: parties are taken from the nodes that are
actually in a state to apply, with a joining node outside every write's count
until it follows. It is **design, no code written**.

Two related rules are built:

- **An outdated table blocks, bounded.** A write to a table a node has not
  finished copying waits for a bounded period and then returns for the
  application to retry, rather than waiting without limit or silently
  succeeding on an incomplete table.
- **Gaps are pulled whatever the state.** Jepsen finding 24 was a Spare that
  never caught up, because the routine that pulls missing writes skipped
  nodes not marked up - including the Spare doing the catching up. A node now
  pulls its gaps regardless of its own state, which is the only way the state
  can ever change.

<figure>
<img src="/cap/img/p1-13-four-questions.svg" alt="member, reachable, voter, party as four overlapping sets over the same five nodes, with one node in each intersection">
<figcaption><b>Figure 1.13.1.</b>
Member, reachable, voter, party as four overlapping sets over the same five
nodes, with one node in each intersection.
</figcaption>
</figure>

## Spare: one state, three ways in, one way out

A Spare is a member that is not counted for quorum. It has a row, it is
pinged, it replicates, and it does not vote and is not waited for.

Three ways in:

1. **Joining.** A new node is Spare while it copies, which is most of what
   chapter 11's migration procedure does.
2. **Falling behind.** A member whose gap grows past the threshold below is
   demoted to Spare by the leader.
3. **Asking.** An operator can park a node as Spare deliberately - for
   maintenance, or to keep a reporting replica out of the write path.

One way out: catching up past the admission threshold, which the leader grants.
There is no second path, no partial state and no "almost caught up" - which is
the property that makes the state machine small enough to reason about.

A node that wants to pause needs the leader's grant, so that a cluster cannot
be talked down to no quorum one polite request at a time. An operator who
means it can override with `force`, and then the consequence is theirs.

<figure>
<img src="/cap/img/p1-13-spare-states.svg" alt="the Spare state machine">
<figcaption><b>Figure 1.13.2.</b>
The Spare state machine: three arrows in, one out, with the two thresholds on
the one that leaves.
</figcaption>
</figure>

## The two thresholds, and why they differ

Admission and demotion do not use the same number, on purpose.

| Transition | Threshold |
|---|---|
| Spare becomes a full member | its gap is within **half** the lag budget |
| A full member becomes Spare | its gap has exceeded **the whole** budget |

A single threshold would flap: a node sitting exactly at the line would be
promoted, demoted and promoted again, and each transition changes the
denominator a write is counted against. The gap between half and whole is
hysteresis, and its width is how long a node has to prove it is keeping up
rather than touching the line.

What the gap is measured *from* matters as much. The leader measures a node's
age from its own ring of closed subterms - the same subterms of chapter 12 -
rather than asking each node to estimate its own lateness. A node that is
behind is, by definition, the node least able to say how far behind it is: its
own view is missing exactly the writes in question. So the measurement is made
by the one participant that has them all.

*Example: `ex/p1/13-spare-promotion/`.*

<figure>
<img src="/cap/img/p1-13-hysteresis.svg" alt="a node's gap over time against both thresholds">
<figcaption><b>Figure 1.13.3.</b>
A node's gap over time against both thresholds, drawn so the flapping a single
threshold would cause is visible beside the one that does not flap.
</figcaption>
</figure>

## What a ping carries

The ping is not only liveness. Each one carries the sender's position, its
state, and its `rank`, and the leader answers with the names of the current
Backup and Reserve. That is why chapter 12's takeover needs no extra protocol:
every node already knows who the leader last named.

`rank` is the health signal in that payload - a composite meant to let a node
under pressure be passed over for leadership and ordered late among a
transaction's parties. Chapter 12 states its current status, and it is the
same here: the field ships frozen, the live computation is built behind two
configuration gates that default off, and until they are on, the roster's
decisions are made on position and state rather than on pressure. A reader
building a dashboard should read state and position, and treat `rank` as
reserved.

## Unconfirmed, and the operator's part

A node that presents itself is not thereby a member. Its join lands in module
**J** and the node is Unconfirmed: it is not in the roster, it does not vote,
it is not counted, and it waits for an operator to approve it. Approval writes
the row in N and the key in K.

This is the one place in Part 1 where the design deliberately requires a human
in the loop, and the reason is the Jepsen finding below it. A packaged image
had the minimum cluster size set to the full node count on every node, which
meant each half of a split could consider itself seeded and whole. The lesson
generalises past that one setting: anything that lets a node assert its own
membership lets an image, a clone or a mis-copied configuration assert it too.
So cluster facts are cluster-wide rows, and a new node's arrival is an
operator's decision rather than a default's.

| Finding | What happened | Severity | What closed it |
|---|---|---|---|
| 46 | a node led on two votes of five, because a host with unresolved state was left out of the majority count | severe | an unresolved host counts in the denominator |
| 11 | a packaged image set the minimum cluster size to the node count on every node, so each half of a split could seed a majority | warning | the setting is a cluster fact in the configuration, not an image default |
| 24 | a Spare never caught up, because the gap pull skipped nodes not marked up | severe | gaps are pulled whatever the node's own state |
| 8 | the `all` level left a restarting node out of its parties, which is a lost write under sequential consistency | severe | at `all`, every node in the roster counts |

## Where the argument fails

**The write-side count is behind the design.** Everything above about who a
write waits for is honest about this and it is worth stating once more as a
limitation rather than a footnote: today a Spare that is still copying is
counted as up by the party count. The consequence is latency, not a lost
write - the write waits on a node that will apply it eventually - but a
reader measuring a cluster during a join will see it.

**An operator is required to admit a node.** That is a deliberate choice, and
it is still a cost: there is no autoscaling story here, and a cluster cannot
grow itself in response to load. Part 5 says what the operator actually does;
it does not make the step disappear.

**The thresholds are a lag budget, not a wall clock.** "Within half the
budget" is measured in the leader's closed subterms, so a cluster with very
few writes and a cluster with very many do not mean the same thing by the same
threshold. That is the right unit for correctness and the wrong unit for a
pager, and the monitoring chapters have to convert.

**`rank` is not a live number.** Said in chapter 12 and repeated here because
this is the chapter whose title claims it: membership decisions today do not
take node pressure into account at all.

## What follows

The denominator is now a list, the parties are a count against it, and
chapter 14 can finally walk a single write from the trigger to the commit with
every participant named - and account for where each microsecond goes,
including the checkin that chapter 12 charged and this chapter explained the
counting of.

## Examples

One needs a cluster and is **illustrative**; two are **simulations** that ran,
with their output in their `README.md`. `ex/README.md` defines the classes.

- `ex/p1/13-roster-rows/` - the roster through five states, with every node
  asked the same question at each one, and **the second state is the example**:
  one node stopped, and the answer is that nothing changes. The other four are
  there to give that one something to be compared against. A non-event is
  exactly the thing that has to be checked, because every system that gets this
  wrong gets it wrong by doing something sensible-looking here - retiring the
  node that stopped answering, and shrinking the denominator while it does.
  Only one transition in the whole walk moves who may elect, and it is the
  operator's approval. The query file answers two of the chapter's four
  questions from configuration rows and prints the live status raw for the
  other two, which is the chapter's division rather than a gap in the file.
- `ex/p1/13-minority-cannot-elect/` - chapter 12's example proved that at most
  one side of a cut can hold a majority *as long as every side counts the same
  denominator*. This one is about the denominator, and it enumerates every way
  the chapter names of getting it wrong. Finding 46 over every two-way cut
  against every set of undetermined nodes: **265 of 930 sides lead on fewer
  votes than a majority needs**, against a rule that cannot do it once, and the
  smallest case needs only two containers not yet up. No two sides can lead at
  the same instant, which is not a consolation - the 65 cases with a majority
  on the other side end as two leaders separated in time, and an example
  looking only for simultaneous leaders would have reported zero. Then
  `min_cluster_size`, which is the one number in the chapter that is not a
  majority: at a floor of 2 on a roster of 5, **ten of the fifteen cuts let
  each half come up believing it is the cluster**.
- `ex/p1/13-spare-promotion/` - the flapping claim with its number. For a node
  sitting exactly at the line, one threshold gives **2,612 transitions and two
  give 184**, and each transition moves the set of parties a write is counted
  against. Then the price, because the width is not free: at the shipped half,
  that node spends 89.6% of its time as a Spare, so half is a choice on a curve
  rather than a derivation. The third part is the sharper one. Promotion
  decided on a node's own report of its gap is safe while it can see at least
  half of that gap and fails below - 2,378 of 3,074 promotions past the whole
  budget at 40% - and the fraction a node can see is not a tunable, it is
  whatever happened to be missing. The cluster script beside it stalls a node's
  apply with a held lock, which makes it *behind* rather than *outside*.

## Sources

- `yt-cluster/health.md` - node states and the Spare state machine, the two
  thresholds and the hysteresis between them, the age measured from the
  leader's closed-subterm ring, the pause grant and `force`, the ping payload
  and the Backup/Reserve answer, the party count as it stands and the designed
  replacement, and the configuration gates around live rank. Cited at
  mechanism level.
- `yt-cluster/combined-config.md` - the lettered configuration modules, module
  N's row format, the leader-only write rule, module J for pending joins and
  module K for approved keys, and retirement as a deleted row.
- `yt-cluster/ytserv/membership.md` - the electorate as the self-reported
  Follower set, the cold start's wait and its split-vote case, the rule that
  one term has one leader and where a candidate's term number comes from, and
  the unresolved-host rule that keeps a member in every majority.
- `yt-cluster/az.md` - the audit of what reads `min_cluster_size`: the
  cold-start election, a refused pause, a zone split, single-node mode, and
  not the write path.
- `yt-cluster-lite/tests/jepsen/` summary of findings - 46, 11, 24 and 8 with their
  severities and fixes. Public, and fixed before publication.
- `yt-cluster/rmc/` - the membership-change notes behind the designed party
  count, cited only for the fact that it is specified and unwritten.

<!-- nav -->
*[&larr; 1.12 No single entry point: RAFT, terms, subterms](12-no-single-entry-point-raft-terms-subterms.md) &middot; [up: Part 1](00-part.md) &middot; [1.14 The write path, statement by statement &rarr;](14-the-write-path-statement-by-statement.md)*
<!-- /nav -->
