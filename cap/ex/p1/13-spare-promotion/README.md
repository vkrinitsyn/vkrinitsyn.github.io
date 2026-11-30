# 13-spare-promotion - two thresholds, and who holds the ruler

**Class: Simulated** - `hysteresis.py` is a self-contained program, no
cluster, run on the authoring machine, and the output below is its real
output. `on-a-cluster.sh` in this directory was **not run** and shows no
output at all.
**Requires:** Python 3 for the simulation. `on-a-cluster.sh` needs a cluster
of three or more nodes, a fourth server to add, and the operator tool.

**Chapter:** 1.13, *Roster, membership, rank*
**Supports:** §The two thresholds, and why they differ - "A single threshold
would flap: a node sitting exactly at the line would be promoted, demoted and
promoted again, and each transition changes the denominator a write is counted
against" - and the paragraph under it about where the measurement comes from.

## What it models, and what it does not

The chapter's claim about flapping is a claim with a number behind it, so the
program produces the number. The gap is a mean-reverting random walk, not a
real apply queue, so every figure is about the **shape of the rule** and not
about any cluster's behaviour.

## The output

**Part 1 - how much a single threshold flaps.** 20,000 ticks at each mean
gap, both rules asked the same question over the same series:

```
      mean gap          one threshold         two thresholds        ratio
                      (at the budget)         (half / whole)
   0.30 budget                     41                     25         1.6x
   0.50 budget                    377                    189         2.0x
   0.75 budget                   1525                    422         3.6x
   1.00 budget                   2612                    184        14.2x
   1.50 budget                    312                      2       156.0x
```

**Part 2 - what the width buys, and costs.** Demotion fixed at the whole
budget, promotion moved, for a node hovering exactly at the budget:

```
        promote at      transitions     ticks as Spare     share as Spare
       1.00 budget             2612               9774              48.9%
       0.90 budget             1506              11411              57.1%
       0.75 budget              732              14021              70.1%
       0.50 budget              184              17921              89.6% <- shipped
       0.25 budget               22              19651              98.3%
       0.10 budget                4              19931              99.7%
```

**Part 3 - who measures the gap.** Demotion stays the leader's in every row;
only the promotion decision changes hands:

```
    node can see         promotions    promoted while past     worst true gap
                                          the WHOLE budget      when promoted
            100%                161                      0               0.50
             80%                267                      0               0.62
             60%                544                      0               0.83
             40%               3074                   2378               1.25
             20%               3828                   3147               1.79
```

**Part 4** names what no threshold can supply: the two rules the state machine
needs in order for the thresholds to mean anything.

## What to look for

- **2,612 transitions against 184, for the node sitting at the line.** That is
  the chapter's sentence as a ratio of fourteen. The 1.50 row's 156x is the
  degenerate end and should not be read as the better result - two transitions
  there means the node simply stayed a Spare, which is the correct answer for a
  node half a budget beyond the limit.
- **Each of those transitions moves the set of parties a write is counted
  against.** A flapping node is not a noisy log line; it makes every table's
  write latency a function of something unrelated to the write. That is the
  cost the second threshold is buying off.
- **Part 2's right-hand column is the price, and it reads worse than it is.**
  This node hovers *exactly* at the whole budget, so a rule that keeps it out
  nine ticks in ten is answering correctly about a node that is, on average, at
  the limit. Read the two columns together: 89.6% out is what the fall from
  2,612 to 184 costs. Half is a choice on that curve and not a derivation, and
  the curve is what a reader needs in order to argue about the choice.
- **Part 3's third column is zero until the node can see less than half its own
  gap, and then it is thousands.** The arithmetic puts the line exactly there:
  promotion is at half the budget, so a node seeing at least half of its gap
  still reports above half when it is past the whole. The 60% row is safe, the
  40% row is not.
- **And the fraction a node can see is not a tunable.** It is whatever happened
  to be missing - the writes it has not received are the writes it cannot count.
  That is why the measurement is made by the leader, from its own ring of closed
  subterms, and why that is a property of *where the number comes from* rather
  than of how carefully anybody implements the comparison.
- **Part 4 is the part with no numbers and it is the one that decides whether
  the rest is true.** Jepsen finding 24 was a Spare that never caught up,
  because the routine that pulls missing writes skipped nodes not marked up -
  including the Spare doing the catching up. Without "gaps are pulled whatever
  the state", the promotion threshold is unreachable and part 1's simulation
  describes a node that never leaves.
- **The two assertions at the bottom of the file, not a printed claim.** A node
  that never exceeds the whole budget is never demoted; a node that never falls
  within half is never promoted. Both are checked rather than stated.

## What it cannot show

- **The gap is a random walk, so none of the counts is a prediction.** A real
  apply queue is driven by the write rate, the catch-up's throughput and
  whatever the node is competing with for I/O, and it does not hover
  symmetrically about a mean. The ratios are about the rule; the absolute
  numbers are about the walk.
- **What the lag budget actually is, in seconds or subterms, is not here** and
  is not something this book fixes. Everything above is a ratio to it, which is
  the only form in which the comparison is meaningful.
- Only one of the three ways into Spare is simulated - falling behind. Joining
  and an operator parking a node deliberately are not thresholds, so there is
  nothing for this model to say about them.
- **`on-a-cluster.sh` was not run.** It is the observation procedure with its
  claims attached, and its two roster-writing steps are the operator tool's and
  are left as prompts. Its phase 3 stalls a node's apply with a held
  `ACCESS EXCLUSIVE` lock - which makes the node *behind* rather than *outside*,
  the distinction chapter 11's pause deliberately goes the other way on and
  this one needs.
- It cannot show the **write-side count's known rough edge** doing damage. A
  Spare still copying is counted as up by today's code, so a write can wait for
  a node that cannot usefully answer yet; the fix is specified and is **design,
  no code written**. The cluster script says where that would show, and the
  simulation has no write path at all.
- Nothing here touches **rank**, which ships frozen behind two configuration
  gates that default off. Promotion and demotion in this model are decided on
  the gap, which is what the chapter says they are decided on today.

## Source

§The two thresholds, and why they differ is the chapter's own, including half
and whole as the two numbers, the leader measuring from its own ring of closed
subterms, the three ways into Spare and the single way out, the bounded block
on an unfinished table, and Jepsen finding 24. The walk, the sweeps, the
visibility model and every figure above are **derived** for the book - no
number here comes from the test record, and the lag budget's real value is not
one of them.
