# 18-amend-rollback - the number that would decide a decision taken without one

**Class: Simulated** - `policy.py` is a self-contained program, no cluster, no
database, run on the authoring machine, and the output below is its real
output. `amend.sh` needs a cluster with a lease armed, was **not run**, and
shows no output.
**Requires:** Python 3 for `policy.py`. `amend.sh` needs two or more nodes, the
write origin **not** being the leader, and two encoded levels from the operator
tool in `CFG_LEASE` (the third consistency level) and `CFG_PLAIN`. Hosts come
from `NODES` in the environment.

**Chapter:** 1.18, *Speedup: local leader, node 0, cluster WAL, HPC*
**Supports:** §The lease, and what it refuses - "**A write outside the lease's
agreement**", the mutual exclusion, and the dated decision that it "ends in a
**rollback** and the caller retries outside the lease", taken over waiting or a
wound-wait ordering because those "would trade a rare case for a longer
critical path on every write".

## What it shows

The chapter records a design decision and its reasoning, and the reasoning is
of exactly the shape arithmetic settles: a rare case costing a lot against
every case costing a little is a comparison with a break-even. The break-even
is a single quantity - **p**, the share of leased transactions that write
outside their agreement - and nobody has measured it. So `policy.py` says what
p would have to be for the decision to be wrong, and then finds that the
heuristic's own entry condition is already a test on p.

**The decision is right for any p that deserves the word "rare", and stops
being right at about one transaction in a hundred.** Writing c for the
per-write ordering cost waiting would add and W for how long a wait lasts,
rollback and waiting are equal at `p = 3.03c / (23.07 - W)`. At a tenth of a
millisecond of ordering per write - cheap for anything globally ordered, and
less than a local check-in costs - rollback wins unless **1.5% to 13.2%** of
leased transactions amend. The useful half of that is the converse: the
chapter's sentence stops holding around 1%, which is not a rate anybody would
call obviously impossible.

**Wound-wait can be rejected without any measurement, which the chapter's
argument does not quite do.** It is not a third point on the same line: it
needs the same ordering as waiting, because that is what lets it compare ages,
and it resolves conflicts by aborting, which is what rollback already does. So
it pays the per-write cost that rollback avoids **and** the retry cost that
waiting avoids, and for it to win its ordering would have to be cheaper than
waiting's while its aborts were rarer than rollback's - from the same
mechanism. That is a cleaner reason than "a longer critical path", and it needs
nothing measured, which matters because the other two policies cannot be
separated without a measurement.

**There is a second break-even underneath, and it is the one an operator
faces.** Is the lease worth taking at all, given that it can end in a
rollback? A lease saves a measured 2.30 ms; a rollback costs a measured 23.07;
so the lease stops paying at **9.97%**. Two thresholds, not one - the policy
choice only matters in the band between them, roughly 1% to 10%. Below the
band, rollback is right and the lease pays; above it, no policy saves the
lease.

**And then the part the chapter does not say.** The heuristic grants a lease
after *ten check-ins in a row* for the same tables. Presented as a way of
noticing that a node is doing the same thing repeatedly - and it is also a test
on p. Model an application as a mix of transaction shapes where the locked-on
shape is a share f of traffic: then `p = 1 - f` and the condition that grants
the lease is `f^10`. Powers are steep. The lease stops paying at f = 0.900, and
at that f the heuristic fires 35% of the time; at f = 0.80 - this book's own
80/20 load profile, where the lease would be a clear net loss - it fires 10.7%.
So the default threshold of **10**, which the chapter admits has no sensitivity
study behind it, discriminates by a factor of 3.3 between a workload where the
lease pays and one where it does not. Not a proof that 10 is optimal; a
demonstration that it is not arbitrary. And since the chapter says the
thresholds are configurable, part 4 ends with the sensitivity study it says
does not exist, over the one threshold whose effect can be computed: longer
runs discriminate better and grant fewer leases, which is the trade the
threshold *is*.

