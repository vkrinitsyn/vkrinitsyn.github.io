---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "16"
order: 316
title: "Approvals as a flow"
permalink: /cap/3/16-approvals-as-a-flow/
---

# 16. Approvals as a flow

> Chapter 09 defined an approval scale and claimed no consumer for it. This
> chapter is the one consumer the sources have: a gate on a queue of `etcds`,
> the etcd v3 server YT Cluster embeds. A message put to a gated queue waits
> until enough different accounts approve it, each judged by its LABAC level on
> that queue, and then goes on as any message. The chapter takes the gate
> apart - the keys, the definition, the six levels, the vote nobody can cast
> against a request, the leader that decides, the release that can happen
> twice, the refusals that leave the vote as the only way in, and the state
> that goes when the message does. The gate ships in `etcds` 0.25.0 behind a
> build feature, and its tests pass in the crate's public CI; `ytserv` does
> not build it in, so inside YT Cluster all of it is **design**. Steps,
> branches, deadlines and BPMN belong to a flow, and the flow is design too.
> Nothing in it is measured. The reader should finish able
> to say what one approval of one message proves, who could have cast it, and
> what a process would add to it.

## What is built is one gate, and the cluster does not use it yet

The status comes first, because the chapter's title names a process and the
sources ship a gate.

- **Shipped in `etcds`.** `etcds` 0.25.0, dated 2026-11-22, carries approvals
  of a queue's messages behind the build feature `approvals`. It needs the
  feature `auth` - etcd's Auth API on `signon`'s accounts - and `signon` 1.1.0
  with its LABAC. The release notes state it, and the crate's own approval
  document describes it in full. The scale it reads is `signon` 1.1.0's,
  chapter 09's.
- **Tested in `etcds`.** The crate carries unit tests of the rules - the count
  by account, the veto and the override, recommendations and comments, a vote's
  value, the definition, the keys, the state - and three integration tests that
  drive a served node through an etcd v3 client against a scratch `signon`
  database, skipped without one. The crate's public CI runs them with the
  feature on and a database beside them, and in its run of 0.25.2, built
  against `signon` 1.2.0, all of them passed. The gate is **tested** in
  `etcds` standalone. The cluster's nightly builds `etcds` with its default
  features, without the gate.
- **Not in YT Cluster.** `ytserv` embeds `etcds` 0.25 for its leader, leases,
  locks and sequences, and builds it without `approvals`. The crate's account
  of its use inside YT says so and names what has to come first: etcd auth, and
  `signon`'s LABAC tables in the cluster's database. Section 12 has the list.
  Inside YT Cluster the gate is **design**.
- **Outside the cluster.** `rppd` has a build feature that turns the gate on
  in the `etcds` it embeds, so that a queue function takes a message once its
  approvals are in. The feature is in the packages of `rppd` 0.2.22 and later
  on crates.io, though no `rppd` release note names it: **shipped**, with no
  test of it read. A public demo in `yt-cluster-lite/tests` uses it: a requester's
  payment waits for two approvals, the people sign in through a mock identity
  provider, `signon`'s rules give their groups levels on the queue, and the
  second approval hands the payment to a Python function. The demo builds
  against `signon` 1.2, which crates.io lists as published, and is run by
  hand; this chapter cites no run of it.

So a reader can do nothing with this chapter in a running YT cluster. What a
reader can do is run `etcds` standalone with both features and drive it with
any etcd v3 client, which is what the crate's integration tests do.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-the-calls-by-hand/`.*

## A gated queue holds the message; the producer and the consumer do nothing new

A queue of `etcds` is a set of keys under `/q/` or `/queue/`, the two spellings
of the same thing: a producer puts a message on `/q/{queue}/p/{key}`, a
consumer watches a key of its own, and deleting a delivered message
acknowledges it. Part 4's chapter 07 takes the queue apart. This chapter needs
only one fact about it: the gate changes none of it.

