# 03-alice-bob - two nodes, one counter, one refusal

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** a three-node lab with the cluster running, `psql` able to reach
two of the nodes, and the counter table configured to refuse conflicts (chapter
16's level with a count of two is enough; the script prints the effective rule
before it starts).

**Chapter:** 1.03, *Consistency, from the observer's side*
**Supports:** that agreement is needed only among the nodes inside the
transaction's own boundary - Alice, Bob, one counter - and that a refusal with a
message is the correct outcome.

## What it shows

The chapter's worked example, run for real and then run again a hundred times.

One counter at 100. Alice connects to node 1, Bob to node 2. Both are shown 100.
Both try to deduct 70. Exactly one succeeds; the other is refused, and the
counter is 30 rather than −40.

Then the same race is repeated with the two writes started at varying offsets -
simultaneously, a millisecond apart, ten milliseconds apart, and in the reverse
order - and after every round the invariant is asserted: **the counter is never
negative, and exactly one of the two deductions applied.** A hundred rounds of
that is not a proof, but a single violation would be a finding, and the script is
written so that a violation stops it loudly rather than appearing in a summary
line.

## How to run it

```sh
export NODE1=... NODE2=...
./race.sh            # one round, narrated
./race.sh 100        # a hundred rounds, asserted
```

## What to look for

- **Which error the loser gets.** Chapter 16 lists four refusals, and which one
  arrives tells you where the conflict was caught: `55409` for a row a concurrent
  write changed, `40001` for a collision the client may retry, `55000` for a row
  blocked because its copies disagree. The script prints the code rather than
  swallowing it, because the code is the message.
- **The counter after every round.** Never negative, never 100 (which would mean
  both were refused and the race never happened), and exactly one deduction
  applied.
- **Only two nodes did any agreeing.** The third node holds a copy and takes no
  part in the decision. That is the chapter's claim 11 in its smallest form: the
  boundary of the transaction, not the size of the cluster, sets how wide
  agreement has to be.

## What this example cannot show

It cannot prove the absence of an interleaving that breaks the invariant. A
hundred rounds on one lab is evidence, not a result. The project's own answer to
that question is the fault-injection suite judged by a checker, which chapter 09
reports: fifty-one findings, every one fixed and retested. An example in a book
is the wrong instrument for that claim, and this one does not pretend otherwise.

## Source

The worked example is the chapter's, in §The arbiter is the first commit. The
refusal codes are chapter 16's list. The repeat-with-offsets procedure is
written for the book, and is a reduced form of what the repository's
many-to-many suite does with two clients zero to four hundred milliseconds
apart.