**One thing cannot be measured at all, and it is worth being explicit about.**
The waiting policy was never built, so c has no value and the comparison is
permanently one-sided: the design's choice cannot be falsified by measurement,
only reasoned about. Which is, in the end, a compliment to it - the policy
chosen is the one whose cost falls entirely on a path nobody takes often, and
it was chosen without the measurement that would have justified it. Parts 3 and
4 are why that was still the right call.

## `policy.py`, as run

```

============================================================================
1. three policies, one break-even
============================================================================

A leased transaction that writes outside its agreement has to be
handled somehow, and the three candidates cost money in different
places.

  rollback     the transaction dies and retries outside the lease.
               Costs nothing on a write that stays inside the
               agreement; costs a whole retry on one that does not.
  wait         the transaction waits for the conflicting subterm.
               To be able to wait it has to be ORDERED, and ordering
               is work on every write - that is the chapter's
               'longer critical path on every write'.
  wound-wait   ordered as well, and additionally aborts the older
               transaction when that is the cheaper way out.

Write c for the per-write ordering cost that waiting adds, p for the
share of leased transactions that write outside their agreement, and
W for how long a wait lasts. Then, per transaction:

  rollback   20.77 + p x 23.07
  wait       20.77 + 3.03 x c + p x W

and they are equal when

  p = 3.03 x c / (23.07 - W)

Below that p, rollback is cheaper and the design's decision is
right. Above it, the decision is wrong. Two values of W bracket the
possibilities: one hop to the leader, and waiting out a whole
conflicting transaction.

  c, ms          W = one hop to the leader       W = a whole transaction
  ----------------------------------------------------------------------
  0.02                               0.29%                         2.63%
  0.05                               0.74%                         6.59%
  0.10                               1.47%                        13.17%
  0.20                               2.95%                        26.35%
  0.50                               7.37%                        65.87%
  1.00                              14.73%         never - rollback wins

  Read a cell as: rollback is the right choice unless more than this
  share of leased transactions writes outside its agreement.

  The cells are small. At a tenth of a millisecond of ordering per
  write - which is cheap for anything that has to be globally
  ordered, and is less than the 0.21 ms a local check-in costs
  - rollback wins unless 1.5% to 13.2% of leased transactions amend.

  So the chapter's sentence holds for any p that deserves the word
  'rare', and the useful part is the converse: it stops holding
  around one transaction in a hundred, which is NOT a rate anybody
  would call obviously impossible.

============================================================================
2. wound-wait pays both bills, which is a stronger argument
============================================================================

Wound-wait is not a third point on the same line. It needs the same
ordering as waiting - that is what lets it compare ages - and it
resolves conflicts by aborting, which is what rollback already does.
So:

  wound-wait = 20.77 + 3.03 x c' + p x (a wait OR an abort)

  with c' >= c, because comparing ages needs at least as much
  bookkeeping as being orderable at all.

It therefore pays the per-write cost that rollback avoids AND the
retry cost that waiting avoids. For it to win, its ordering would
have to be cheaper than waiting's and its aborts rarer than
rollback's at the same time, and it is the same mechanism that
produces both.

That is a cleaner reason to reject it than the chapter gives, and it
needs no measurement at all - which is worth saying, because the
other two policies cannot be separated without one.

============================================================================
3. a different question with a different answer: lease at all?
============================================================================

The break-even above is about which policy. There is a second
break-even underneath it, and it is the one an operator actually
faces: is a lease worth taking, given that it can end in a rollback?

  a lease saves, measured                    2.30 ms per transaction
  a rollback costs, measured                23.07 ms
  so the lease stops paying at p =           9.97%

  Two thresholds, and they are not the same number:

    1.5% to 13.2%      above this, WAITING would have been the better
                       policy
    10.0%              above this, the LEASE ITSELF is a net loss,
                       whatever the policy

  Which orders the two questions: the policy choice only matters in
  the band between them. Below the first, rollback is right and the
  lease pays. Above the second, no policy saves it. The chapter's
  decision is about a window of roughly 1% to 10% of leased
  transactions, and the decision inside that window is to prefer the
  rare expensive case - which is also the choice that leaves the
  common path untouched, and an unmeasured mechanism that does not
  touch the common path is the right kind of unmeasured mechanism.

============================================================================
4. and now the interesting part: the heuristic already filters p
============================================================================

The heuristic grants a lease after TEN check-ins in a row, inside a
two-second window, for the same tables. That is an entry condition,
and the chapter presents it as one - a way of noticing that a node
is doing the same thing repeatedly.

It is also a test on p, and nothing in the chapter says so.

Model an application as a mix of transaction shapes - chapter 17's
six, say - where the shape the heuristic has locked onto is a share f
of the traffic. Then, roughly:

  the next transaction writes outside the agreement   p = 1 - f
  ten in a row were the locked-on shape               f ** 10

So the condition that grants the lease is a 10-fold power of exactly
the quantity the lease's economics depend on. Powers are steep:

       f   p = 1-f    lease fires        lease pays?
  ------------------------------------------------------
    0.99        1%          90.4%                yes
    0.95        5%          59.9%                yes
    0.90       10%          34.9%                 NO
    0.85       15%          19.7%                 NO
    0.80       20%          10.7%                 NO
    0.70       30%           2.8%                 NO
    0.50       50%           0.1%                 NO

  The lease stops paying at f = 0.900, and at that f the heuristic
  fires 35.0% of the time it looks. At f = 0.80 - the book's own
  80/20 load profile, where the lease would be a clear net loss -
  it fires 10.7% of the time.

  So the default threshold of 10, which the chapter admits has no
  sensitivity study behind it, lands in a defensible place: it
  discriminates by a factor of 3.3 between a workload where the lease
  pays and one where it does not. Not a proof that 10 is optimal - a
  demonstration that it is not arbitrary.

  And since the chapter says the thresholds are configurable, here is
  the sensitivity study it says does not exist, over the one
  threshold whose effect can be computed:

  run length       fires at       fires at discrimination
                   f = 0.90       f = 0.80               
  --------------------------------------------------------
           3          73.0%          51.2%           1.4x
           5          59.1%          32.8%           1.8x
          10          35.0%          10.7%           3.3x
          15          20.7%           3.5%           5.9x
          20          12.2%           1.2%          10.6x
          30           4.3%           0.1%          34.6x

  Longer runs discriminate better and grant fewer leases, which is
  the trade the threshold IS. Ten sits where the discrimination is
  about 3.3x and the good workload still gets a lease a third of the
  time it is looked for. Twenty would be defensible too and would
  grant half as many.

============================================================================
5. what to measure, and the one thing that cannot be
============================================================================

p is directly countable on a running cluster, and it is one number:
amend-path rollbacks divided by leased transactions. Nothing in this
book reports it. amend.sh beside this file is the shape of the
experiment - provoke the amend path deliberately, and see the
rollback - but a rate needs a workload rather than a provocation.

c cannot be measured, and this is worth being explicit about: the
waiting policy was never built. So the comparison in part 1 is
permanently one-sided - the design's choice cannot be falsified by
measurement, only reasoned about. The break-even table is the
nearest thing to a check, and part 2's argument against wound-wait
is the only part of this that needs nothing at all.

Which is, in the end, a compliment to the decision: the policy that
was chosen is the one whose cost falls entirely on a path nobody
takes often, and it was chosen without the measurement that would
have justified it. Parts 3 and 4 are why that was still the right
call - the entry condition filters the workload the policy would
have hurt.

all assertions hold.
```

