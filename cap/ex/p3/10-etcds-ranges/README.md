# 10-etcds-ranges - the consumer's ranges: etcd's convention and a transaction's list

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `etcds`, trimmed where marked. The suite runs the
server's library and binary tests with its default features
(`cargo test --workspace --lib --bins`), on its tree at 0.25.2 as the log
prints it. The server's `auth` feature, which reads `signon`'s accounts and
grants, is not a default, so no test of a request checked against a grant is
in this run; the tests quoted here are pure logic, compiled without it.
Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `etcds` and `cargo`;
these tests need no database and no network.

**Chapter:** 3.10, *Mapping roles to attributes*
**Supports:** the sections *A role's grant: a range of keys in one key
space*, for the range convention a grant's key and range end are written in,
as the consumer reads it; and *Adjacent grants cover together: the decision on a
range* - the list of ranges, each with read or write, that a transaction is
checked against.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `kv::range_tests::an_empty_range_end_is_one_exact_key` | an empty range end is the key alone: a longer key and another key are outside it | **tested** |
| `kv::range_tests::a_prefix_is_key_to_key_with_the_last_byte_bumped` | a prefix `/p/` sent as the range up to `/p0`: its keys at any depth are in, `/p0` itself is not, and keys before or after are out | **tested** |
| `kv::range_tests::a_zero_byte_range_end_runs_to_the_end_of_the_keyspace` | a zero byte as the end is every key from the key on, and nothing before it | **tested** |
| `kv::range_tests::the_all_keys_form_still_works` | an empty key with a zero byte end is every key | **tested** |
| `kv::range_tests::an_explicit_interval_is_half_open` | any other end is not included | **tested** |
| `guard::tests::a_txn_reads_its_compares_and_ranges_and_writes_its_puts_and_deletes` | a transaction's ranges, nested transactions included: each compare and each range read, each put and each delete write, and a put that returns the previous value both writes and reads | **tested** |

## The run

```
== etcd: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling etcds v0.25.2 [path cut]
[...]
     Running unittests src/lib.rs [path cut]

running 198 tests
[...]
test guard::tests::a_txn_reads_its_compares_and_ranges_and_writes_its_puts_and_deletes ... ok
[...]
test kv::range_tests::a_prefix_is_key_to_key_with_the_last_byte_bumped ... ok
test kv::range_tests::a_zero_byte_range_end_runs_to_the_end_of_the_keyspace ... ok
test kv::range_tests::an_empty_range_end_is_one_exact_key ... ok
test kv::range_tests::an_explicit_interval_is_half_open ... ok
test kv::range_tests::the_all_keys_form_still_works ... ok
[...]
test result: ok. 198 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 24.42s
```

## What to look for

- **One convention on both sides.** The range a client sends and the range a
  grant is written in use the same three forms, so a grant of a prefix is
  the same bytes as the request for it.
- **A transaction is many ranges.** The server does not decide a transaction
  as one thing: it lists every range it touches, with what it does to each,
  and each entry of that list is a separate question for the grants.

## What it cannot show

- **The decision against a grant.** That each listed range is checked
  against `signon`'s grants, with adjacent grants together, is the `auth`
  feature's, not in this run; the chapter keeps it **asserted** from the
  server's documentation. The decision itself is `signon`'s, whose tests are
  `ex/p3/10-the-crates-mapping-tests/`, not in any run read, and is modelled
  in `ex/p3/10-two-mappings/`.
- **Upstream etcd.** These are `etcds`' tests of its own reading of the
  convention; upstream etcd's specification was not read.
- **The cache.** No test here shows the five seconds a node keeps an
  account's permissions.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from `etcds`' `src/kv.rs`
and `src/guard_test.rs` (MIT), and its default features from its manifest.