A queue that has an approval definition is gated. The producer's put is the
same put, with the same permission - write on the queue's producer key. What
differs is where the message goes. It does not reach the queue's dispatcher.
It is held on the leader, as a record of the waiting message and the votes so
far, and no consumer is handed it. Votes are puts on a second key, the
message's state. When the approval that completes the count arrives, the leader
puts the message into the queue as the producer's own put, and from there it is
any message: one consumer, acknowledged by a delete, delivered at least once.

The crate's documentation opens with exactly that sequence. A producer puts a
payment on the queue `pay`; one account approves, and the answer is one of two;
a second account approves, and the message goes into the queue and on to its
consumer. A queue with no definition is untouched: its messages go straight to
a consumer, and the integration test checks that beside the gated case.

One difference from an ordinary queue runs the other way from what a reader
might expect. A message on an ordinary queue is kept in its dispatcher's
memory, as the crate's documentation states. A waiting message is a record of
the leader's, kept as section 8 says. So the gate holds a message more durably
than the queue it is waiting for. The hold and the release are **tested**;
the memory of an ordinary queue is **shipped**, and the comparison is
**derived** from the two descriptions.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-a-gated-queue-model/`.*

<figure>
<img src="/cap/img/p3-16-held-message.svg" alt="a producer's put on the queue's producer key, as on any queue, held on the leader as a record of the waiting message with its votes beside the definition's record, the state key written after the record and deciding nothing, two approvals put on the state key, and the release in order - into the queue as the producer's put, the record deleted, the state deleted - to a consumer that does nothing new and is delivered the message at least once">
<figcaption><b>Figure 3.16.1.</b>
A held message. The gate sits in front of the queue's dispatcher: the
producer's put and the consumer's delete are what they are on any queue, and
what changes is that the leader keeps the message until the count is
complete.
</figcaption>
</figure>

## The keys, and the one that decides nothing

Three key shapes carry the whole feature, one of them read three ways.

| key | who | what |
|---|---|---|
| `/approval/{queue}` | `root` | the definition: a put gates the queue, a delete opens it |
| `/q/{queue}/p/{key}` | a producer, as on any queue | a message; on a gated queue it waits |
| `/approval/{queue}/{key}`, read | anyone with read on that key | the waiting message's state |
| `/approval/{queue}/{key}`, put | an account, by its level | a vote; the value is the action |
| `/approval/{queue}/{key}`, delete | the producer, or `root` | the waiting message withdrawn |

None of them is where the decision lives. The leader keeps two kinds of system
record, the same machinery that carries leases, locks and sequences: one per
definition, and one per waiting message, holding the producer's key and value
and the votes. The state key is an ordinary replicated key that the leader
writes after the record. Any account allowed to read it may get it or watch it
and see each vote arrive. Nothing reads it to decide. The crate's guide for
people who change it puts the rule in five words: "it shows, it decides
nothing" (`etcd/agent.md`).

The state carries the message's value as well as the votes, so that the people
who decide see what they are deciding on. Who may see it is therefore the key's
ordinary read permission, chapter 10's key-range grants. **Shipped**; the
shapes of the keys and of the state are **tested** by the crate's unit tests.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-the-calls-by-hand/`.*

## The definition is two fields, and only root writes it

A queue's definition is one JSON value:

```json
{"need": 2, "alias": "queue"}
```

- **`need`** is how many different accounts approve before the message goes
  on: 1 or more.
- **`alias`** is the LABAC resource kind the queue is a resource of, `queue`
  unless the definition says otherwise. In `signon` the queue is the resource of
  that kind whose id is the queue's name. An access-control entry gives a group
  its level there, and an entry on `*` gives it on every queue of the kind -
  chapter 09's entry for every resource of a kind.

Only `root` may put or delete a definition; any other account is refused as
not permitted. A definition that does not read - a `need` of 0, an alias that
is not a plain name, a field the definition does not have, text that is not
JSON - is refused as an invalid argument. A delete is refused while a message
of the queue waits. Once none does, the delete opens the queue, and the next
message goes straight to a consumer. The server's own queues, the ones its
sequences run on, cannot be gated at all.

