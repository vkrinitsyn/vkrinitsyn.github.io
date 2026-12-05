# 14-a-role-the-session-keeps - a change of role refused, a token sent the wrong way not sent, an unknown user asked alike

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features
(`cargo test --workspace --lib --bins`); the proxy's `labac` and `colenc`
features are not among them, and the three tests quoted here are compiled
without them. One is pure logic. The two others run inside the test process:
the proxy, two stand-in nodes that record every statement and login they
receive, and, for one of them, a stand-in source of persons in the row-level
security mode that takes test tokens. No PostgreSQL, no YT extension and no
`signon` is in them. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`.

**Chapter:** 3.14, *Filtering input and output*
**Supports:** the sections *The statements ytproxy answers itself and never
passes on* - a token sent in the extended protocol refused and not sent, and
a change of role refused for a person; and *A refusal is three texts: the
client's, the log's and the audit's* - an unknown user asked what a known one
is asked.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::a_role_change_is_seen` | the statement that sets the session's role, the one that sets its session authorization and a `set_config` of the role are each told as a change of role, in each form the test lists [cases cut] | **tested** |
| `server::tests::a_person_keeps_the_role_labac_chose` | in the row-level security mode: the statement that enters a token, sent in the extended protocol, is refused with a permission error, and no node receives it; sent alone as a simple query it is taken; after it, a change of role in each of three forms is refused with a permission error, and inside a transaction the person began as well [further checks cut] | **tested** |
| `server::tests::an_unknown_user_is_asked_the_md5_question_when_every_user_is_md5` | with every configured user on the md5 method, a user name the proxy does not know is asked the same md5 question at login | **tested** |

The tests a session's level and its token statements are read by, and the
token taken as a password under one login name only, are chapter 10's
`ex/p3/10-the-proxys-levels/`; the level the node is entered at, with a level
above the person's own refused, is chapter 11's `ex/p3/11-the-proxys-entry/`.
This example does not repeat them.

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a compiler warning and the build lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test security::tests::a_role_change_is_seen ... ok
[...]
test server::tests::a_person_keeps_the_role_labac_chose ... ok
[...]
test server::tests::an_unknown_user_is_asked_the_md5_question_when_every_user_is_md5 ... ok
[...]
test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes.

## What to look for

- **Refused and not sent.** The second test checks both halves: the client
  gets the refusal, and the stand-in nodes' record has no trace of the
  token's statement.
- **The same question.** The third test stops at the first message the proxy
  sends. A name it does not know gets the question a known user gets, so the
  question reveals nothing.

## What it cannot show

- **A token login and the lsr mode.** The refusal of a change of role is
  tested for a person in the row-level security mode. The chapter states it
  also for a token login and for every session in that mode; those cases are
  **shipped**, from the proxy's session code.
- **A level sent another way.** That such a statement is told as a level
  statement is tested in chapter 10's example; its refusal by a session in
  the lsr mode is in a test behind the `labac` feature, not in this run, and
  stays **shipped**.
- **The database's own lock.** In the row-level security mode the cluster's
  session lock refuses a change of role as well; that is chapter 11's
  `ex/p3/11-the-session-lock/`, run on a cluster.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `ytproxy`'s
`src/security_test.rs` and `src/server/tests.rs` (MIT), and which modules
its features switch on from `src/lib.rs` and its manifest.
