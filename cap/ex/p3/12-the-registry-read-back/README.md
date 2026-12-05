# 12-the-registry-read-back - a declaration kept in the database, written back as it was read, and the 2.6 columns

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for Schema Guard's crate, trimmed where marked. The suite
runs the crate's library and binary tests with its default features, on the
crate's tree at 2.6.1. Every test quoted is pure logic: it is handed a
registry row as a database would return it, or a table's YAML, and checks
what is read or the SQL that would be made. None of them connects to a
database. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate and
`cargo`; these tests need no database.

**Chapter:** 3.12, *Declaring levels in the schema*
**Supports:** the sections *The registry is the contract the rest of the
cluster reads* - a registry row read back, a declaration written as it is
read, the mode never written, an older registry row; and *Declared encryption
and label columns ship in Schema Guard 2.6* - the encrypted column, the label
columns, and an envelope CHECK already in place counting no change.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `security::tests::a_registry_row_reads_back` | a registry row - the path, the alias, the entity - read back as the declaration it was made from; a row an older Schema Guard wrote with no entity read as a defining table; a row of a kind no longer written not read | **tested** |
| `security::tests::a_declaration_is_written_as_it_is_read` | a `dml` path alone written as the list; with levels, `schemaPath` written as the map with `dml` first; levels alone with no `dml` and no alias; each written declaration read back equal to itself; the mode never written; a registry row's levels coming out as names of the same map | **tested** |
| `security::tests::a_registry_row_before_the_endpoint_and_odd_names` | a registry row with no entity column says its entity by its path; a row whose names are not plain names is not read, because they would go into DDL | **tested** |
| `security::tests::an_encrypted_column_and_the_label_admin` | a column declared encrypted is `bytea` whatever type it says, with a version column made beside it when the table names one and does not declare it; a CHECK that the value is an envelope, made when missing; with a role named for the labels, the table's UPDATE revoked from the other grantees and given back column by column, the label column - the first column of the security path - the named role's alone | **tested** |
| `security::tests::an_envelope_check_already_there_is_no_change` | of two encrypted columns, an envelope CHECK the table already has is left out of the SQL and the other made; with both there, nothing | **tested** |

## The run

```
== schema_guard: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
running 208 tests
[...]
test security::tests::a_declaration_is_written_as_it_is_read ... ok
[...]
test security::tests::a_registry_row_before_the_endpoint_and_odd_names ... ok
test security::tests::a_registry_row_reads_back ... ok
[...]
test security::tests::an_encrypted_column_and_the_label_admin ... ok
[...]
test security::tests::an_envelope_check_already_there_is_no_change ... ok
[...]
test result: ok. 208 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.35s
```

## What to look for

- **One shape in, the same shape out.** A declaration with levels is read,
  written and read again to the same value, and the map's first name is
  `dml`; a snapshot of a database therefore writes back what the schema file
  said.
- **No mode in the output.** Whatever mode the table was deployed under, the
  written declaration does not carry it: the next deploy decides again.
- **The label column is the path's first.** The role named for the labels
  gets UPDATE on the column the security path starts from, and nobody else
  does.

## What it cannot show

- **A live database.** These tests are handed rows; the registry read back
  from a real server, and an older registry deployed over, are in
  `ex/p3/12-against-a-real-server/`.
- **The schema map.** That `ytserv` publishes a declaration to etcd for the
  proxy is **shipped**, from the public fixture's README and the proxy's
  release notes; the fixture's check of it has no recorded run.
- **What the proxy does with an encrypted column.** That is chapter 13's.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from Schema Guard's
`src/labac_test.rs` (MIT), the test module of `src/security.rs`. The YAML keys
of an encrypted column, its version column and the labels' role, and the names
of the registry's columns, are described in words, as the chapter describes
them.
