# 19-min-across-tables - two rules that point opposite ways

**Class: Simulated** - `pair.py` is a self-contained enumeration, no cluster,
no database, run on the authoring machine, and the output below is its real
output. `mixed.sh` and the five `tx-*.sql` pgbench scripts need a cluster with
a zone, were **not run**, and show no output.
**Requires:** Python 3 for `pair.py`. `mixed.sh` needs three or more nodes with
at least one zone, `pgbench`, `NODE` in the environment, and three encoded
levels from the operator tool in `CFG_HALF`, `CFG_ONE_ZONED` and `CFG_ZERO`.

**Chapter:** 1.19, *Virtual dynamic partitioning*
**Supports:** §The party, and three things it decides - the two sentences about
a transaction over several tables taking the strongest level and the smallest
node set, and the sentence about the set being pinned at the first statement.

## What it shows

Two independent choices, so four combinations, and the chapter names the
failure of two of them in one sentence each. Both sentences are checkable.

**The shipped pair is the only correct one, and the margin is not close.**
Strongest level with the smallest node set is wrong on **0 of 4** transactions;
strongest with the largest node set on 2 of 4; either weakest rule on **4 of
4**. The rules point opposite ways because they answer different questions - a
level is a promise, so take the strongest; a denominator is a requirement, so
take the smallest.

**And the two failures are not the same kind of failure.** The maximum node set
sizes the request against nine holders while only the two nodes holding every
table in the transaction can answer, so it waits forever. The weakest level
commits immediately and the ledger row configured for a majority commit got an
origin-only one because a telemetry write shared its transaction. A hang is a
bad failure that reports itself. A silently weakened guarantee is a worse
failure that reports nothing, and it reports nothing for exactly as long as the
cluster stays healthy - which is the whole period during which the mistake is
cheap to fix. Chapter 16 arrives at the same place from the other end: the
Jepsen finding that closed the strongest-level rule is the first half of this
argument and the denominator is the second.

**Then part 4, which did not come out the way the chapter's wording points.**
Model a holder leaving the zone between the first statement and the prepare, and
**pinning is the version that cannot complete** - it asked for an
acknowledgement from a set that no longer has one to give - while the version
that recomputes survives, and survives by asking *nobody*, having been sized for
a majority of two a moment earlier. So pinning does not make the departure
harmless; it makes it **visible**. That is a better reason to pin than the one
the chapter gives, which is that two phases of a transaction should not disagree
about who is participating: the real argument is that one arrangement fails
where a caller finds out and the other returns success having delivered less
than it promised.

**And only two levels can be repriced by a departure at all** - `half` and
`all`, the two that ask for a fraction of the holders. Which is a second reason
for chapter 16's refusal of exactly those two on a placed table: a table whose
holder count moves is a table whose fractional levels move with it.

`mixed.sh` is the cluster side, and the useful thing about it is that **one of
the four rule combinations is observable without reading anything the cluster
does not publish**. A transaction over the nine-holder table at `half` and the
two-holder table needs 1 acknowledgement under the minimum node set and 4 under
the maximum, and only 2 nodes hold both tables. So the maximum rule asks four
nodes out of one available and waits forever - which makes the outcome the
result. **If the transaction commits, the minimum rule is in force**, and that
needs no instrumentation at all. Phase 3 then isolates the other rule by pairing
two tables with the *same* node set and different levels, so that only the level
rule can move the number.

## `pair.py`, as run

