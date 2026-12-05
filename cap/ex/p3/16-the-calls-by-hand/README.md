# 16-the-calls-by-hand - the gate as an etcd v3 client drives it

**Class: Illustrative** - `calls.sh` in this directory is the documented
sequence of `etcds`' approval gate written as `etcdctl` calls. It was not run
for the book, and no output is shown. The keys, the definition and the vote
words are the ones `etcd/approval.md` gives; that the crate's own tests drive
the same calls through an etcd v3 client, and pass, is
`ex/p3/16-the-gates-own-tests/`.
**Requires:** one `etcds` node built with `--features approvals`, run
standalone with authentication on and `signon`'s database behind it, as the
crate's guide to running it standalone describes; `etcdctl` (etcd v3); in
`signon`, the queue registered as a LABAC resource of the kind `queue` and
four roles given levels 3 to 6 on it, and seven accounts, one of them `root`
and one holding the role `producers`. Each account's password is typed when
`etcdctl` asks; the script holds none.

**Chapter:** 3.16, *Approvals as a flow*
**Supports:** the sections *What is built is one gate, and the cluster does
not use it yet* - what a reader can do today: run `etcds` standalone with
both features and drive it with any etcd v3 client; *The keys, and the one
that decides nothing* - the definition's key, the producer's key and the
state's key read, voted on and deleted; and *The definition is two fields,
and only root writes it*.

## What it shows

1. **The definition**, put by root on `/approval/pay` as `{"need": 2}`, and
   read back.
2. **The producer's grant**: write on the queue's producer keys, the
   permission any producer of the queue has. No approver is given a key
   permission: a vote is judged by its LABAC level.
3. **A consumer** watching a key of its own, in a second terminal.
4. **The message**, put by the producer on `/q/pay/p/k1` as on any queue,
   and its state read on `/approval/pay/k1`.
5. **The votes**: a comment with its text, a recommendation, an approval, a
   veto, an override, and the two approvals that release the message to the
   consumer; the state then gone.
6. **A withdrawal**: a second message, deleted from its state key by its
   producer.
7. **The definition's delete**, once nothing waits.

## How to run it

```sh
export ETCDS=127.0.0.1:2379
export ROOT=root PAT=... RAE=... ANN=... BOB=... VIC=... OVI=...
sh calls.sh
```

## What to look for

- **No call is new to the producer or the consumer.** Steps 3 and 4 are
  what they would be on an ungated queue.
- **The state after step 4**: the producer's account, `need`, the message's
  value and no votes; after each vote, the vote in it.
- **Nothing after the second approval.** The state key is deleted when the
  message goes into the queue, and the consumer's watch shows the message.

## What it cannot show

- **Any result.** It was not run; the run of the crate's tests is the
  evidence, `ex/p3/16-the-gates-own-tests/`.
- **The refusals.** The script makes only calls that succeed; the refused
  ones - a transaction, a second message on a waiting key, a vote with no
  level - are the crate's test of definitions and withdrawals.
- **The LABAC writes.** The queue's registration and the levels are made in
  `signon`, as its documentation shows; the script assumes them.
- **YT Cluster.** `ytserv` builds `etcds` without the feature, so none of
  this runs inside the cluster.

## Source

`etcd/approval.md` (the `etcds` repository, MIT): the keys, the definition,
the vote words and the state's deletion; `etcd/agent.md` for the queue's
consumer key and running the server standalone.