Giving a role the approve level on a queue is therefore two LABAC writes in
`signon`, as the documentation shows: the queue registered as a resource of
the kind, and an entry giving the group level 4 on it. Section 7 says why a
`signon` role can be that group. **Tested**: the integration test on
definitions and withdrawals makes each of these refusals, and every
integration test gives its levels by those two writes.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-the-calls-by-hand/`.*

## Six levels, from view to override

The scale is `signon`'s, not `etcds`'. Chapter 09 gave it; the gate gives each
level its effect.

| level | action | a vote's value | what it does |
|---|---|---|---|
| 1 | view | | none as a vote: reading the state is the key's read permission |
| 2 | comment | `comment` and the text | kept on the state |
| 3 | recommend | `recommend` | kept on the state; counts for nothing |
| 4 | approve | `approve` | counts once per account; the one that completes the count releases the message |
| 5 | veto | `veto` | blocks every approval and drops the ones collected |
| 6 | override | `override` | lifts a veto; the voting starts again |

A level gives its action and every one below it, as chapter 09's rule has it:
an account at 5 may veto, approve, recommend and comment. An account with no
level on the queue may do none of them, not even comment, and the integration
test checks exactly that. A kind may set its own levels for these actions, and
a subject's ceiling caps them, both as chapter 09 described for any action.

What the scale means is the caller's to say, and here the caller is the gate.
`signon` answers whether a subject may approve a resource; `etcds` decides what
an approval of a queue's message does. **Shipped** in `signon` 1.1.0 and
`etcds` 0.25.0. The effects of levels 2 to 6, and of no level, are **tested**
in the crate's integration test; a kind's own levels and the ceiling are not
exercised there.

*Example: `ex/p3/16-the-gates-own-tests/`.*

<figure>
<img src="/cap/img/p3-16-six-levels.svg" alt="a staircase of the approval scale on one queue - no level, view, comment, recommend, approve, veto, override - each step with its vote's value and effect, approve allowing, veto stopping and override undoing a stop, with notes that a level gives every action below it, that LABAC and not a key-range grant decides, and that no vote disapproves">
<figcaption><b>Figure 3.16.2.</b>
Six levels on one queue. Only 4 counts toward the release; stopping a
request takes 5 and reversing a stop takes 6, and nothing at 4 takes an
approval back.
</figcaption>
</figure>

## There is no vote that disapproves

The rule a reader is most likely to get wrong is that the scale has no
negative at the approve level.

- **An approval is never taken back.** The approvals are a set of accounts: the
  same account approving twice is counted once. There is no vote that
  withdraws one, and a value such as `disapprove` is refused as an invalid
  argument.
- **To approve is not to veto.** An account at level 4 that wants a request
  stopped can only withhold its approval. The message then waits - until it is
  approved, vetoed, or withdrawn.
- **A veto drops the voting.** It records the vetoing account and empties the
  set of approvals. While the veto stands, an approval is refused, and the
  refusal names the account that vetoed.
- **To veto is not to override.** An override lifts the veto, and the count
  starts again from zero: the approvals that were dropped stay dropped. An
  override of a message nobody vetoed is refused.
- **Recommendations and comments are kept** on the state and count for nothing,
  under a veto too.

So stopping a request takes a strictly higher level than allowing it, and
reversing a stop takes a higher one again. That is the design's statement, in
the crate's documentation and in the unit test of the veto and the override.
Each rule of this list is **tested**, by that unit test, the ones of the
count and of recommendations and comments, and the integration tests.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-a-gated-queue-model/`.*

## A vote needs no permission on the key - labac decides it

A vote is a put on the state key, but the key's permission is not what judges
it.

- **The account is the token's.** A vote is an account's, so authentication
  must be on: without it the gate refuses to count anything.
