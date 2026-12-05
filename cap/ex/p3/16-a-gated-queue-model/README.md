# 16-a-gated-queue-model - a held message, the votes by level, the release in order, the work done once

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server, no database and no network. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models two nodes, one leading, a queue `pay` whose
definition asks for two approvals, a table of levels per group in place of
`signon`'s LABAC, and a queue that delivers at least once. Its keys, nodes,
accounts and groups are its own; it does not use the server's key names. It
is evidence about the argument, not about `etcds`.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.16, *Approvals as a flow*
**Supports:** the sections *A gated queue holds the message; the producer and
the consumer do nothing new* - the put unchanged, the message held, no
consumer handed it, a queue with no definition untouched; *There is no vote
that disapproves* - approvals a set of accounts, no vote that takes one back,
a veto that drops them, an override that starts the count from none; *One
node decides, and the votes outlive it* - a put on the other node sent on to
the leader, and a change of leader between two votes that loses none; and *A
release is two writes, so the work can run twice* - the order of the
release, and the consumer that makes its work safe to run twice by keying it
on the message key.

## What it shows

1. **The definition.** An account other than root is refused; a `need` of 0
   is refused; root's definition gates the queue.
2. **The hold.** The producer's put, made on the follower, is sent on to the
   leader and held; nothing is handed to a consumer. A second put of the
   same key is refused while the first waits.
3. **The levels.** An account with no level cannot even comment; one at 3
   cannot approve but may recommend, which counts for nothing; one at 4
   approves, and approving twice counts once; `disapprove` is no vote.
4. **Veto and override.** A veto at 5 drops the approval collected; an
   approval under it is refused, naming the vetoing account; an override at
   6 lifts it, and the count starts from none.
5. **A new leader.** The leading node stops between two votes. The other
   leads, reads the records as they were, and the second approval completes
   the count there.
6. **The release.** Three writes, in order: the message into the queue as the
   producer's put, the waiting record deleted, the state key deleted. A vote
   afterwards finds nothing waiting.
7. **At least once.** A consumer takes the payment and stops before its
   acknowledgement, so the queue hands the payment to another. A consumer
   that pays on every delivery pays twice; one that records the message key
   with its work pays once.

## The run

```
$ python -I model.py
== root defines the queue pay: two approvals
   ann  put /def/pay = '{"need": 2}': refused - only root defines
   root put /def/pay = '{"need": 0}': refused - need is 1 or more
   root put /def/pay = '{"need": 2}': the queue is gated

== pat puts a payment; its state is shown, nothing reads it to decide
   pat  put /q/pay/p/k1 = 'pay 100' (sent on from n2 to n1): held on the leader, no consumer handed it
   pat  put /q/pay/p/k1 = 'pay 101': refused - this key already waits
   handed to a consumer: 0

== the votes, each judged by its account's level
   out  put /vote/pay/k1 = 'comment hello' (sent on from n2 to n1): refused - level 0, comment needs 2
   rae  put /vote/pay/k1 = 'approve' (sent on from n2 to n1): refused - level 3, approve needs 4
   rae  put /vote/pay/k1 = 'recommend' (sent on from n2 to n1): kept, counts for nothing
   ann  put /vote/pay/k1 = 'approve' (sent on from n2 to n1): 1 of 2
   ann  put /vote/pay/k1 = 'approve': 1 of 2
   ann  put /vote/pay/k1 = 'disapprove': refused - no such vote
   vic  put /vote/pay/k1 = 'veto': vetoed: the approvals dropped
   bob  put /vote/pay/k1 = 'approve': refused - vetoed by vic
   ovi  put /vote/pay/k1 = 'override': lifted: the count starts from none
   ann  put /vote/pay/k1 = 'approve': 1 of 2

== n1 stops; n2 leads and reads the records from the majority
   the state: approved ['ann'], vetoed_by None, recommended ['rae']
   bob  put /vote/pay/k1 = 'approve': 2 of 2: released
   the release, in order:
     1. into the queue: k1 = 'pay 100', as pat's put
     2. the waiting record deleted
     3. the state key deleted
   the state key left: False
   bob  put /vote/pay/k1 = 'approve': refused - nothing waits

== a free queue, no definition
   pat  put /q/ledger/p/k7 = 'note': no definition: straight to a consumer

== delivery at least once, to a consumer that pays on every delivery
   a takes k1: paid, stops before its ack
   b takes k1: paid, acked
   payments made: 2

== delivery at least once, to a consumer keyed on the message key
   a takes k1: paid, stops before its ack
   b takes k1: already done, acked
   payments made: 1
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **"handed to a consumer: 0"** after the producer's put. The gate is in
  front of the queue's dispatcher; the producer did nothing new.
- **"lifted: the count starts from none"** and then **"1 of 2"**. The
  approvals a veto dropped stay dropped.
- **"n2 leads"** between ann's approval and bob's. The vote is the
  leader's record, not the node's that took it.
- **"payments made: 2"** beside **"payments made: 1"**. At least once is the
  queue's contract; the message key is what makes the work safe to repeat.

## What it cannot show

- **That `etcds` behaves so.** The hold, the levels, the veto and override,
  the forwarding and the refusals are checked by the crate's own tests,
  which passed in its public CI with the feature on:
  `ex/p3/16-the-gates-own-tests/`. No test of the gate changes the leader,
  so the takeover is the system records' own, **shipped**.
- **LABAC.** A level here is a lookup in a table of the model's; in `etcds`
  it is `signon`'s evaluator on the queue as a resource of the definition's
  kind, with the account read on the leader at each vote.
- **Durability.** The model's records are one dictionary that both nodes
  see; the server writes them on a majority, or to an embedder's store,
  before it answers.
- **Why a delivery repeats.** The model stops a consumer before its
  acknowledgement, the ordinary case of at least once; it does not model
  any other.

## Source

`model.py` in this directory. The mechanism is the chapter's sections on the
held message, the levels, the leader and the release, and `etcds`'
`etcd/approval.md` (MIT).
