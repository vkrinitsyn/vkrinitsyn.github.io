# 13-the-column-in-the-schema - what PostgreSQL holds for an encrypted column, and who may change a row's labels

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for Schema Guard's crate, trimmed where marked. The suite
runs the crate's library and binary tests with its default features, on the
crate's tree at 2.6.1. The two tests quoted are pure logic: each is handed a
table's YAML and checks the column types and the SQL that would be made. They
connect to no database. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of Schema Guard's crate and
`cargo`; these tests need no database.

**Chapter:** 3.13, *Column encryption*
**Supports:** the section *Encryption is declared by a group, not by a
table* - the schema's half: the column stored as `bytea`, a version column, a
CHECK that it holds an envelope; the section *The scale is cumulative, and
only its top touches a row's labels* - the label columns' UPDATE given to the
proxy's admin role alone and the table's UPDATE revoked; and the section *A
column is not encrypted until the older plaintext is gone* - the envelope
CHECK added NOT VALID.

The same two tests are read for chapter 12 in
`ex/p3/12-the-registry-read-back/`, for what the declaration makes; this
example reads them for what chapter 13 relies on.

## What it shows

| test | what chapter 13 reads in it | the chapter's status |
|---|---|---|
| `security::tests::an_encrypted_column_and_the_label_admin` | two columns declared encrypted, a `jsonb` and a `text`, both made `bytea`; a version column named by one of them made beside it; a CHECK that each value is an envelope - a fixed header and a length the key's name fits in - added `NOT VALID`; with a label admin role named, the table's UPDATE revoked from the other grantees first and given back column by column without the label column, and UPDATE on the label column - the first column of the security path - granted to the admin role alone; the role that only reads keeps its SELECT | **tested** |
| `security::tests::an_envelope_check_already_there_is_no_change` | of two encrypted columns, a CHECK the table already has is left out of the SQL and the other made; with both there, nothing | **tested** |

## The run

```
== schema_guard: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
running 208 tests
[...]
test security::tests::an_encrypted_column_and_the_label_admin ... ok
[...]
test security::tests::an_envelope_check_already_there_is_no_change ... ok
[...]
test result: ok. 208 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.35s
```

## What to look for

- **The database sees bytes.** Whatever type the column says, PostgreSQL
  holds `bytea`; the type a client sees is the group's, and the proxy's.
- **NOT VALID is the point.** The CHECK binds new writes at once and leaves
  the rows already there unchecked, so a column that still holds plain
  values to seal in place can take it before its apply runs.
- **The revoke comes first.** The table's UPDATE is taken back before the
  column grants are made, so no table-level grant is left to reach the
  label column.

## What it cannot show

- **A live database.** These tests build SQL; they do not run it.
  Chapter 12's `ex/p3/12-against-a-real-server/` runs Schema Guard against a
  real server, for the levels and the modes, not for an encrypted column.
- **The proxy.** That the proxy refuses a label update below level 6 and
  audits it at 6 is **shipped**; its unit tests are described in
  `ex/p3/13-the-proxys-own-tests/` and were not in a run read.
- **Every deploy.** That the table's UPDATE is revoked on every deploy,
  whatever the deploy's own revoke setting, is **shipped**, from the release
  notes; the test checks the SQL of one table.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from Schema Guard's
`src/labac_test.rs` (MIT), the test module of `src/security.rs`. The YAML keys
of an encrypted column, its version column and the label admin, and the
envelope's header, are described in words, as the chapter describes them.
