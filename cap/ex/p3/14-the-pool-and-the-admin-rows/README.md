# 14-the-pool-and-the-admin-rows - rewritten by a query and a Parse alike, a backend reset before another session, names left out of the admin rows

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features
(`cargo test --workspace --lib --bins`); the proxy's `labac` and `colenc`
features are not among them, and every test quoted here is compiled without
them. Four are pure logic. The others run inside the test process: the proxy
and stand-in nodes that record every statement they receive and keep a
setting a statement can leave behind, or the pool against one stand-in node.
No PostgreSQL, no YT extension and no `signon` is in them. Nothing was run on
the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`.

**Chapter:** 3.14, *Filtering input and output*
**Supports:** the sections *The rewrite happens on the parse tree, never on
the text* - a simple query and a Parse rewritten alike, for the function
renames; *Keys live in the session, not in the pool* - a statement that may
leave state marks its backend, and another session gets it reset; and *A
refusal is three texts: the client's, the log's and the audit's* - the admin
endpoint's rows without names and client addresses.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `server::tests::statements_reach_the_node_rewritten` | with a file of function renames that maps a sequence call and the advisory-lock calls to the cluster's own, a simple query and a Parse each reach the node renamed, and no call reaches it unrenamed | **tested** |
| `route::inspect::effect_tests::do_and_call_leave_the_state_unknown` | a `DO` block and a `CALL` are read as leaving the session's state unknown | **tested** |
| `route::inspect::effect_tests::set_config_with_a_dynamic_argument_leaves_the_state_unknown` | a `set_config` whose arguments are not literals is read the same way | **tested** |
| `route::inspect::effect_tests::a_configured_pure_function_is_not_an_effect` | a function the configuration lists as pure is not read as an effect | **tested** |
| `pool::tests::another_session_gets_the_connection_reset` | a connection marked by one session and taken by another is reset before the other has it | **tested** |
| `server::tests::a_do_block_leaves_no_state_for_the_next_client` | after a client runs a `DO` block and leaves, the next client on the same node sees none of its state | **tested** |
| `server::tests::a_call_leaves_no_state_for_the_next_client` | the same after a `CALL` | **tested** |
| `server::tests::a_function_that_leaves_a_setting_does_not_reach_another_client` | a function that leaves a setting on its connection does not reach the next client | **tested** |
| `server::tests::a_set_config_of_a_setting_that_is_not_replayed_is_reset_for_the_next_client` | a session-wide `set_config` of a setting the proxy does not replay is not seen by the next client | **tested** |
| `server::tests::a_pure_functions_entry_skips_the_reset_for_the_next_client` | a call of a function listed as pure leaves the connection as it is | **tested** |
| `server::show::tests::redaction_drops_the_names_and_the_client_addresses_only` | a row of the admin endpoint loses the database name, the user name and the client's address and port, and keeps its counters | **tested** |

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a compiler warning and the build lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test pool::tests::another_session_gets_the_connection_reset ... ok
[...]
test route::inspect::effect_tests::a_configured_pure_function_is_not_an_effect ... ok
[...]
test route::inspect::effect_tests::do_and_call_leave_the_state_unknown ... ok
[...]
test route::inspect::effect_tests::set_config_with_a_dynamic_argument_leaves_the_state_unknown ... ok
[...]
test server::show::tests::redaction_drops_the_names_and_the_client_addresses_only ... ok
[...]
test server::tests::a_call_leaves_no_state_for_the_next_client ... ok
[...]
test server::tests::a_do_block_leaves_no_state_for_the_next_client ... ok
[...]
test server::tests::a_function_that_leaves_a_setting_does_not_reach_another_client ... ok
[...]
test server::tests::a_pure_functions_entry_skips_the_reset_for_the_next_client ... ok
[...]
test server::tests::a_set_config_of_a_setting_that_is_not_replayed_is_reset_for_the_next_client ... ok
[...]
test server::tests::statements_reach_the_node_rewritten ... ok
[...]
test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

The lines are in the order the log has them; the test harness prints a test
when it finishes.

## What to look for

- **Both protocols.** The first test sends one statement as a simple query
  and another as a Parse, and finds both renamed in the stand-in node's
  record. The rewrite is applied to the Parse's text before a node prepares
  it.
- **Read, then reset.** The pure tests decide which statements mark a
  backend; the session tests show the next client getting a backend with
  none of it. A function listed as pure is the one case that marks nothing.
- **Counters, not names.** The admin row keeps what PgBouncer's `SHOW`
  commands count and drops who and from where.

## What it cannot show

- **The row conditions on a Parse.** The rewrite in this run's test is the
  function renames. The row conditions are tested on statements in chapter
  11's `ex/p3/11-the-proxys-rewrite/`; their path through a Parse and the
  rewrite again at a Bind after a change of ids, level or token are in tests
  behind the `labac` feature, not in this run, and stay **shipped**.
- **Keys.** No key is in these tests. That a key belongs to the client
  session, never to a backend, and is zeroed at its idle point, is
  **shipped**, from the proxy's documentation and session code; the tests of
  the column encryption are behind the `colenc` feature,
  `ex/p3/13-the-proxys-own-tests/`.
- **The setting that shows the names.** The test checks the rows without the
  detail; the setting that asks for them is read from the code.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `ytproxy`'s
`src/server/tests.rs`, `src/pool/tests.rs`, `src/route/inspect.rs` and
`src/server/show.rs` (MIT), and which modules its features switch on from
`src/lib.rs` and its manifest.