- **Its groups are two vocabularies at once.** They are the groups of its LABAC
  subject - made when it signs in through an identity provider, as chapter 10
  showed - and its `signon` roles. An account that only ever signed in to
  `etcds` has no subject and is judged by its roles. This is one of the two
  places chapter 10 found where the role half and the subject half of `signon`
  touch.
- **The level is LABAC's.** The gate asks `signon`'s evaluator whether those
  groups give the action on the queue, as a resource of the definition's kind.
  Key-range grants on `/approval/` play no part in a vote.
- **The account is read fresh.** The leader reads the account from `signon` at
  each vote, not from the per-node cache that `etcds`' other auth checks keep
  for 5 seconds. The subject itself is what the last mapping made, which
  chapter 10 said changes at a sign-in or a SCIM change.

The other two puts keep their ordinary permissions: putting a message needs
write on the queue's producer key, and withdrawing one is its producer's or
`root`'s. In the integration test an account with an approve level and no
producer grant is refused when it tries to put a message. **Shipped**; groups
from roles, a vote with no key-range grant and that refusal are **tested** in
the integration tests, and a LABAC subject's groups and the fresh read are
not exercised there.

*Example: `ex/p3/16-the-gates-own-tests/`.*

## One node decides, and the votes outlive it

Approvals are a leader's decision, like leases and locks in `etcds` 0.25.0.

- **A put on another node is sent on.** A definition, a message or a vote put
  on any node goes to the leader with the caller's own token, so the account is
  judged where the records are. The third integration test puts the
  definition, the message and one vote through the follower of two nodes, the
  other vote through the leader, and receives the released message at a
  consumer on the leader.
- **The records are the leader's.** The definition and the waiting message with
  its votes are system records, written before the call is answered, on a
  majority of the nodes or in a durable store an embedder gives. A new leader
  takes the records over under a ballot of its own, the mechanism the 0.25.0
  release notes describe for every leader decision. So a change of leader loses
  no vote.
- **One at a time.** On the leader, each vote, message put and definition reads
  its record, changes it and writes it, one after another.
- **Which node.** Standalone, the leader is the lowest node id among the nodes
  a node writes to, unless the embedder names one. Inside YT, where leases and
  locks are adopted, `ytserv` names its own elected leader, so the gate would
  follow it; that is **derived**, since the gate itself is not adopted.

The forwarding is **tested** by the third integration test. The takeover is
the system records' own, and no test of the gate changes the leader:
**shipped**.

*Examples: `ex/p3/16-the-gates-own-tests/`, `ex/p3/16-a-gated-queue-model/`.*

## A release is two writes, so the work can run twice

The release is ordered: the message goes into the queue first, as the
producer's own put on the leader, and the waiting record is deleted after it.
The state key goes last.

A leader lost between the first two writes can leave the message both in the
queue and still waiting, so it can be released again. That is at least once,
the contract the ungated queue already has, and the documentation says it in
those terms: the consumer's work is safe to run twice, as for any queue.

For an approval gate the consequence is sharper than for a plain queue,
because the work behind an approved message is usually the thing someone
wanted to control: a payment, a grant, a change. The consumer has to make it
idempotent, and the message key the producer chose is the natural key to make
it idempotent on. **Shipped**; the advice is **derived**.

*Example: `ex/p3/16-a-gated-queue-model/`.*

## No way into the queue but the vote, root included

What makes the gate a gate rather than a convention is the list of puts it
refuses, and none of them is open to `root`.

- **A transaction.** A transaction that writes a key of `/approval/` or into a
  gated queue is refused. A definition, a message and a vote are each a put of
  their own. The integration test refuses both a producer's message and
  `root`'s vote sent inside a transaction.
- **Another key of a gated queue.** A queue's registry and delivery keys are
  the server's. A client's put on one of them would be a message nobody
  approved, and it is refused.
- **A key of `/approval/` that names nothing.** A put there that is neither a
  definition nor a message's state is refused.
- **A range delete.** A delete over a range that reaches into `/approval/` is
  refused while the node holds anything of the approvals, so the states cannot
  be swept away from under their records.
