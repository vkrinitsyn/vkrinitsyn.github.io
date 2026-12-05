# 06-lost-update - isolation, bought and given away

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL and two sessions. No cluster.

**Chapter:** 1.06, *Transactions are not about money*
**Supports:** the chapter's claim that isolation is "the purchase most often
given away unnoticed, because its absence looks like a correct result".

## What it shows

One schedule - read, modify, write, in two sessions at once - run at four
settings, so the difference between them is a transcript rather than a table in
a manual:

| Setting | What happens |
|---|---|
| `READ COMMITTED` | both succeed, one update is lost, no error |
| `REPEATABLE READ` | the second session is refused, `40001` |
| `SERIALIZABLE` | the second session is refused, `40001` |
| `READ COMMITTED` + `FOR UPDATE` | the second session waits, then reads the new value and is correct |

The first row is the one worth staring at. Nothing failed. Both sessions
committed. The counter is wrong, and the only way to find out is to already know
what it should have been.

The fourth row is the one most applications actually want, and the one most
often missing: taking the row lock explicitly costs a wait and removes the
problem without touching the isolation level.

Note how this differs from `ex/p1/03-read-then-write/`: there, the fix was to
move the decision into the write and let the predicate refuse. Here the shape is
`read into the application, compute, write back`, which cannot always be
collapsed that way - and then isolation, or an explicit lock, is the purchase.

## How to run it

Two terminals against the same database:

```sh
psql -f setup.sql

# terminal 1                       # terminal 2
psql -v iso=rc  -f session.sql     psql -v iso=rc  -f session.sql
psql -f check.sql                  # lost update, no error

psql -f setup.sql
psql -v iso=rr  -f session.sql     psql -v iso=rr  -f session.sql
psql -f check.sql                  # one 40001, counter correct

# and the same for iso=ser and iso=lock
```

Each session stops at a `\prompt` after its read, so the interleaving is yours
to control; the file's header gives the order.

## What to look for

- **`40001` is a success, not a failure.** It means the database detected what
  the application could not and refused rather than guessing. Chapter 16 lists it
  among the four refusals an application must handle, and chapter 04's bounded
  retry is what handles it.
- **The wait in the fourth run.** It is measured in the time the other
  transaction takes, which in a cluster is the write path of chapter 14 - which
  is why "just take the lock" is a cheaper sentence on one machine than on three.
- **Nothing here is about the cluster.** All four behaviours are PostgreSQL's
  own. A cluster widens the window; it does not create it.

## Source

The schedule is the textbook lost update. The four behaviours are documented
PostgreSQL semantics for `READ COMMITTED`, `REPEATABLE READ`, `SERIALIZABLE` and
`SELECT ... FOR UPDATE`. What the cluster adds on top - cross-node write skew
standing, and G-single and G2 allowed by design - is chapter 15's, stated there
as a deliberate limit.
