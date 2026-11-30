# 09-oversell - not whether, but how much

**Class: Simulated** - a self-contained program, no database, run on the
authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else.

**Chapter:** 1.09, *The bill for avoiding it*
**Supports:** §The oversell, and the chapter's framing that this is the chapter
about the bill rather than about the mechanism. *That* read-decide-write
oversells is chapter 03's subject and `../03-read-then-write/` shows it. What
this asks is the question a business asks: how big, what does it depend on, and
can anybody work out afterwards what the right number was.

## What it models, and what it does not

A dict stands for a row and a lock stands for the storage engine. A hundred
units of stock, four hundred buyers each wanting one, and three forms of the
same decision at six concurrency levels:

| Form | What it does |
|---|---|
| `read-decide-write` | read the quantity, decide outside the database, write the result |
| `predicated-update` | `SET qty = qty - 1 WHERE qty >= 1`, one atomic step |
| `check-constraint` | read-decide-write, plus a constraint that refuses `qty < 0` |

No database, no network. The percentages are this machine's thread scheduling;
the pattern is not.

## The output

```
stock: 100 units   demand: 400 buyers, one unit each   think: 200 us

form                clients    sold   refused   errors   qty left  oversold by
--------------------------------------------------------------------------------
read-decide-write         1     100       300        0          0            0
read-decide-write         2     200       200        0          0          100
read-decide-write         4     399         1        0          0          299
read-decide-write         8     400         0        0         49          300
read-decide-write        16     400         0        0         52          300
read-decide-write        32     400         0        0         65          300

predicated-update         1     100       300        0          0            0
predicated-update         2     100       300        0          0            0
predicated-update         4     100       300        0          0            0
predicated-update         8     100       300        0          0            0
predicated-update        16     100       300        0          0            0
predicated-update        32     100       300        0          0            0

check-constraint          1     100       300        0          0            0
check-constraint          2     200       200        0          0          100
check-constraint          4     398         2        0          1          298
check-constraint          8     400         0        0         51          300
check-constraint         16     400         0        0         69          300
check-constraint         32     400         0        0         66          300
```

## What to look for

- **At one client the broken form is perfect.** 100 sold, 300 refused, nothing
  oversold. This is the row every manual test produces, and it is why the defect
  ships. The chapter's §The acknowledged write that is gone makes the same point
  about a different failure, and `../09-zero-row-apply/` pins the threshold.
- **It grows with load.** 0 oversold at one client, 100 at two, 299 at four, and
  the whole stock by eight. The defect is not a constant tax on a workload; it is
  a function of how busy you are, so the worst damage lands on the best trading
  day.
- **`qty left` = 49 after selling four hundred units of a hundred.** This is the
  most alarming number in the table and it is not a rounding artefact. A late
  buyer read 50, decided, and wrote an **absolute value** over a row others had
  already driven to zero. Read-decide-write does not only lose decrements - it
  **resurrects stock**, and the row then invites the next 49 oversells on its own.
  The oversell ends when demand ends; the wrong counter does not. That is the
  fault that outlives the incident, and chapter 09's §Who tells you is about who
  finds it.
- **The `errors` column is zero everywhere, including under the constraint.**
  The check constraint never fires, because every value written to it is a legal
  absolute quantity. It stops `qty` going *negative* and it cannot stop the
  oversell. **A check constraint guards the row; it does not serialise the
  decision.** That distinction is chapter 07's, and this table is what it costs
  to miss it.
- **The three wrong leftovers - 49, 52, 65 - are three different answers to the
  same question.** Same stock, same demand. Nothing in the data says which
  buyers should not have been served, which is why the reconciliation the
  chapter's §The ledger describes cannot be automated: there is no record of
  what the right answer was.
- **The predicated form has nothing to report at any concurrency.** 100 sold,
  300 refused, zero left. The refusals *are* the mechanism: three hundred buyers
  were told no, which is the correct outcome and the one a program can be written
  against - the chapter's claim 12, and `../09-the-refusal/` is about handling it.

## What it cannot show

- No database and no cluster. The predicated form is correct here **by
  construction**, because the check is inside the write; that demonstrates the
  shape, not evidence about PostgreSQL. Chapter 07's isolation table is where the
  real guarantee is stated, and it is per-node.
- It cannot price the bill in money, which is what a business would want. It
  gives the unit count; the chapter's §The bill always arrives is the argument
  about what a unit costs.
- The resurrection effect depends on a buyer holding a stale value across other
  buyers' writes. In a cluster the same thing happens for a different reason -
  the deciding node computing against a smaller world, which is the chapter's
  severe finding - and the magnitude there is not this program's to estimate.
- One row, one product. A real oversell spreads across a catalogue, and the
  cross-row version is trigger two rather than trigger one.

## Source

The oversell as a shape, and the matching of each shape to the mechanism that
refuses it, are the chapter's §Five shapes and §Matched to the mechanism that
refuses it. The read-decide-write and predicated forms are the two code blocks
in chapter 08's §The far side. The three findings printed after the table -
growth with load, the resurrected counter, and the constraint not serialising -
are **derived** here from this program's output, not taken from the test record.
The program is written for the book.