- **A second message on the same key.** A message key waits once: a second put
  of the same key is refused until the first went on or was withdrawn.

One refusal answers a client that is merely wrong: a vote where nothing waits -
never put, already released, or withdrawn - is not found.

`root` keeps what the keys table gave it: the definitions, and the withdrawal of
any waiting message. It gets no vote by being `root`. Its vote is judged by its
LABAC level on the queue like anyone's, which is **derived** from the gate's
source; no test casts one alone. The refusals are **tested**: the integration
test on definitions and withdrawals is written around them.

*Example: `ex/p3/16-the-gates-own-tests/`.*

## The state lives while the message waits

The state a waiting message's key shows is the whole of what the gate knows of
it.

```json
{"queue": "pay", "need": 2, "by": "pat@example.com",
 "approved": ["ann@example.com"], "recommended": [],
 "comments": [{"by": "rae@example.com", "text": "matches the order"}],
 "vetoed_by": null, "value": "pay 100"}
```

The producer's account, the approvals, the recommendations, the comments with
their authors, the account whose veto stands, and the message. That is the
documentation's example, and the unit test of the state checks the same fields.

The state is deleted when the message goes into the queue, and when it is
withdrawn; the record behind it goes with it. The consumer receives the
message as the producer put it, with no approvals attached. A client that
watches the state key sees every vote as it is written, and what it keeps of
them is its own. The fields and the deletion on release and on withdrawal are
**tested**; the last two sentences are **derived** from the release order.

*Example: `ex/p3/16-the-gates-own-tests/`.*

A record that outlives the decision is in the design. The no-code design for
YT Cluster keeps a sign-off per approval or veto - the account, the time and a
hash of what was signed - in a table of the cluster's database, synced like
any other table. Nothing of it is built: **design**. What an audit record has
to answer, and which records YT Cluster keeps, is chapter 18's.

## What has to land before the cluster can use any of it

Adoption is a chain of security prerequisites, which is why it is in this
part. The crate's own account of YT lists them in order, and each one rests on
an earlier chapter.

1. **A peer token for the cluster.** With auth on, every call one node makes to
   another carries a secret all nodes share; without it, a header any client
   can send is all that marks a peer. The design takes the secret from the
   cluster's secret store, the same on every node, before any node turns auth
   on - chapter 05's store and its mirror under `/secret/`.
2. **`signon`'s tables in the cluster's database**, synced like any other
   table, so that a session signed in on one node is known on every node.
   `signon` writes a session's last-seen time at most once a minute, chapter
   06's reason, so a check is not a replicated write.
3. **`ytserv`'s own calls.** Its in-process membership calls to the embedded
   `etcds` carry no metadata; with auth on they are refused unless sent as a
   peer's, with the token.
4. **`rppd`**, which embeds `etcds` the same way inside the full build, takes
   the same settings from `ytserv`.
5. **Then the gate**: `signon`'s LABAC tables in the cluster's database, and
   `etcds` built with `approvals`.

Every step is **design**. Chapters 09 and 10 have what the LABAC tables hold
and how a subject is made; chapter 05 has the store the token would come from.

<figure>
<img src="/cap/img/p3-16-before-the-cluster.svg" alt="today ytserv embedding etcds for its leader, leases, locks and sequences without auth or approvals, then five design steps in order - a peer token from the secret store, signon's tables synced in the cluster's database, ytserv's own calls sent as a peer's, rppd taking the same settings, and then the gate with signon's LABAC tables and etcds built with approvals - each resting on an earlier chapter">
<figcaption><b>Figure 3.16.3.</b>
What lands before the cluster uses the gate. Four security prerequisites
come first, each an earlier chapter's mechanism; the gate is the last step,
and none of the five is built.
</figcaption>
</figure>

## A gate is not a process: what a flow adds

The gate is one gate per message: one count, one set of levels per queue, no
memory of a previous step and no clock. A process has the things the gate
lacks, and the no-code design for YT Cluster places each of them outside
`etcds`. All of it is **design**, with nothing built.