## How to run it

```sh
python3 policy.py                  # no arguments, no dependencies

export NODES="origin-host other-host"   # the origin must NOT be the leader
export PGDATABASE=... PGUSER=...
export CFG_LEASE=... CFG_PLAIN=...
./amend.sh
```

## What to look for

- **In `policy.py` part 1, that the break-even cells are small.** That is the
  chapter being right. The interesting number is where it stops being right.
- **Part 2 needs no data**, which is the only argument in this directory that
  does not. Everything else waits on a measurement nobody has taken.
- **The two thresholds in part 3 are different questions.** "Which policy" and
  "lease at all" get 1.5-13.2% and 10.0%, and conflating them would make the
  chapter's decision look either obvious or irrelevant depending on which one
  you picked.
- **Part 4's `f^10`.** The entry condition and the economics depend on the same
  quantity, which nothing in the chapter points out, and that coincidence is
  what makes the default threshold defensible.
- **In `amend.sh`, that it checks whether the origin is the leader before
  anything else.** A lease amortises a hop the leader does not make, so every
  phase would be meaningless on the leader.
- **Phase 1's twelve writes, not ten.** The window is two seconds and a client
  slower than its cluster can lose the run to its own latency. The script says
  what to conclude if the warm-up itself took longer than the window: nothing.
