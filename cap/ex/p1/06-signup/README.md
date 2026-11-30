# 06-signup - five rows, one decision

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL. No cluster.

**Chapter:** 1.06, *Transactions are not about money*
**Supports:** the first row of the chapter's table - a sign-up is "the account
row, the profile, the default settings, the audit entry and the welcome job, one
decision or none" - by making the alternative a visible state rather than an
argument.

## What it shows

The same sign-up written twice, with the same failure injected in the same
place: between the third and fourth statement.

**As one transaction.** The failure rolls everything back. Afterwards the
database holds nothing about this user, which is a correct and recoverable
state: the sign-up can be retried, and the user's second attempt behaves exactly
like a first one.

**As five statements.** The failure leaves three rows behind: an account, a
profile and settings, with no audit entry and no welcome job. Afterwards the
user cannot sign up again - the e-mail is taken - and cannot sign in either,
because the part of the flow that would have let them never ran. The support
ticket for this state says "I can't log in and it says my e-mail is already
registered", and every statement in the sequence succeeded.

The example then counts what is left in each case, and prints the one question
that matters: **which of these two states can an application recover from
without a human?**

## How to run it

```sh
psql -f atomic.sql          # one transaction, failure between 3 and 4
psql -f piecewise.sql       # five statements, same failure
psql -f leftovers.sql       # what each one left behind
```

The failure is injected deliberately, with a statement that raises. That is
honest: a real failure here is a crashed process or a lost connection, and the
only difference is that this one is repeatable.

## What to look for

- **Three rows, not zero and not five.** The piecewise run's leftovers are the
  chapter's point. A partial sign-up is worse than no sign-up, because it blocks
  the retry that would fix it.
- **The welcome job is the row that matters least and hurts most.** It is a queue
  entry; its absence means nothing sends the verification mail, so the account
  exists and can never be used. Chapter 10 is about what happens when that queue
  lives outside the database.
- **Neither run needed money.** Nothing in this transaction is an amount, and the
  invariant it protects - one e-mail, one usable account - is the chapter's
  claim 3.

## Source

The five-row sign-up is the chapter's own example. Everything here is standard
PostgreSQL transaction semantics; the failure injection is `raise exception` in a
`do` block, which is documented engine behaviour and not a product feature.