| a process has | the gate | the design |
|---|---|---|
| steps, in order | one message, one count | each step a gate of its own, on a queue named for the flow and the step; the order is the executor's |
| branches | none | a branch on the step's outcome, decided by the executor |
| deadlines and escalation | a message waits until approved or withdrawn | a timer on the step, run as a scheduled function of `rppd` |
| who may act at each step | the levels on one queue | the step's candidate groups written as LABAC entries at the approve level on that step's queue |
| how many must approve | `need` | the step's completion count written as `need` |

The executor that walks a flow's steps is designed to run in `rppd`, beside the
functions that would consume the released messages.

BPMN enters as an exchange format, not an engine. The design maps a subset: a
user task to an approval or form step, a service or script task to a script
step, an exclusive gateway to a branch taken once, a parallel gateway to all
branches, a sub-process to a sub-flow, a timer to a wait. A file from another
modelling tool comes in as a flow and a flow goes out as BPMN, and an element
outside the subset is refused by name. Nothing in any source read executes,
imports or exports BPMN. Part 5's chapter 11 owns the modelling, and Part 5's
chapters 07 and 08 the no-code base and its plan; this chapter owns the gate
that a modelled step would become.

In the usual vocabulary, a gate whose `need` is 2 is a four-eyes check on one
action, and the levels give separation of duties between those who may approve
and those who may stop. The vocabulary is background: no source of the project
cites a standard for either. It is also a different approval from chapter 04's
admission of a node, which is one signed row by a writer of the configuration
table, for the reasons chapter 01 gave.

<figure>
<img src="/cap/img/p3-16-gate-and-flow.svg" alt="a table of what a process has - steps in order, branches, deadlines and escalation, who may act at each step, how many must approve - against what the shipped gate has and where the no-code design puts each, with the executor in rppd and a BPMN subset mapped to steps, an element outside it refused by name">
<figcaption><b>Figure 3.16.4.</b>
A gate is not a process. The gate has one count and one set of levels per
queue; steps, branches and deadlines belong to a flow whose executor and
BPMN mapping are design.
</figcaption>
</figure>

## Where the argument fails

**The cluster does not run it.** Everything in this chapter is in a released
`etcds` and in no build of `ytserv`. The prerequisites of section 12 are
design, so a reader of YT Cluster has the mechanism and not the feature.

**The contract asks for an audit record.** The shipped gate keeps the state
while the message waits and deletes it when the message goes. The sign-off
record is design, and chapter 18 owns the audit.

**No reviewer at a screen.** The only shipped way to cast a vote is a put from
an etcd v3 client. No source read describes an inbox, a sign-off screen or a
resume form, and telling a reviewer that something waits is chapter 17's
subject.

**BPMN is a mapping on paper.** The subset and its translation are design; no
file, converter or executor exists in the sources.

**Waiting has no bound.** The documentation states that there is no limit on
how many messages wait, each being a system record, and a message waits until
it is approved or withdrawn. A deadline is the process's, and design.

**A veto carries no reason.** The veto's value is the word alone; a comment is
the only vote that carries text, and it is a separate vote.

**The evidence is the crate's.** The crate's tests pass in its public CI, on
one standalone node or two; no test of the gate changes the leader or signs an
account in through an identity provider; the public demo is run by hand, and
no run of it is cited; no YT Cluster suite drives the gate.

**Nothing is measured.** No source times a gated put, a vote's trip to the
leader, or what a waiting message costs, so the chapter carries no figure.

**Which actions deserve a gate is not argued.** No source says which
operations a deployment should put behind approvals, or how many approvals
each warrants. The choice is the deployment's, and the book leaves it there.

## What follows

Chapter 17 is who tells a reviewer there is something to decide: the channels,
the templates and their limits. Chapter 18 is the audit record this chapter
does not produce. Part 2's chapter 10 is the plan a reviewer reads before a
schema change, a different approval on different artifacts. Part 4's chapter
07 is the queue the gate sits in front of. Part 5's chapters 07 and 08 are the
no-code base and its plan, and its chapter 11 models approvals as a process;
the boundary is that this chapter owns the gate and that one owns the drawing.

