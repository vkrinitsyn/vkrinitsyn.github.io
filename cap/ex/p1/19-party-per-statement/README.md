# 19-party-per-statement - three checks, and the fourth one left empty

**Class: Simulated** - `enforce.py` is a self-contained enumeration, no
cluster, no database, run on the authoring machine, and the output below is its
real output. `party.sh` needs a cluster with a zone configured, was **not
run**, and shows no output.
**Requires:** Python 3 for `enforce.py`. `party.sh` needs three or more nodes,
at least one zone, `pgbench`, `IN_ZONE`, `OUT_ZONE` and `NODES` in the
environment, and two encoded levels from the operator tool in `CFG_HALF` and
`CFG_HALF_ZONED`.

**Chapter:** 1.19, *Virtual dynamic partitioning*
**Supports:** §The party, and three things it decides - "three enforcement
points rather than one is what makes the feature real instead of decorative" -
and §Where the argument fails, whose second paragraph is "there is deliberately
no check at the origin for placement".

## What it shows

The chapter makes two claims about where checks live and then moves on. Both
are claims about which site catches what, which an enumeration settles: five
ways a record can arrive somewhere it may not, four places a check could live,
every subset of them.

**Of the eight subsets of the three shipped sites, exactly one catches all five
cases** - and it is the one that shipped. Each of the three is necessary:
dropping any one of them lets a case through. `gate` alone catches two of five
for free; `apply` alone catches two of five and pays a round trip for both.
Neither is the feature.

**The two sentences the chapter spends on this become two rows of the table.**
"A rule checked only at the sender is a rule that a stale sender breaks" is the
*stale origin* case: the origin's own check passes, against the rule it last
received, and only the leader holds the current one. "A rule checked only at the
receiver is a rule that wastes a round trip to break" is the first two rows,
where the gate sees the problem before the fan-out and the apply would see it
after.

**The round trips are in the right place, checked rather than asserted.** The
shipped arrangement catches 5 of 5 and pays a round trip on 2 - and those 2 are
exactly the cases **no earlier site can see**: a zone that changed while the
statement was in flight, and a record redelivered after a shape change. Paying a
round trip to catch something no local check could have caught is not waste;
paying one to catch something the gate already knew would be. The file asserts
that property rather than printing it and hoping.

**And the empty fourth site splits into two questions, which is the finding.**
Adding an origin check changes neither the catch count nor the cost on these
five cases: every case an origin check can see, the gate also sees, and the gate
is free too. So what an origin check would buy is not a round trip in the
fan-out - it is the **latency to the error**, and a misrouted write costs one
trip to the leader to find out instead of failing locally and instantly. For
zone routing that is a trade between fast and slow. For shard placement it is a
trade between slow and **wrong**: two nodes, each with a ring the other has not
caught up to, each accepting a write for the same key because its own ring says
it owns it, is a row with two owners. The asymmetry has a reason - a node's zone
is a property *of that node*, and a key's owner is a property of a set the node
does not hold.

`party.sh` is the cluster side, and it **prices the party rather than printing
it**, because nothing in this book returns one. Four cells: a flat table and a
zoned one, each written from an in-zone node and an out-of-zone node. Three
succeed, one is refused by the gate, and the in-zone write to the zoned table
should be *cheaper* than the same write to the flat table - which is the
chapter's scaling claim in its smallest possible form.

## `enforce.py`, as run

