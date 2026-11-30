# 06-no-reversing-entry - the side effect that leaves the database

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL and two sessions. The second session stands for the
external system, for the reason given below. No cluster.

**Chapter:** 1.06, *Transactions are not about money*
**Supports:** the chapter's point that a durable point of no return is a built
mechanism - and that the moment a side effect leaves the database, no rollback
reaches it.

## What it shows

One order, three ways of telling the outside world about it, and the same
rollback applied to all three.

**1. A transactional notification.** `pg_notify` inside the transaction. The
rollback takes it with it: no listener ever hears anything. Safe, and limited -
a listener that was not connected at that moment hears nothing either, ever.

**2. An outbox row.** A row in a table, written in the same transaction as the
order. The rollback takes it too, and a commit keeps both. A separate consumer
then marks it sent. Safe, durable, and the pattern chapter 10 examines as one of
the five substitutes an application writes when the rule leaves the database.

**3. A send that already happened.** The mail gateway was called before the
commit. This is modelled by a **second session** inserting into a `sent_mail`
table, and the modelling is the point: our transaction cannot roll back another
session's committed work, exactly as it cannot un-send an e-mail. After the
rollback there is no order and there is a sent notification telling a customer
about it.

The example ends by counting all three and asking the single question: after the
rollback, which of these three states would a user notice, and which would an
operator be able to fix?

## How to run it

Two terminals:

```sh
psql -f setup.sql

# terminal 1                            # terminal 2
psql -f rollback-after-send.sql
   ... stops at its prompt ...          psql -f external.sql    # "the gateway"
   ... release terminal 1 ...           # it rolls back
psql -f leftovers.sql
```

Then the clean comparison:

```sh
psql -f setup.sql
psql -f outbox-commit.sql      # the same order, committed, with its outbox row
psql -f consume-outbox.sql     # a consumer sends it and marks it sent
```

## What to look for

- **`pg_notify` is transactional and that is not enough.** It is delivered only
  to listeners connected at the time. A notification is not a durable record,
  and the chapter's distinction is between a side effect that is *rolled back*
  and one that is *reliable*.
- **The outbox's whole value is that it is a row.** It is covered by the same
  commit, the same replication and the same backup as the order. That is also
  exactly why chapter 10 argues that moving it out of the database - into a
  queue, with a dual write - loses the property it was chosen for.
- **The third case has no reversing entry.** The e-mail is sent. An apology is a
  new fact, not an undo. Everything an application can do here is compensation,
  and chapter 10's §Compensation is not rollback is the argument.

## Source

The three mechanisms are standard PostgreSQL (`pg_notify`, an ordinary table)
and standard practice (the outbox). The chapter's framing - a point of no return
is built, not assumed - is its own, and the four Jepsen findings it cites are
reported in chapters 06, 09 and 24. The second-session device for modelling an
external system is written for the book, and the README says what it stands for
so nobody mistakes it for an integration.