## Examples

One is **verified**: the crate's own tests of the gate, as its public CI
logged them with the feature on and a database beside them, trimmed where
marked. One is **simulated**: a program run on the machine this book was
written on, and its real output. One is **illustrative**: the documented
calls, not run for the book, with no output. `ex/README.md` defines the
classes.

- `ex/p3/16-the-gates-own-tests/` - the eight unit tests of the rules and
  the three integration tests of a served node, in the run of `etcds`
  0.25.2 built against `signon` 1.2.0: a message held until two accounts
  approve, each level's effect and no level's, the veto and the override,
  a free queue untouched, every refusal of the definitions and the
  withdrawals with root's among them, and the votes of a follower decided
  on the leader. It marks what no test does: change the leader, sign an
  account in through an identity provider, or run inside YT Cluster.
- `ex/p3/16-a-gated-queue-model/` - a model with its own names of one
  gated queue: a definition of two, a message held and sent on to the
  leader, votes judged by a table of levels, a veto and an override, the
  leader changing between two votes with none lost, the release as three
  ordered writes, and a delivery that comes twice because a consumer stopped
  before acknowledging - paid twice by a consumer that pays on every
  delivery, once by one keyed on the message key.
- `ex/p3/16-the-calls-by-hand/` - the gate driven with `etcdctl` in the order
  of the crate's approval document: root's definition, the producer's
  ordinary grant and put, the state read, a comment, a recommendation, a
  veto, an override and the approvals that release the message, a
  withdrawal, and the definition's delete once nothing waits.

The sections on adoption inside YT Cluster and on what a flow adds have no
example: both are design, and nothing of either is built.

## Sources

Public, quotable with attribution:

- `etcd/approval.md` (the `etcds` repository, MIT): the gate, the keys, the
  definition, the scale and each vote's effect, the state and its deletion,
  one node deciding, at least once, the refusals, a message key waiting once,
  no limit on waiting messages.
- `etcd/agent.md`, sections Approvals, Auth, Leader, leases and locks, System
  records and sequences, In YT Cluster ("Leader, leases, locks and sequences -
  adopted", "Approvals - not adopted yet", "Auth - not adopted yet") and Known
  gaps: the system records, the state key that decides nothing, the account
  read on the leader at each vote, the release order, the groups from the
  subject and the roles, the prerequisites in YT.
- `etcd/release-notes/0.25.0.md` (2026-11-22): approvals behind `approvals`
  with `auth`, signon 1.1.0, the leader's records and its ballot.
- the crate's approval source, unit tests and integration tests (MIT): the
  refusals and their codes, the release order, one vote at a time, a root's
  vote judged by level; the tests run in the crate's `ci` workflow, run
  `46927785438`, job `test (--features approvals)`, read with
  `gh run view --log`.
- `yt-cluster-lite/tests` (PolyForm Noncommercial), the approvals demo: its scripts
  and its manifest, for the standalone path through `rppd` and the `signon`
  1.2 it builds against. Run by hand; no run cited.
- `rppd/rppd/Cargo.toml` (MIT): the build feature that turns the gate on;
  `rppd`'s release notes, which do not name it; crates.io's listing of
  `rppd`'s versions and their features, and of `signon`'s versions.

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: the approval
scale).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
approval scale; `signon/schema_labac.yaml`, the action table's description;
the no-code design in `ytcluster_ui`, for the status of the gate in YT, what
a process needs beyond it, the BPMN subset and the designed sign-off record.

<!-- nav -->
*[&larr; 3.15 Key rotation, revocation, recovery](15-key-rotation-revocation-recovery.md) &middot; [up: Part 3](00-part.md) &middot; [3.17 Notifications &rarr;](17-notifications.md)*
<!-- /nav -->