```

============================================================================
1. five ways a record arrives where it may not
============================================================================

And which site can see each one AT ALL - a question about what each
site knows, not about what it is configured to do.

  write from a node the table is not routed to
      can be seen by: origin, gate
      the origin knows its own zone, so it could refuse locally; the gate
      refuses it at the leader

  stale origin: configuration changed, it has not heard
      can be seen by: gate
      the origin's own check passes - against the rule it last received.
      Only the leader holds the current one

  peer offered a slot it is not eligible for
      can be seen by: party
      candidate selection is the only site that chooses who is offered
      anything

  zone changed while the statement was in flight
      can be seen by: apply
      the party was right when it was drawn. The receiver is the only site
      that knows its own zone NOW

  record redelivered after a shape change
      can be seen by: apply
      a retry carries a record the leader no longer wants here, and the
      leader has already moved on

  Read the second and fourth rows together. The stale origin is why a
  sender-side check is not enough; the in-flight zone change is why a
  leader-side check is not enough. They are not the same failure and
  no single site sees both.

============================================================================
2. every subset of the three shipped sites
============================================================================

  checks at                   caught  missed   wasted verdict
  ------------------------------------------------------------------------
  nothing                          0       5        0 5 case(s) get through
  party                            1       4        0 4 case(s) get through
  gate                             2       3        0 3 case(s) get through
  party+gate                       3       2        0 2 case(s) get through
  apply                            2       3        2 3 case(s) get through
  party+apply                      3       2        2 2 case(s) get through
  gate+apply                       4       1        2 1 case(s) get through
  party+gate+apply                 5       0        2 complete

  Complete subsets: party+gate+apply

  One, and it is the one that shipped. Which is the chapter's claim
  about three enforcement points - with the arithmetic that makes it
  a claim rather than a preference:

  party only:
      MISSED   unrouted node          
      MISSED   stale origin           
      party    ineligible peer        
      MISSED   zone moved in flight   
      MISSED   redelivered record     

  gate only:
      gate     unrouted node          
      gate     stale origin           
      MISSED   ineligible peer        
      MISSED   zone moved in flight   
      MISSED   redelivered record     

  apply only:
      MISSED   unrouted node          
      MISSED   stale origin           
      MISSED   ineligible peer        
      apply    zone moved in flight   after a round trip
      apply    redelivered record     after a round trip

  `apply` alone catches two of five and wastes a round trip on both.
  `gate` alone catches two of five for free. Neither is the feature.

============================================================================
3. where the round trips go in the version that shipped
============================================================================

  case                     caught at cost
  --------------------------------------------------------
  unrouted node            gate     free
  stale origin             gate     free
  ineligible peer          party    free
  zone moved in flight     apply    after a round trip
  redelivered record       apply    after a round trip

  5 of 5 caught, 2 of them after a round trip.

  And the round trips are in the right place. The two cases that cost
  one are the two that NO EARLIER SITE CAN SEE - a zone that changed
  while the statement was in flight, and a record redelivered after a
  shape change. Paying a round trip to catch something no local check
  could have caught is not waste; paying one to catch something the
  gate already knew would be.

============================================================================
4. the fourth site, and why it is deliberately empty
============================================================================

The chapter: there is deliberately no check at the origin for
placement, because the origin knows its own identity but not the live
ring the leader maintains, and a ring the two disagree about is a row
with two owners.

So the origin is not one site, it is two questions:

  question         what the origin knows       check?
  --------------------------------------------------------------
  zone routing     its own zone, reliably      could - not authority
  shard placement  the ring as last received   NO

  What adding it would buy, on these five cases:
    caught 5 -> 5, wasted round trips 2 -> 2

  Nothing. Every case an origin check can see, the gate also
  sees, and the gate is free too - it is local to the leader,
  before the fan-out. The round trip an origin check would save
  is the one carrying the statement itself, which the write
  was going to pay anyway.

  So the saving is not a round trip in the fan-out; it is the
  LATENCY TO THE ERROR. A misrouted write currently costs one trip
  to the leader to find out, instead of failing locally and
  instantly. That is the trade the chapter calls right, and it is
  still a trade.

  And for placement the trade is not even between fast and slow, it
  is between slow and WRONG. Two nodes, each with a ring the other
  has not caught up to, each accepting a write for the same key
  because its own ring says it owns it:

    node A's ring says A owns key 42   -> accepts, writes locally
    node B's ring says B owns key 42   -> accepts, writes locally

  which is a row with two owners, and chapter 23 is what that costs
  to clean up. One authority for the ring and a round trip to ask it
  is the cheaper arrangement, and the asymmetry with zone routing is
  the reason: a node's zone is a property OF THAT NODE, and a key's
  owner is a property of a set the node does not hold.

============================================================================
5. what this cannot show
============================================================================

* The five cases are this file's list, assembled from what the
  chapter says each site does. There may be a sixth; a sixth that
  only the origin could see would change part 4's conclusion.
* `seen_by` is an argument about what each site KNOWS, and it is the
  load-bearing part of the model. If a receiver can in fact learn
  that a record was redelivered after a shape change - rather than
  only that it may not hold the row - then the apply site is doing
  more than this file credits it with.
* The costs are counted in round trips, not measured. A round trip
  on the chapter's own rig is about 1.46 ms by chapter 01's
  decomposition, and nothing here multiplies that out, because the
  frequency of each case is unknown and a rate times a cost is the
  only number that would mean anything.
* Nothing here is the product's code. It is an enumeration over a
  prose description of where three checks live.
* The two-owner scenario in part 4 is a mechanism, not a
  measurement. How often two nodes hold rings that disagree, and for
  how long, is not published anywhere in this book.

all assertions hold.
```