```

============================================================================
1. the three tables, and why their node sets differ
============================================================================

  table       level      holders   why
  ------------------------------------------------------------------------
  ledger      half             9   replicated everywhere, majority commit
  patients    nodes 1          2   routed to one jurisdiction's zone
  telemetry   nodes 0          9   everywhere, origin-only commit

  A 9-node cluster. `patients` is routed to a two-node zone, which
  is the intersection this chapter is about; the other two are flat.

============================================================================
2. four combinations of the two rules
============================================================================

  ledger + telemetry - writes ledger, telemetry
    level rule   set rule   level         asks  can get   outcome
    strongest    min        half             4        8   ok
    strongest    max        half             4        8   ok
    weakest      min        nodes 0          0        8   WEAKENED ledg
    weakest      max        nodes 0          0        8   WEAKENED ledg

  ledger + patients - writes ledger, patients
    level rule   set rule   level         asks  can get   outcome
    strongest    min        half             1        1   ok
    strongest    max        half             4        1   HANG
    weakest      min        nodes 1          0        1   WEAKENED ledg
    weakest      max        nodes 1          0        1   WEAKENED ledg

  patients + telemetry - writes patients, telemetry
    level rule   set rule   level         asks  can get   outcome
    strongest    min        nodes 1          0        1   ok
    strongest    max        nodes 1          0        1   ok
    weakest      min        nodes 0          0        1   WEAKENED pati
    weakest      max        nodes 0          0        1   WEAKENED pati

  all three - writes ledger, patients, telemetry
    level rule   set rule   level         asks  can get   outcome
    strongest    min        half             1        1   ok
    strongest    max        half             4        1   HANG
    weakest      min        nodes 0          0        1   WEAKENED ledg+pati
    weakest      max        nodes 0          0        1   WEAKENED ledg+pati

  The shipped rule is the first row of each block - strongest level,
  smallest node set - and it is the only one that is `ok` everywhere.

    strongest    min    0 of 4 transactions go wrong
    strongest    max    2 of 4 transactions go wrong
    weakest      min    4 of 4 transactions go wrong
    weakest      max    4 of 4 transactions go wrong

============================================================================
3. the two failures are not the same kind of failure
============================================================================

The chapter's two sentences, each with its own symptom:

  TAKE THE MAXIMUM NODE SET and the transaction cannot commit at all.
  The request is sized against a table with nine holders while the
  acknowledgements can only come from nodes holding every table in
  the transaction, which is two. It waits forever.

  TAKE THE WEAKEST LEVEL and a table silently loses the guarantee it
  was configured for. Nothing waits, nothing errors, and the ledger
  row that was configured for a majority commit got an origin-only
  one because a telemetry write was in the same transaction.

Which is why the rules point opposite ways, and the asymmetry is
about WHO FINDS OUT:

  wrong rule       symptom                who notices
  --------------------------------------------------------------------
  maximum node set the commit hangs       the caller, immediately
  weakest level    nothing at all         nobody, until a node is lost

  A hang is a bad failure that reports itself. A silently weakened
  guarantee is a worse failure that reports nothing, and it reports
  nothing for exactly as long as the cluster stays healthy - which is
  the whole period during which the mistake is cheap to fix.

  Chapter 16 reaches the same conclusion from the other end: it is
  the Jepsen finding that closed the strongest-level rule, and this
  is the second half of the same argument - a level is a promise, so
  take the strongest; a denominator is a requirement, so take the
  smallest.

============================================================================
4. pinned at the first statement, or recomputed
============================================================================

The chapter: the set is pinned at the first statement and travels
with the transaction, so the prepare asks for the number that
check-in sized the party to. Recomputing it later would let two
phases of one transaction disagree about who is participating.

Which is ex/p1/19-denominator's defect in a slower form, so model it
the same way: a node leaves the zone between the first statement and
the prepare.

  a transaction over ledger, patients
  `patients` holds 2 nodes at the first statement and 1 at the prepare

  The resolved level is half, the stronger of the two tables, and it is
  sized against the SMALLER holder count - which is 2 when the first
  statement runs and 1 by the time the prepare does.

                           sized at       asks  can get   outcome
  ------------------------------------------------------------------
  pinned at statement 1    2 holders         1        0   CANNOT COMPLETE
  recomputed at prepare    1 holder          0        0   commits

  Which is not where the chapter's wording points, and it is the
  finding: PINNING IS THE ONE THAT FAILS HERE. It asked for an
  acknowledgement from a set that no longer has one to give. The
  version that recomputes survives - and survives by asking NOBODY,
  having been sized for a majority of two a moment earlier.

  So pinning does not make the departure harmless. It makes it
  VISIBLE. The transaction that pinned fails somewhere a caller finds
  out; the one that recomputed returns success and has quietly
  delivered a weaker guarantee than its own first statement was sized
  for. That is part 3's asymmetry arriving through timing rather than
  through a rule, and it is a better reason to pin than the one the
  chapter gives - which is that two phases should not disagree.

  Now hold the departure fixed and vary the level, to see which levels
  can be repriced by it at all:

  level       at stmt 1 at prepare     pinned recomputed
  --------------------------------------------------------
  none                0          0     asks 0     asks 0
  nodes 0             0          0     asks 0     asks 0
  nodes 1             0          0     asks 0     asks 0
  half                1          0     asks 1     asks 0
  all                 1          0     asks 1     asks 0

  The levels where the two phases would disagree: half, all

  Two of the five, and they are the two that count holders. Which is
  the whole mechanism: a level asking for a FRACTION of the holders
  is a level a departure can reprice, and a level asking for a fixed
  number or for nothing is not. Chapter 16 refuses `half` and `all`
  on a placed table, and this is a second reason for that rule - a
  table whose holder count moves is a table whose fractional levels
  move with it.

  Recomputing UPWARD - a node joined, so more acknowledgements - is
  the direction this model does not reach, and it fails a third way:
  it hangs, because the extra holder is in the fan-out and not yet in
  the denominator. That is the chapter's union-versus-intersection
  paragraph: a node joining a table's placement receives records
  before it is counted on, and a prepare that counted it would wait
  for an acknowledgement the protocol does not expect it to send.

============================================================================
5. what this cannot show
============================================================================

* The three tables and their holder counts are an illustration
  chosen to make the arithmetic visible - nine nodes and a two-node
  zone, which are chapter 19's own numbers for the defect it
  describes. No schema anywhere was measured.
* The level arithmetic is this file's reading of chapter 16, as it
  is in ex/p1/19-denominator, and the same caveat applies: if a
  definition is wrong here it is wrong the same way in all four
  rule combinations.
* `WEAKENED` is detected by comparing each table's own level against
  the transaction's. That is the right test for the rule, and it is
  not a test of what the cluster would actually do with the weaker
  level - a write at `nodes0` is not a weaker version of a write at
  `half`, it is a different protocol, which chapter 16 insists on.
* Nothing is timed and nothing is observed. The transaction's
  resolved level and node set are not readable from SQL, which is
  the gap ex/p1/19-denominator and ex/p1/19-party-per-statement both
  name; mixed.sh here prices the pair instead.
* Part 4 models a holder leaving between two phases. How long that
  window is, and how often a zone changes inside it, is not
  published.
* And part 4s CANNOT COMPLETE is arithmetic, not observed behaviour.
  A prepare that cannot reach its acknowledgement count might hang,
  might time out, might refuse with one of the codes
  ex/p1/16-every-refusal lists - which of those happens is not
  published anywhere in this book. What the model establishes is
  only that the count cannot be met, which is the part the choice
  between pinning and recomputing turns on.

all assertions hold.
```