- **Phase 3 against phase 2 is a difference, not an absolute.** Two statements
  on one covered table, then one covered and one not. The amend is synchronous,
  so the second transaction pays for a call to the leader that the first did
  not.
- **That no SQL state is claimed for the amend path.** The chapter gives none.
  `VERBOSITY verbose` is on and the script says what to do with either answer:
  if it is `40001`, `ex/p1/16-every-refusal/classify.py` already handles it; if
  it is anything else, that file's table is missing a row, and finding that out
  is worth as much as the phase.

## What it cannot show

- **`policy.py` measures nothing.** It is arithmetic and one probability model
  over published figures. Every input is cited at the top of the file.
- **c has no value and cannot get one**, because the waiting policy was never
  built. The break-even table is parameterised in c for that reason rather than
  out of thoroughness.
- **p is not produced here and `amend.sh` cannot produce it either.** A
  provocation is not a frequency. Counting amend-path rollbacks over leased
  transactions on a real workload for a day would settle both break-evens, and
  it is one counter.
- **Part 4's shape model assumes consecutive transactions are independent**,
  which real workloads violate - bursts of one shape make the heuristic fire
  more often than `f^10`, in the direction that helps it. So the filter is at
  least as good as the model says, which is the safe direction for the
  argument and is still a model.
- **The 80/20 profile is this book's own illustration**, not a measurement of
  anyone's workload.
- **`amend.sh` cannot confirm a lease was granted**, so a phase 3 no slower
  than phase 2 has two explanations and the output separates neither. It is the
  same missing read surface `ex/p1/18-lease-refused` and
  `ex/p1/18-three-checkins` both name, and it is the one thing that would turn
  this directory into a measurement.
- **Phase 4 depends on a sleep.** It is a race rather than a synchronisation,
  and the script says that if both transactions commit, the timing missed and
  the phase proved nothing.
- **Nothing here measures what the lease is worth under contention**, which the
  chapter itself records as absent from the test estate.

## Source

The amend rule, the mutual exclusion, the rollback decision of 2026-10-16 and
the rejection of waiting and wound-wait are chapter 18's §The lease, and what
it refuses, from `yt-cluster/pre-checkin.md`. The ten-check-in run length, the
two-second window, the four tables and the lease's two levels are the same
section. The 20.77, 23.07 and 16.14 ms transaction costs and the 2,500 µs
remote check-in are chapter 18's §Three prices for one check-in. The 3.03 write
statements per transaction is `ex/p1/18-three-checkins/prices.py`'s estimate.
The 80/20 load profile is this book's own. `40001` and the handler structure
are `ex/p1/16-every-refusal`'s. The cost model, the two break-evens, the
wound-wait argument and the `f^10` filter are this file's and are **derived**.