## How to run it

```sh
python3 enforce.py                 # no arguments, no dependencies

export IN_ZONE=host-a OUT_ZONE=host-b NODES="host-a host-b host-c"
export PGDATABASE=... PGUSER=...
export CFG_HALF=... CFG_HALF_ZONED=...
./party.sh
```

## What to look for

- **Part 2's one complete subset.** Eight rows, one `complete`. That is the
  difference between a design decision and a preference.
- **The necessity check, which is an assertion rather than a sentence.**
  Dropping any one of the three sites lets a case through, and the file fails
  if that stops being true.
- **Part 3's cost column.** Two round trips, both on cases no free site can
  see. The assertion at the foot of the file enforces exactly that: no case
  that a free site could have caught is allowed to cost a trip.
- **Part 4's two-line table.** Zone and placement are not one question, and the
  chapter's single sentence about the origin covers both. The second line is
  the one with a correctness argument behind it rather than a latency one.
- **In `party.sh`, that three of four cells succeed.** The refusal is the
  interesting cell and the three successes are what make it meaningful: the
  same statement, the same level, the same key.
- **That `party.sh` claims no SQL state for the gate's refusal.** The chapter
  gives none. If what comes back is a code
  `ex/p1/16-every-refusal/classify.py` does not know, that file is missing a
  row.
- **The two `pgbench` timings at the foot**, and the warning beside them: the
  ratio depends entirely on the two holder counts. A zone holding 2 of 3 nodes
  saves almost nothing; 2 of 50 saves most of the write.

## What it cannot show

- **The party itself is not observable.** Four outcomes consistent with the
  chapter's mechanism are also consistent with several others that would
  produce the same four. One call returning the last party a statement drew -
  table, holders, slots, acks - would settle it, and this book documents none.
  `ex/p1/19-denominator` names the same gap about the same mechanism.
- **The five cases are this file's list**, assembled from what the chapter says
  each site does. A sixth case that only the origin could see would change part
  4's conclusion, and the file says so.
- **`seen_by` is the load-bearing assumption.** It is an argument about what
  each site *knows*. If a receiver can in fact tell that a record was
  redelivered after a shape change - rather than only that it may not hold the
  row - the apply site is doing more than this file credits it with.
- **Costs are counted in round trips, not measured.** A round trip is about
  1.46 ms by chapter 01's decomposition, and nothing here multiplies it out,
  because the frequency of each case is unknown and only a rate times a cost
  would mean anything.
- **The third enforcement point cannot be provoked.** A record arriving at a
  node the table is not routed to needs the zone to change *while a statement
  is in flight*, which is a race `party.sh` cannot arrange.
- **The two-owner scenario is a mechanism, not a measurement.** How often two
  nodes hold rings that disagree, and for how long, is published nowhere in
  this book.

## Source

The three enforcement points with their two one-line justifications, the three
things the party decides, the absence of an origin check for placement and the
two-owner reasoning behind it are chapter 19's. The warning that three distinct
things in the codebase are called "shard" is the same chapter's. The scaling
claim a smaller party buys is chapter 15's and this chapter's §What this buys.
The hop's 1.46 ms is chapter 01's. The ring with one owner per key today is
chapter 21's. The five cases, the subset enumeration, the cost accounting and
the zone-versus-placement split in part 4 are this file's and are **derived**.