## How to run it

```sh
python3 pair.py                    # no arguments, no dependencies

export NODE=host-a                 # a node inside the zone
export PGDATABASE=... PGUSER=...
export CFG_HALF=... CFG_ONE_ZONED=... CFG_ZERO=...
./mixed.sh
```

## What to look for

- **Part 2's four counts.** `0 of 4`, `2 of 4`, `4 of 4`, `4 of 4`. The file
  asserts that the shipped pair is clean and that each of the other three is
  not, so it fails if that stops being true.
- **That `ledger + telemetry` is `ok` under both node set rules.** Both tables
  are everywhere, so the node set rule has nothing to choose between - which is
  what makes that pair the right one for `mixed.sh` phase 3.
- **Part 3's two-row table, which is the point of the chapter's two
  sentences.** Not which rule is wrong, but *who finds out*.
- **Part 4's two outcomes, in that order.** `CANNOT COMPLETE` on the pinned row
  and `commits` on the recomputed one. Read them before the prose, because the
  prose was wrong about them once already.
- **The level sweep's `asks 1` against `asks 0`.** Two levels out of five, and
  they are the two that count holders.
- **In `mixed.sh`, that phase 2 printing a line AT ALL is the result.** Not the
  number on it - the fact that there is one.
- **And then the number on it anyway.** The mixed transaction should cost near
  the `patients` baseline and not the `ledger` one, while phase 3's should cost
  near `ledger` and not `telemetry`. Two "should"s pointing opposite ways, which
  is the pair of rules in four numbers.
