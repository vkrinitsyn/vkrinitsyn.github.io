# 13-roster-rows - a non-event, checked

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a cluster of three or more nodes of your own, one spare server
that can be presented as a fourth, `psql` able to reach each of them, and the
operator tool for the two steps that write the roster.

**Chapter:** 1.13, *Roster, membership, rank*
**Supports:** §Membership is a list, not a guess and §The roster as rows -
"A node is a member because there is a row saying so, and it stops being a
member when that row is deleted - never because it went quiet" - and the three
rules under it.

## What it shows

The roster through five states, with every node asked the same question at
each one:

| | State | What the chapter says happens to the roster |
|---|---|---|
| 1 | baseline | every member has a row |
| 2 | one node stopped | **nothing** |
| 3 | a new node presented, not approved | its uuid is in module J, in module N on nobody |
| 4 | the join approved | the row is written in N, the key in K, the majority number rises |
| 5 | the node retired | the row is deleted and it takes effect at once |

**State 2 is the example.** The other four are there to give it something to
be compared against. It is a non-event, and a non-event is the thing that has
to be checked, because every system that gets this wrong gets it wrong by
doing something sensible-looking here - retiring a node that stopped answering,
and shrinking the denominator while it does.

`roster.sql` answers two of the chapter's four questions from configuration
rows alone, and prints the live status raw for the other two. That division is
the chapter's point rather than a limitation of the file: *is this node a
member* and *may it vote* come out of module N; *can we reach it right now*
and *does a write wait for it* cannot.

## How to run it

```sh
export NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
./walk.sh
```

The script stops before each state and says what to do and what claim the next
snapshot is testing. It never writes the roster itself: only the leader writes
module N, and a member that wants to join or change its own row asks rather
than writes, so the two steps that do are left as named placeholders for the
operator tool. `roster.sql` and `digest.sql` are also worth running by hand on
a cluster nobody is changing.

## What to look for

- **State 2 should be boring, and boring is the result.** If any node's roster
  lost the row for the node you stopped, or its majority number fell, then
  membership is being inferred from reachability and the chapter is
  contradicted. That is the output worth keeping.
- **The digest is per node, so disagreement between nodes is one line.** Every
  node should print the same digest within a state. A node printing a different
  one holds a different denominator, which is precisely the condition
  `ex/p1/13-minority-cannot-elect` enumerates and
  `ex/p1/12-election-denominator` part 4 prices.
- **Only one transition in the walk changes who may elect**, and it is the
  approval between states 3 and 4. Stopping a node did not. Presenting a node
  did not. That is the shape the chapter argues for: the roster is declared,
  and declaring it is an operator's decision rather than a default's.
- **State 3 is what Unconfirmed means, with nothing left over.** A row in J and
  no row in N. Not a probationary member, not a member with a flag - absent
  from the list. `roster.sql` flags a uuid that appears in both, which should
  never happen and is worth a look if it does.
- **State 5 should reproduce state 1's digest exactly** if the node added and
  retired is the only difference. Retirement takes effect at once: no drain
  interval, no tombstone to expire. A digest that does not come back is
  something left behind.
- **"Am I in my own roster?"** is the cheapest useful question in the file, and
  it has nothing to do with reachability. `yt.node` comes from the
  configuration file of chapter 11; the roster is the cluster's list. A node
  serving a list it is not in is a misconfiguration no ping would report.
- **`rank` is in the status payload and is reserved.** The field ships frozen
  with its live computation behind two configuration gates that default off, so
  the roster's decisions are made on position and state. A dashboard built on
  this output should read those two and leave `rank` alone.

## What it cannot show

- No output is included: the authoring machine has no cluster, so nothing here
  was run for the book.
- **It does not parse the live status**, and so it does not answer two of the
  four questions by itself. Which field carries a node's state, its position
  and the leader's named Backup and Reserve depends on the build, and this book
  does not document the field names. The file prints the payload and says to
  map it by hand, which is honest and is also less useful than a query.
- **The two roster writes are placeholders.** Approval and retirement are the
  operator tool's, and the tool's flags are not invented here. So the walk is a
  procedure with two manual steps rather than a script that runs end to end.
- **It cannot show the join path's gating.** What makes a grant more than a
  formality - the node's key in module K, the approval that turns a key into
  eligibility, the signature on what a joining node sends - is the security
  part's subject. State 4 observes that approval happened, not what approval
  checked.
- It says nothing about a **cold start**, which is the other way in and is not
  a variation of this one: a cold start's members are promoted in the ping loop
  and never ask, so none of the J-then-N sequence applies to them. The floor
  that governs a cold start is `ex/p1/13-minority-cannot-elect` part 3.
- **The states are reached by a prompt, not by a measured condition.** A
  snapshot taken too soon after a change shows a transition in progress, which
  would read as disagreement between nodes and is not. Run the snapshot again
  before keeping it.
- Nothing here exercises the two thresholds or the Spare state;
  `ex/p1/13-spare-promotion` is those.

## Source

§Membership is a list, not a guess and §The roster as rows are the chapter's
own, including the `<uuid> = host:port[;mac;descr]` row shape, the rule that
only the leader writes module N, the rule that nobody is retired by the nodes
that cannot see them, retirement taking effect at once, module J as where an
Unconfirmed join waits, and approval writing N and K. `yt_info` answering in
the same row shape as the configuration table is the convention stated in
`ex/README.md`. The five states, the digest and the claims attached to each
snapshot are written for the book and are **derived** rather than measured.
