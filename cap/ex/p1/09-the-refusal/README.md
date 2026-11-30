# 09-the-refusal - what good looks like

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL. `refusals.sql` needs one session; `claim.sql`
needs two. No cluster - and one of the six codes catalogued cannot be produced
without one, which the file says.

**Chapter:** 1.09, *The bill for avoiding it*
**Supports:** the chapter's conclusion - "**The correct outcome of a failure is
an error.** Not a wrong answer, which is the first three shapes, and not a wait
with no end, which is this one" - and claim 12, that a refusal with a message is
a correct outcome.

## What it shows

**`refusals.sql`** is the catalogue. Six SQLSTATEs, and for each one: what
raises it, what it means, whether a retry is the right response, and whether a
single PostgreSQL can produce it at all.

| Code | Name | Retry? | Local? |
|---|---|---|---|
| `23505` | `unique_violation` | no | yes |
| `23P01` | `exclusion_violation` | no | yes |
| `23514` | `check_violation` | no | yes |
| `40001` | `serialization_failure` | **yes** | yes |
| `40P01` | `deadlock_detected` | **yes** | yes |
| `55000` | `object_not_in_prerequisite_state` | no - a human must act | **no** |

Two of six are retryable. That split is the whole of the client contract, and
getting it wrong either way is a bug: a handler that retries `23505` loops until
it gives up, and one that reports `40001` to a user turns a transient conflict
into a support ticket.

**`claim.sql`** produces a real `40001` on one machine. Two `SERIALIZABLE`
transactions each claim "the first free seat" - a write-skew schedule, where each
reads a set, each writes based on it, and the two writes make each other's read
false. One session commits and one is refused.

`check.sql` then verifies that exactly one claim exists per seat, and says
plainly that the line reads *correct* because something refused, not because
there was no conflict.

## How to run it

```sh
psql -f refusals.sql            # the catalogue; read-only apart from a temp table

psql -f setup.sql
# terminal 1                            # terminal 2
psql -v who=alice -f claim.sql          psql -v who=bob -f claim.sql
psql -f check.sql
```

The file's header gives the order to release the two prompts.

## What to look for

- **`40001` is a success.** The database detected a conflict the application
  could not see and refused rather than guessing. Nothing was written and no seat
  was claimed twice. Chapter 16 lists it among the refusals an application must
  handle, and chapter 04's bounded retry is what handles it.
- **And it is not acceptable to the user who got it.** They asked for a seat
  that was free when they asked. "Correct" and "acceptable" are different
  properties, and the gap between them is exactly where the retry lives. The
  chapter asks for a SQLSTATE the caller can act on; the acting is the other half.
- **`claim.sql` does not implement the retry, and says why.** A retry must
  re-run the **read** as well as the write - picking the same seat again would be
  refused again - so it cannot be a loop around one statement, and `psql` has no
  loop. The handler belongs in the caller, and `../04-retry/retry.py` is one that
  was actually run: 20,000 requests, 137 applied on a retry, 0 applied more than
  once.
- **`23P01` arrives after a wait.** An exclusion constraint takes a lock, so the
  refusal comes once the conflicting transaction resolves - and would *not* have
  come if that transaction had rolled back. A refusal that depends on another
  transaction's outcome is still a refusal, and the timing matters to a client
  with a deadline.
- **`55000` is the one that needs the cluster, and it is the chapter's point in
  its purest form.** A diverged row with no majority available is blocked for
  good and reported with that code. The alternative to that code was a wait with
  no end. Chapter 23 is the repair path.
- **The fourth row of the handler contract is a timeout, which is not in the
  table.** A timeout is not a refusal: the outcome is *unknown*, not *no*. That
  is `../04-ambiguous-error/`, and it is why the operation needs an idempotency
  key rather than a retry policy.

## What it cannot show

- No output is included, because this was not run.
- **`55000` cannot be produced here**, and neither can the cluster forms of
  `40001` (a member holding a different row) or `40P01` (a deadlock across
  nodes). The catalogue marks them; it does not demonstrate them.
- It cannot show the failures the chapter pairs the refusals against - row locks
  held for good, a pull waiting for good, a client hung inside a statement holding
  the row the catch-up needed. Those are reported in the chapter from the
  published record, and what they have in common is that each fix replaced
  silence or a hang with a code.
- `claim.sql` produces write skew reliably only because the prompts force the
  interleaving. Without them, the two sessions may simply not overlap.

## Source

The six SQLSTATEs, their names and their meanings are documented PostgreSQL,
except `55000`'s use for a blocked diverged row, which is the project's and is
reported in chapters 07 and 23. The conclusion being supported, claim 12, and
the observation about the fix log - "again and again, the change is from silence
or a hang to a SQLSTATE the caller can act on" - are the chapter's own. The
write-skew seat schedule and the handler contract are written for the book; the
retry figures quoted are from `../04-retry/`, which was run.