- **The warning beside the cheap third line.** A smaller acknowledgement count
  is fewer copies, not a discount. Chapter 21 is what that costs in durability
  and chapter 16 refuses `half` and `all` on a placed table for this reason.

## What it cannot show

- **The resolved level and node set are not readable from SQL.** Phase 2's
  commit is strong evidence about the node set rule, because under the maximum
  rule it could not commit at all; phase 3's timing is weaker evidence about the
  level rule, because a timing near the `ledger` baseline is consistent with the
  strongest-level rule and with several other things. `ex/p1/19-denominator` and
  `ex/p1/19-party-per-statement` name the same missing read surface about the
  same mechanism.
- **`WEAKENED` is detected by comparing each table's own level against the
  transaction's.** That is the right test for the *rule*, and it is not a test
  of what the cluster would do with the weaker level - a write at `nodes 0` is
  not a weaker version of a write at `half`, it is a different protocol, which
  chapter 16 insists on.
- **Part 4's `CANNOT COMPLETE` is arithmetic, not observed behaviour.** A
  prepare that cannot reach its acknowledgement count might hang, might time
  out, might refuse with one of the codes `ex/p1/16-every-refusal` lists, and
  which of those happens is published nowhere in this book. What the model
  settles is only that the count cannot be met - which is the part the choice
  between pinning and recomputing turns on.
- **The pinning race cannot be arranged from a shell script.** A holder leaving
  between the first statement and the prepare is a timing window `mixed.sh`
  cannot open, which is why part 4 is modelled rather than run.
- **The level arithmetic is this file's reading of chapter 16**, as it is in
  `ex/p1/19-denominator`, and the same caveat applies: a wrong definition here
  is wrong the same way in all four rule combinations, so the comparison between
  them survives even if the absolute counts do not.
- **The holder counts in `mixed.sh` are assumed, not read.** If the zone holds a
  majority of the cluster the two node sets are close enough that both rules
  commit and phase 2 proves nothing. Run `ex/p1/19-denominator` section 1 first
  and check that the zone is genuinely small.
- **Nothing here is the product's code.** It is an enumeration over two
  sentences of prose about how a transaction over several tables resolves.

## Source

The strongest-level rule, the smallest-node-set rule, their two one-sentence
failures and the pinning-at-the-first-statement sentence are chapter 19's. The
union-versus-intersection paragraph behind the upward-recompute case is the same
chapter's. The five commit levels and their acknowledgement counts are chapter
16's, as is the refusal of `half` and `all` on a placed table and the Jepsen
finding that closed the strongest-level rule. The per-table level choices for a
ledger, a patient record and a telemetry stream are chapter 17's. The ring with
one owner per key is chapter 21's. The four rule combinations, the who-finds-out
asymmetry, the pinning result in part 4 and the fractional-level observation
after it are this file's and are **derived**.
