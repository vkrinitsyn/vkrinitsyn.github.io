# 03-read-then-write - the lost update, with no cluster involved

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** one plain PostgreSQL and two concurrent sessions. No cluster, no
extension, no replication.

**Chapter:** 1.03, *Consistency, from the observer's side*
**Supports:** that the read-decide-write form is already wrong on a single
machine, so a cluster is not what introduced the problem - it only widened it.

## What it shows

The same business rule - never let a balance go negative - written the two ways
the chapter contrasts, each run by two sessions at once against one row holding
100.

**Form A, read then decide then write.** Both sessions read 100. Both conclude
that 70 is affordable. Both write. The balance ends at −40, and no error was
raised anywhere: every statement succeeded, the application's check passed twice,
and the invariant is broken. This is a lost update in the textbook sense, and it
happens on one PostgreSQL with no cluster in sight.

**Form B, let the constraint decide.** The predicate rides along with the write.
One session updates one row; the other updates **zero** rows, which is the
refusal. The balance ends at 30. The application learns which session lost, and
from the row count rather than from an exception.

The chapter's point is the pair: the arbiter is the first commit, and the only
place a decision about a row can be made correctly is inside the write that
changes it.

## How to run it

Two terminals against the same database:

```sh
psql -f setup.sql                 # the row, at 100

# terminal 1                      # terminal 2
psql -f form-a-1.sql              psql -f form-a-2.sql
psql -f check.sql                 # balance is -40

psql -f setup.sql                 # reset
psql -f form-b-1.sql              psql -f form-b-2.sql
psql -f check.sql                 # balance is 30, one session was refused
```

Each `form-*` file stops and waits where the interleaving matters, with a
`\prompt`, so the two sessions can be stepped by hand in the order the chapter
describes. The order is printed in each file's header.

## What to look for

- **Form A raises no error.** That is the whole difficulty. A failure mode with no
  error attached cannot be found by looking at logs, and will not appear in any
  dashboard until the balance does.
- **Form B's refusal is a row count, not an exception.** `UPDATE ... WHERE
  balance >= 70` returning zero rows is the database saying "the premise you
  decided on has changed". Chapter 03's rule is that this must reach the person
  who decided, which is a routing decision in the application.
- **Neither form is about replication.** Running the same pair at the default
  isolation level on one instance reproduces it exactly. A cluster makes the
  window longer, not different.

## Source

Both forms are the chapter's own, in §The promise is the constraint. The
interleaving is the standard lost-update schedule, and the behaviour is plain
PostgreSQL's `READ COMMITTED` semantics for a predicated update - documented
engine behaviour, not a product feature.
