# 10-dual-write-window - every crash point, enumerated

**Class: Simulated** - a self-contained program, no database, run on the
authoring machine, and the output below is its real output.
**Requires:** Python 3 and nothing else.

**Chapter:** 1.10, *Not in the application*
**Supports:** §The dual write, and its absolute claim - "There is no sequence of
two independent commits with the property that either both happen or neither
does."

## What it shows

An absolute claim is the kind you can test exhaustively rather than sample. Five
strategies for writing one business change to two stores, and for each one the
process is killed at **every step boundary in turn**, including not at all.
There is no randomness here: if a strategy survives every crash point, it
survives.

Two dicts stand for a database and a search index. A commit is atomic within its
own store, and nothing is atomic across the two. That is the only property the
claim is about.

## The output

```
a-then-b   (2 steps)
  crash after            database index    at crash   recovered  database saw       note
  nothing                unpaid   unpaid   consistent consistent (nothing)
  commit_db              paid     unpaid   SPLIT      SPLIT      paid               no durable record of the intent
  all of it              paid     paid     consistent consistent paid

b-then-a   (2 steps)
  crash after            database index    at crash   recovered  database saw       note
  nothing                unpaid   unpaid   consistent consistent (nothing)
  commit_ix              unpaid   paid     SPLIT      SPLIT      (nothing)          no durable record of the intent
  all of it              paid     paid     consistent consistent paid

a-then-b-retry   (3 steps)
  crash after            database index    at crash   recovered  database saw       note
  nothing                unpaid   unpaid   consistent consistent (nothing)
  commit_db              paid     unpaid   SPLIT      SPLIT      paid               no durable record of the intent
  fail_ix                paid     unpaid   SPLIT      SPLIT      paid               no durable record of the intent
  all of it              paid     paid     consistent consistent paid

a-then-undo   (3 steps)
  crash after            database index    at crash   recovered  database saw       note
  nothing                unpaid   unpaid   consistent consistent (nothing)
  commit_db              paid     unpaid   SPLIT      SPLIT      paid               no durable record of the intent
  fail_ix                paid     unpaid   SPLIT      SPLIT      paid               no durable record of the intent
  all of it              unpaid   unpaid   consistent consistent paid -> unpaid

outbox   (2 steps)
  crash after            database index    at crash   recovered  database saw       note
  nothing                unpaid   unpaid   consistent consistent (nothing)
  commit_db_and_outbox   paid     unpaid   SPLIT      consistent paid               worker delivered the outbox row
  all of it              paid     paid     consistent consistent paid

the claim, checked
----------------------------------------------------------------------
strategy           crash points     left SPLIT  wrong state published
a-then-b                      3              1                      0
b-then-a                      3              1                      0
a-then-b-retry                4              2                      0
a-then-undo                   4              2                      1
outbox                        3              0                      0
```

## What to look for

- **No ordering helps.** `a-then-b` and `b-then-a` each leave one split.
  Reversing two independent commits moves *which* store is wrong - and `b-then-a`
  is arguably worse, because the index advertises a payment the database never
  recorded. It does not remove the point between them.
- **No retry helps, and it adds a crash point.** `a-then-b-retry` has four
  boundaries and leaves two splits. A retry closes the window where the second
  write *fails*. It cannot close the window where the *retrier* dies, because the
  only thing that knew a retry was owed was the process.
- **Compensation does not help, and it costs more.** `a-then-undo` still splits
  if the crash lands before the undo. And in the row where the undo *does* run,
  the `database saw` column reads `paid -> unpaid`: two commits, so the wrong
  state was real between them, and anything that read it acted on it. That is the
  chapter's "compensation is not rollback", and chapter 03 makes the same point
  from the observer's side. The `wrong state published` column counts it, and the
  outbox's count is zero.
- **The outbox's split is still there and it is recoverable.** At the moment of
  the crash the two stores disagree - the second line of the outbox block says
  `SPLIT`. What is different is the next column: a restarted worker finds a
  durable row saying the event is owed, and delivers it. Every other strategy has
  `no durable record of the intent`, which is the chapter's "invisible after the
  fact".
- **The outbox has one commit, and that is the whole reason.** The business
  change and the record that an event is owed are rows in the same database, so
  they cannot come apart. The chapter is precise about what this demonstrates: not
  that an application can carry the guarantee, but what carrying it requires.

## What it cannot show

- **It cannot prove the claim, only fail to refute it.** Five strategies are not
  all strategies. What the enumeration does establish is that the three fixes
  people reach for - reorder, retry, compensate - each leave at least one crash
  point split, and *why*: each adds a step without adding a commit.
- No real durability. A crash here is a loop that stops; a real one involves
  fsync, partial writes and a restart that may not be clean. Those make the
  window wider, not narrower.
- The outbox's `recovered` column assumes the worker runs. If it never runs the
  event is never delivered, which is lag, not a split - and the chapter lists that
  honestly among the outbox's four costs, along with the consumer's trailing view
  and the pruning job.
- It says nothing about the saga's third cost, which is the one the chapter
  thinks hurts most: the durable instances, scheduler, timeouts, operator view and
  migration path for in-flight instances. That is a subsystem, and no program this
  size can represent it.

## Source

§The dual write, §The saga and §The outbox are the chapter's own, and the claim
being tested is quoted from the first of them. The five strategies, the crash
enumeration and the consistent/split/recoverable classification are written for
the book.
