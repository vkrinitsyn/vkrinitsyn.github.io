# 13-the-proxys-own-tests - the proxy's unit tests of the column encryption, and why none of them is in a run read

**Class: Illustrative** - no run of these tests was read for the book, so no
output is shown. They are in `ytproxy`'s tree, in its column encryption
module, which is compiled only with the crate's `colenc` feature (it turns on
the `labac` and `skv` features too). The nightly's `deps` run `20261204-050027`
builds `ytproxy` with its default features: its 483 and 1 tests passed, and
none of them is one of these. The crate's coverage workflow runs the default
features as well. No other run of them was read.
**Requires:** a checkout of `ytproxy` and `cargo`, and `signon` 1.2, which the
`labac` feature asks for and which crates.io lists as published (1.2.0,
2026-11-29), so a build takes it from the registry the manifest names.
Two tests also need a local PostgreSQL and return early, saying they are
skipped, without one.

**Chapter:** 3.13, *Column encryption*
**Supports:** the sections *What the group's JSON says about each column* (the
sealed form of each type), *The right to decrypt is a second named level,
beside the clearance* and *The scale is cumulative, and only its top touches a
row's labels* (the two gates, the label update), *The envelope binds a value
to its column, its key and its row*, *The column map refuses before a session
starts* and *Refusal is the default answer, and a value that will not open
ends the session*. Every claim it backs is **shipped** in the chapter, not
**tested**.

## What the tests check

| test | what it checks |
|---|---|
| `envelope_test` `a_value_opens_at_its_place_only` | a value opens at its own column, row and key; another row, another column, a renamed key or a changed byte does not open |
| `envelope_test` `each_seal_takes_a_fresh_nonce` | two seals of one value differ |
| `envelope_test` `a_pack_is_found_in_each_form_and_read_back` | the value a read hands back is found in each form the node sends it in, and a field that only looks like one is not (the pack is chapter 14's) |
| `map_test` `the_map_joins_groups_and_refuses_what_does_not_agree` | a column two groups name alike is open to both; unalike, it is refused; a table with no key in the schema map is refused |
| `map_test` `a_keys_value_as_postgresql_prints_it` | a row's key as PostgreSQL prints it, from what a client wrote or sent |
| `map_test` `a_key_of_another_type_refuses_the_column` | a table keyed by a date, a `char(n)` or a numeric has its encrypted columns refused |
| `map_test` `a_broken_groups_columns_are_refused` | a group whose JSON does not read has its columns refused, not treated as plain |
| `plain_test` `each_type_seals_its_text_form_and_gives_it_back` | what is sealed from a client's value of each type, and what is given back, in text and in binary |
| `access` `levels_are_cumulative_and_a_group_is_needed` | the encryption levels are cumulative, and a group that names the column is needed at every level; a refusal names what was missing |
| `plan_test` `a_read_packs_each_encrypted_column_of_the_outer_list` | a bare encrypted column of the outer select list is placed, and `*` expanded from the schema map |
| `plan_test` `anything_else_on_an_encrypted_column_is_refused` | the column compared, sorted, in a function or in a subquery's list is refused |
| `plan_test` `a_simple_insert_seals_its_literals_for_each_rows_key` | each literal of an INSERT sealed for its row's key, the version column set to the key's name, no plain value left in the text |
| `plan_test` `a_key_left_to_the_table_is_taken_first` | a key the INSERT leaves to the table is taken first, from the sequence or made for a uuid |
| `plan_test` `a_parse_seals_at_bind` | a client's parameter sealed when it is bound |
| `plan_test` `an_update_names_its_row_and_marks_a_label` | an UPDATE of an encrypted column names its row by its key; a label column's update is marked for the top level |
| `plan_test` `a_label_in_a_tuple_or_on_conflict_is_marked` | a label set in a tuple or by ON CONFLICT is marked as a plain SET is |
| `plan_test` `other_statement_kinds_and_a_search_path_in_the_same_text_are_refused` | the statement kinds not built, and a search path set in the same text, refused |
| `plan_test` `the_rewrite_round_trips_through_postgresql` | through a local PostgreSQL: a value sealed by the INSERT opens for its row, and a copy in another row does not; skipped without one |
| `wire_test` (three tests) | the opening of a result row, the type a client is told, the sealing of a bound parameter |
| `job` (three tests) | the request and batch calls read, a request's row signed, each kind's batch |
| `source` `a_jobs_batches_apply_rotate_and_revert` | through a local PostgreSQL: apply, rotate and revert batches, and a job row the proxy did not sign driving nothing; skipped without one |

The test names are the tree's; what each checks is read from its doc comment
and its assertions, described in words.

## How to run them

From a checkout of `ytproxy`:

```sh
cargo test --features colenc colenc
```

Without a local PostgreSQL the two database tests say they are skipped and
pass. With one, they make a schema of their own and drop it at the end.

## What to look for

- **Refusal at each place.** The map refuses before a statement arrives, the
  plan refuses what it cannot place, and the opening on the wire refuses a
  changed envelope; each has its own test.
- **A copy in another row.** The round trip through PostgreSQL is the one
  test where the row's key comes from a real server's printing of it, not
  from the test's own text.

## What it cannot show

- **That these pass.** No run of them was read for the book. The chapter's
  claims they cover are **shipped**: the code is in the published proxy and
  its README states the behaviour.
- **The cluster's side.** The leader's approval and the audit table are the
  topology script's, `ex/p3/13-the-audit-and-the-approval/`, which a run did
  execute.
- **The store's envelope.** The same binding for a secret of the store is
  chapter 05's `ex/p3/05-envelope-binding/`, a simulation.

## Source

`ytproxy/src/colenc/` (MIT): the test modules of the envelope, the map, the
plain forms, the plan and the wire, and the tests in the access check, the
job request and the source; the feature list in `ytproxy/Cargo.toml`. The
absence of these tests from the nightly is read from the `ytproxy` section of
the `deps` log of the run `20261204-050027`.
