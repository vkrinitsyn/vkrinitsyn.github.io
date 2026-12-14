# 16-the-gates-own-tests - the gate's rules and a served node, in the crate's public CI

**Class: Verified** - the lines quoted below are the log of `etcds`' own
`ci` workflow on GitHub, run `46927785438` (2026-12-02 16:40 UTC, a push to
`main` at the commit of 0.25.2), its job `test (--features approvals)`,
which runs `cargo test --features approvals`. The feature turns on `auth`
with it. The job starts a PostgreSQL 18 service for `signon`'s scratch
database, which the log reports healthy before the tests, and gives the
tests its address; without a database the integration tests skip with a
note, and here they took 15 seconds between them. The build resolved
`signon` 1.2.0 from crates.io and compiled `etcds` 0.25.2. The job passed.
Trimmed where marked. Nothing was run on the authoring machine. The
nightly's `deps` suite builds `etcds` with its default features only, in
which the gate is not compiled, so this is the one run of the gate's tests
this book read.
**Requires:** to read: nothing. To run: a checkout of `etcds`, `cargo`, the
protobuf compiler, and a PostgreSQL database the tests may write accounts
and LABAC entries into, named by `SIGNON_TEST_DB`.

**Chapter:** 3.16, *Approvals as a flow*
**Supports:** the sections *What is built is one gate, and the cluster does
not use it yet* - the tests of the rules and a served node, run;
*A gated queue holds the message; the producer and the consumer do nothing
new* - held, released to a consumer, a free queue untouched; *The keys, and
the one that decides nothing* - the shapes of the keys and the state; *The
definition is two fields, and only root writes it*; *Six levels, from view
to override*; *There is no vote that disapproves*; *A vote needs no
permission on the key - labac decides it* - groups from roles, no key-range
grant for a vote, an approver refused a message; *One node decides, and the
votes outlive it* - the forwarding; *No way into the queue but the vote, root
included*; and *The state lives while the message waits*.

## What it shows

The unit tests are pure logic. The integration tests serve a node with
authentication on and `signon`'s scratch database behind it, make fresh
accounts whose roles hold levels 3 to 6 on a fresh queue, and drive the node
with an etcd v3 client.

| test | what it checks | the chapter's status |
|---|---|---|
| `approve::tests::approvals_are_counted_by_account` | an approval counts once per account; the one that completes the count releases | **tested** |
| `approve::tests::a_veto_drops_the_voting_and_an_override_lifts_it` | a veto drops the approvals collected; an approval under it is refused, naming the vetoing account; an override lifts it and the count starts from none; an override with no veto is refused; `disapprove` is no vote | **tested** |
| `approve::tests::recommendations_and_comments_are_kept` | recommendations and comments are kept, count for nothing, and stay under a veto | **tested** |
| `approve::tests::a_votes_value` | a vote's value is one of the five words, a comment with its text | **tested** |
| `approve::tests::a_definition_is_read_and_checked` | `need` and `alias`, `queue` by default; a `need` of 0, an alias that is not a plain name, an unknown field and text that is not a definition are refused | **tested** |
| `approve::tests::the_keys` | the definition's key, the state's key, a producer's key in both spellings | **tested** |
| `approve::tests::the_state_a_key_shows` | the state's fields: queue, need, by, approved, recommended, comments, vetoed_by, value | **tested** |
| `approve::tests::a_keys_queue_and_a_range_into_the_namespace` | a key's queue, and which ranges reach into `/approval/` | **tested** |
| `a_message_waits_for_its_approvals` | a definition of two read back with its default kind; a message held, its state showing the producer and the value; no level - not even a comment; 3 cannot approve and may recommend and comment; 4 twice counts once and cannot veto; a veto drops the approvals and an approval is then refused; 5 cannot override; an override, and a second one refused; two approvals and the message reaches a consumer; the state gone and a vote then not found; a queue with no definition delivers at once | **tested** |
| `a_definition_and_a_withdrawal` | a definition refused to an account at level 4 and four bad definitions refused as invalid; a second message on a waiting key refused; `disapprove` refused; a vote where nothing waits not found; an approver with no producer grant cannot put a message; a producer's transaction into the queue, root's vote in a transaction, root's put on a delivery key, a put under a state key and root's range delete over `/approval/` refused; the server's sequence queue refused a definition; the definition's delete refused while a message waits; a withdrawal refused to an approver and done by the producer; one approval where one is asked; the definition deleted and the queue delivering again | **tested** |
| `a_follower_s_votes_are_the_leader_s` | two nodes; the definition, the message and one vote put on the follower, the other vote on the leader; the state readable on both; an account with no level refused through the follower; the released message received by a consumer on the leader | **tested** |

## The run

```
##[group]Run cargo test --features approvals
cargo test --features approvals
[... 767 lines trimmed: the build, `signon` 1.2.0 and `etcds` 0.25.2
     compiled, and its warnings ...]
     Running unittests src/lib.rs [path cut]

running 206 tests
test approve::tests::a_keys_queue_and_a_range_into_the_namespace ... ok
test approve::tests::a_definition_is_read_and_checked ... ok
test approve::tests::a_veto_drops_the_voting_and_an_override_lifts_it ... ok
test approve::tests::a_votes_value ... ok
test approve::tests::approvals_are_counted_by_account ... ok
test approve::tests::the_keys ... ok
test approve::tests::recommendations_and_comments_are_kept ... ok
test approve::tests::the_state_a_key_shows ... ok
[... 198 lines trimmed: the crate's other unit tests, each ok ...]

test result: ok. 206 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 24.29s

[... 6 lines trimmed: the binary's one test, ok ...]
     Running tests/approvals.rs [path cut]

running 3 tests
test a_definition_and_a_withdrawal ... ok
test a_message_waits_for_its_approvals ... ok
test a_follower_s_votes_are_the_leader_s ... ok

test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 14.96s

[... the crate's other integration tests, each file ok ...]
```

## What to look for

- **206 unit tests, not the nightly's 198.** The eight `approve::` tests are
  compiled only with the feature; the default build has no gate to test.
- **"finished in 14.96s"** for three tests. They served nodes and wrote
  accounts and LABAC entries into a real database; a skip is instant.
- **The refusals are one test.** Every way into the queue but the vote, root
  included, is asserted in the test of definitions and withdrawals, and the
  message is shown still waiting, untouched, after them.

## What it cannot show

- **YT Cluster.** `ytserv` builds `etcds` without the feature; nothing here
  runs inside the cluster, and the gate there stays **design**.
- **A change of leader.** No test of the gate stops the leader; the votes
  outliving it is the system records' takeover, **shipped**, and modelled in
  `ex/p3/16-a-gated-queue-model/`.
- **A LABAC subject.** The accounts' groups here are their `signon` roles; no
  test signs an account in through an identity provider.
- **The account read fresh**, and authentication off. Every test runs with
  authentication on, and none changes an account between two votes.
- **Root's own vote.** Root's vote is refused inside a transaction; no test
  casts one alone, so its judgement by level stays **derived**.
- **The demo.** The public approvals demo in `yt-cluster-lite/tests` is run by
  hand; no run of it is cited.

## Source

The run is GitHub Actions run `46927785438` of the `ci` workflow of `etcds`'
public repository, read with `gh run view --log`; what each test checks is
read from its `src/approve_test.rs` and `tests/approvals.rs` (MIT), and its
features from its manifest and workflow.
