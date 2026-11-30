# 06-prepared - a transaction with nobody holding it

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL with `max_prepared_transactions` above zero (it is
**0** by default, so this needs a configuration change and a restart), and two
sessions. No cluster.

**Chapter:** 1.06, *Transactions are not about money*
**Supports:** the chapter's statement that a durable point of no return is a
built mechanism, hard to build - and that four severe findings in this system
were failures of exactly that mechanism.

## What it shows

The shape the four Jepsen findings all turn on, on one machine, with nothing
distributed about it:

1. A transaction does its work and runs `PREPARE TRANSACTION 'gid'`. It is now
   durable, holding its locks, and **owned by nobody** - the session that
   prepared it is free and can disconnect.
2. The session disconnects. The transaction is still there, still holding row
   locks, surviving a restart of the server.
3. A *different* session inspects it: `pg_prepared_xacts` for the record, and
   `pg_locks` joined to it for what it is holding. A third session trying to
   touch the same row blocks, and `pg_blocking_pids` names the prepared
   transaction as the blocker - a lock with no live session behind it.
4. The other session resolves it **by name**, not by connection:
   `COMMIT PREPARED 'gid'`.

Step 3 is the one worth running twice. An operator looking at a blocked
application sees a lock held by nothing, and the only way to find the holder is
to know that prepared transactions exist.

## How to run it

```sh
# once, as an administrator:
#   ALTER SYSTEM SET max_prepared_transactions = 16;  then restart

psql -f prepare.sql        # prepares, then exits - the transaction remains
psql -f inspect.sql        # the record, the locks, and what is blocked
psql -f blocked.sql        # in another terminal: a writer that waits
psql -f resolve.sql        # commit it by name, and watch the writer unblock
psql -f cleanup.sql        # refuses to leave anything prepared behind
```

`cleanup.sql` exists because a forgotten prepared transaction is a
production incident waiting to happen: it holds locks forever and blocks vacuum.
The file lists anything left and resolves it, so the example cannot leave the
database in that state.

## What to look for

- **The transaction survives the disconnect.** That is the feature. Everything
  difficult about it follows from the same property.
- **`pg_locks` shows a lock whose `pid` is null.** There is no backend to
  terminate. `pg_terminate_backend` has nothing to aim at, which is why the
  resolution has to be by name.
- **It survives a restart.** Stop and start the server between `prepare.sql` and
  `inspect.sql` and the record is still there. This is what makes a prepared
  transaction a durable point of no return, and what makes a *forgotten* one so
  expensive.
- **The cluster's version of each failure.** Chapter 24 reports the family: the
  cluster's own record and the database's prepared-transaction list disagreeing
  and the code trusting the record; a catch-up deadlocking on a prepared
  transaction's lock whose outcome it was meant to deliver; party sessions
  holding row locks forever. Every one of them is this mechanism, with a network
  added.

## Source

`PREPARE TRANSACTION`, `pg_prepared_xacts`, `COMMIT PREPARED` and the lock
behaviour are documented PostgreSQL. The chapter's framing is its own. The four
severe findings are Jepsen findings 20, 22, 25 and 26, published by the project
and reported in chapters 06 and 24; chapter 24 also carries the
`max_prepared_transactions` ceiling and the apply pool sized from it.
