# 04-ambiguous-error - the write that may or may not have happened

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** one plain PostgreSQL, two sessions, and the privilege to call
`pg_terminate_backend` (superuser or `pg_signal_backend`). No cluster.

**Chapter:** 1.04, *Availability is a service level, not a letter*
**Supports:** the failure the whole chapter is built on - a write whose answer
never arrives - and the difference between a schema that refuses the resubmission
and one that accepts it.

## What it shows

A payment is written, and the connection is killed *after the commit* and before
the answer gets back. The client sees a broken connection, which is
indistinguishable from "it never happened". The user, seeing an error, submits
again.

It is demonstrated twice on the same data:

**Round 1, no unique key on the business identity.** The resubmission is
accepted. There are now two payments for one intent, the ledger is wrong by one
payment, and nothing in the database or the application logged anything unusual:
each statement succeeded, and the second one was supposed to succeed.

**Round 2, with the business identity declared unique.** The resubmission is
refused - `23505`, a unique violation - and the application can tell the user
"this already went through" instead of taking the money twice. The arbiter is
the schema, not the client's memory of what it sent.

The point is not that uniqueness is clever. It is that the ambiguous failure
**cannot be resolved by the client at all**, and the only place that can resolve
it is the constraint. Chapter 07 makes that an argument; this example makes it a
transcript.

## How to run it

Two terminals against the same database:

```sh
psql -f setup.sql                # table without the key, and one intent

# terminal 1                     # terminal 2
psql -f pay.sql                  # while it waits:
                                 psql -f kill.sql     # kills terminal 1
psql -f resubmit.sql             # the user tries again
psql -f count.sql                # round 1: two payments for one intent

psql -f setup-unique.sql         # the same, with the key declared
# repeat the three steps         # round 2: the resubmission is refused 23505
psql -f count.sql
```

`pay.sql` commits and then waits inside the same session, so the kill lands in
the window the chapter describes: after the commit, before the answer. `kill.sql`
finds that session by its `application_name` rather than by a pid typed in by
hand.

## What to look for

- **Round 1 raises no error on the resubmission.** Two successful statements, one
  wrong ledger. This is the shape of failure that no dashboard shows.
- **The error code in round 2 is `23505`**, the engine's own unique violation -
  not something the extension or the application invented. The refusal is the
  correct outcome, and chapter 03 argues that it must reach the person who
  decided.
- **The intent identifier is the business's, not the database's.** It is the
  payment request's own id - an idempotency key by another name. The example's
  whole difference is whether that identity is declared to the engine or kept in
  the application's head.

## Source

The ambiguous failure is the chapter's §An error with a button on it. The
termination technique and `23505` are documented PostgreSQL behaviour. The
cluster's own version of this story - where a duplicate insert committed although
every party member had refused it - is Jepsen finding 1, reported in chapter 09.
