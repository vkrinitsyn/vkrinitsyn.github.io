# 11-the-proxys-entry - the proxy enters a node for a person, at the session's level, as the role its tables need

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `ytproxy`, trimmed where marked. The suite runs the
proxy's library and binary tests with its default features; these three are
not behind its `labac` feature. One is pure logic. The two others run inside
the test process: the proxy, two stand-in nodes that record every statement
and login they receive, and a stand-in source of persons in the row-level
security mode that takes test tokens and gives a test person, two group roles
and a text for the claims. No PostgreSQL, no YT extension and no `signon` is
in them. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `ytproxy` and `cargo`.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the sections *What rls means here: ytproxy switches the role, the
extension locks it* - every connection the proxy's own login, entered for the
person before the statement, entered again at every checkout at the session's
level, as the role the mapping rules and the tables choose; and *What rls
cannot do: a path back to its own table, and a role for every group* - one
role per transaction, the first in rule order granted what the first
statement touches, fixed until the end, and a bare `BEGIN` held.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::the_role_is_the_first_granted_what_the_tables_need` | from a person's roles in rule order and a map of each table's grants: the first role granted the table, a write needing the write grant, the first role granted all of the tables and not the first granted some, none when no role has them all, a grant to `PUBLIC`, names without case; a table the map does not know leaves the choice free; once chosen, a statement on a table the role is not granted is refused, naming the role | **tested** |
| `server::tests::a_person_runs_as_the_role_its_tables_need` | after the person's token is entered, the node is reached by the proxy's own login, and the entering call for the role the table needs reaches it before the person's statement; a bare `BEGIN` is answered by the proxy and held, and goes to the node before the first statement that names a table, under the role that statement chose; a later statement that role may not use is refused with a permission error; a token the source does not take, and one whose subject changed since, refused; a held transaction with nothing in it reaches no node; once the token is reset, the login's own user again | **tested** |
| `server::tests::rls_enters_the_node_at_the_sessions_level` | the entering call carries the person's own level; after the session asks a lower one, that level, and again at the next checkout; a level above the person's own refused; under a token minted for a lower level, the token's; with no level, none | **tested** |

## The run

```
== ytproxy: cargo test --workspace --lib --bins
[... a compiler warning and the build lines cut ...]
     Running unittests src/lib.rs [path cut]

running 483 tests
[...]
test security::tests::the_role_is_the_first_granted_what_the_tables_need ... ok
[...]
test server::tests::a_person_runs_as_the_role_its_tables_need ... ok
[...]
test server::tests::rls_enters_the_node_at_the_sessions_level ... ok
[...]
test result: ok. 483 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 63.01s
```

## What to look for

- **The entry comes first.** The second test finds the entering call and the
  person's statement in what the stand-in node received, and checks their
  order.
- **Pooling, at the session's level.** The third test reads the entering
  call at each checkout: the level the session asked holds for the next
  statement too, because the connection is entered again, not kept.
- **Held, not guessed.** A person with two roles who opens a transaction
  bare gets an answer from the proxy, and the node sees the `BEGIN` only once
  a table has chosen the role.

## What it cannot show

- **The lock on a real node.** The stand-in nodes record the entering call
  and enforce nothing; what the YT extension does with it is
  `ex/p3/11-the-session-lock/`.
- **`signon`'s claims.** The claims are a stand-in text. What makes them on
  `signon`'s side is in `signon` 1.2.0, published on crates.io, and
  **shipped**.
- **The login's grants and each role's login entry.** The test's
  configuration has them; that a deployment must give them is the README's,
  **shipped**.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `ytproxy`'s
`src/security_test.rs` and `src/server/tests.rs` (MIT). The setting a token is
entered by and the entering function's name, which the tests use, are
described in words.
