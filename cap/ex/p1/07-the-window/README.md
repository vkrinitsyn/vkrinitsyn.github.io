# 07-the-window - the gap between a check and an act, counted

**Class: Simulated** - a self-contained program, no database, run on the
authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else. No PostgreSQL, no cluster.

**Chapter:** 1.07, *The schema is not a suggestion*
**Supports:** the chapter's claim that the check-then-act window "cannot be
closed by making the check faster, or by retrying, or by checking again after
the insert" - and the sentence that the application's version "has a window,
and the constraint does not."

## What it models, and what it does not

A list stands for a table. A `threading.Lock` stands for the storage engine's
own serialisation point. Two threads race to sign up the same e-mail address, a
thousand times per cell, at three different gaps between the check and the act.

It models the **window**, not PostgreSQL. The percentages are a property of this
program on this machine. Nothing here should be quoted as a database figure.

The simulation is also deliberately **kinder than reality** in three ways, and
each one matters to the reading:

1. withdrawing a row is instant and cannot fail;
2. every read is perfectly fresh - there is no replication and no snapshot;
3. nothing crashes except where a strategy asks it to.

Relax any one of those and the strategies that look correct below stop being
correct. That is the argument, so it is stated before the numbers rather than
after.

## The output

```
rounds per cell: 1000   racers per round: 2
the crash draw is seeded, the thread interleaving is not, so the
percentages move by a point or two between runs. The pattern of
which cells are wrong does not move.

strategy            gap  duplicate  zero rows    one row  attempts
------------------------------------------------------------------
naive               0 us     92.40%      0.00%      7.60%      2000
naive              50 us    100.00%      0.00%      0.00%      2000
naive             500 us    100.00%      0.00%      0.00%      2000

recheck             0 us      0.00%      0.00%    100.00%      2000
recheck            50 us      0.00%      0.00%    100.00%      2000
recheck           500 us      0.00%      0.00%    100.00%      2000

recheck-gap         0 us      0.00%     95.90%      4.10%      2000
recheck-gap        50 us      0.00%    100.00%      0.00%      2000
recheck-gap       500 us      0.00%    100.00%      0.00%      2000

retry               0 us      0.00%      0.00%    100.00%      2969
retry              50 us      0.00%      0.00%    100.00%      2999
retry             500 us      0.00%      0.00%    100.00%      3000

retry-crash         0 us      1.70%      0.00%     98.30%      2959
retry-crash        50 us      1.20%      0.00%     98.80%      2988
retry-crash       500 us      0.90%      0.00%     99.10%      2991

guarded             0 us      0.00%      0.00%    100.00%      2000
guarded            50 us      0.00%      0.00%    100.00%      2000
guarded           500 us      0.00%      0.00%    100.00%      2000
```

The program then states the three claims against those rows:

```
1. A FASTER CHECK DOES NOT CLOSE IT.
   naive duplicated 1000 of 1000 rounds at a 500 us gap,
   and 924 of 1000 with NO gap at all - the window is not the sleep,
   it is the fact that the check and the act are two steps.

2. CHECKING AGAIN AFTER THE INSERT DOES NOT CLOSE IT.
   recheck     left 0 duplicated, 0 with no account at all.
   recheck-gap left 0 duplicated, 2959 with no account at all.
   Same strategy. The only difference is whether the recheck's own
   read and the withdrawal it decides on are allowed to come
   apart. The repair for check-then-act is check-then-act, so it
   inherits the defect - and trades a duplicate account for no
   account, which is the worse of the two to find in a support
   queue. recheck looks correct here only because this machine
   happens to run its read and its delete without interruption.

3. RETRYING DOES NOT CLOSE IT.
   retry       left 0 duplicated, 0 empty, using 8968 attempts for
               3000 rounds of work.
   retry-crash left 38 duplicated after 602 racer(s) died between
               the insert and the clean-up.
   Retry reaches the right count here only because this program
   withdraws instantly, reads a perfectly fresh value and does not
   fail. Remove the last of those three and the duplicate is
   permanent: nothing is left running that knows it owes a delete.

THE CONSTRAINT
   guarded left 0 duplicated and 0 empty over 3000 rounds.
   2967 write(s) were refused by the store itself. That refusal is
   the whole mechanism, and handling it is the whole cost.
   It is also the only column above with nothing to tune.
```

## What to look for

- **`naive` at a zero gap still duplicates nine rounds in ten.** There is no
  sleep in that cell at all. The window is not a delay to be optimised away; it
  is the fact that the check and the act are two separate steps, and the chapter
  says exactly that.
- **`recheck` and `recheck-gap` are the same strategy.** The repair for
  check-then-act is itself a check-then-act, one level down, and so it inherits
  the defect. The only difference between the two rows is whether the recheck's
  read and its withdrawal are allowed to come apart - on this machine they
  usually are not, which is luck, not design. Against a database they are two
  round trips and never indivisible.
- **`recheck-gap` fails *worse*.** Not a duplicate account: **no account**. Both
  racers saw two rows, both withdrew their own, and the customer who signed up
  twice now has nothing. A duplicate is a support ticket; a vanished sign-up is a
  customer who thinks the product is broken.
- **`retry` is correct and expensive.** 8968 attempts for 3000 rounds of work -
  three attempts for every two rounds. That is the bounded retry of chapter 04
  spending real latency, and `ex/p1/04-retry/` prices it.
- **`retry-crash` is the honest cell.** One racer in ten dies between its insert
  and its clean-up, and roughly one round in a hundred keeps a **permanent**
  duplicate. Nothing is left running that knows it owes a delete. Every
  application-side rule has this cell; most have never counted it.
- **`guarded` has no cell to tune.** A constraint cannot be made 99.3% correct
  by a faster machine or a better retry, because it is not a race that was won.

## What it cannot show

- Nothing here is PostgreSQL. A real unique index does more than this lock does:
  it survives a crash, it covers writers this program knows nothing about, and
  it is visible in the schema. Those three are the chapter's actual argument and
  this program cannot demonstrate any of them.
- The `guarded` column is correct **by construction** - the check is inside the
  write. That makes it a demonstration of the shape, not evidence about a
  database. The evidence that a cluster can get this wrong is Jepsen finding 1,
  quoted in the chapter: every party member refused the insert and the write
  committed anyway, because the refusal had no path to the decision.
- The gaps are microseconds. A cluster's gap is a round trip - 0.75 ms measured
  on rig A in chapter 01 - so the `naive` rows understate the real window by
  three orders of magnitude.

## Source

The schedule is the textbook check-then-act race, written out in the chapter's
own §The window, named. The three claims it tests are quoted from that section.
The crash variant is the sixth row of the chapter's constraint table - "the
deactivation and the activation are two statements, and a crash lands between
them" - applied to the clean-up instead. The program is written for the book.
