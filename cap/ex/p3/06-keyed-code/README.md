# 06-keyed-code - a mailed code kept under the host's data key

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `signon`, trimmed where marked. The suite runs the
crate's library and binary tests with its default features. The tests are
the crate's own unit tests, in its internal repository, on the crate's tree
at 1.2.0 - the version that carries this mechanism, published on crates.io on
2026-11-29. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of the crate's tree at
1.2.0 and `cargo`; these tests need no database.

**Chapter:** 3.06, *Identity: `signon`*
**Supports:** the section *A mailed code the database cannot read, and the
key it takes from the host* - that with the host's data key a mailed code is
kept as an HMAC-SHA256 under that key of a first hash the page may compute
itself, salted, so that a page that sends the first hash and one that sends
the code arrive at the same stored value; that the PKCE verifier is derived
again from the key and the state; and that a key under 32 bytes is refused.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `code_hash::tests::the_hmac_is_rfc_4231s` | the HMAC is the standard one: test case 2 of RFC 4231 | **shipped** (1.2.0) |
| `code_hash::tests::a_code_and_its_client_hash_are_stored_alike` | under one 32-byte key, the server's hash of a code and the page's first hash of it meet at one stored value; another code, another salt (another address) or another key gives another value; the stored value does not contain the code; the key's debug rendering is redacted | **shipped** (1.2.0) |
| `code_hash::tests::the_pkce_verifier_is_made_again_from_its_state` | the verifier made from a key and a state is the same each time, 43 URL-safe characters, and another state gives another | **shipped** (1.2.0) |
| `code_hash::tests::a_short_data_key_is_refused` | a 31-byte key is refused, and a 32-byte one taken | **shipped** (1.2.0) |

The status is **shipped**: the book's tags are about what a release carries,
and 1.2.0, published on crates.io on 2026-11-29, carries this. What the run
adds is that the code of that version does what the chapter says it does.

## The run

```
== signon: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling signon v1.2.0 [path cut]
[...]
running 87 tests
[...]
test code_hash::tests::a_code_and_its_client_hash_are_stored_alike ... ok
test code_hash::tests::a_short_data_key_is_refused ... ok
test code_hash::tests::the_hmac_is_rfc_4231s ... ok
test code_hash::tests::the_pkce_verifier_is_made_again_from_its_state ... ok
[...]

test result: ok. 87 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.79s
```

## What to look for

- **Two inputs, one stored value.** A page that hashes the code itself never
  sends it; one that sends the code has the server compute the same first
  hash. The test holds the two equal, so either kind of page works against
  the same row.
- **The salt is the address.** The same six digits for another address give
  another value, so one precomputed table does not serve every account.
- **The key is the difference from a plain hash.** Another key gives another
  value, and a reader of the table holds no key: with a million possible
  codes, that is what chapter 01's rule asks for.
- **Nothing stored for the verifier.** It is made again from the key and the
  state the provider hands back, so there is no verifier in the table to
  read.

## What it cannot show

- **The published package.** The tree under test is at 1.2.0, not the 1.2.0
  package on the registry; a site still on the registry's 1.1.0 does not have
  this.
- **Where the key comes from.** The host supplies it; that YT's host would
  take it from the cluster's secret store is the crate's documentation,
  **asserted**, and no test reaches it.
- **The spend.** That a code is matched inside the update that spends it is a
  database statement, and the tests that need a scratch PostgreSQL return
  early where there is none.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the crate's source,
which is internal and is not reproduced. HMAC test vectors: RFC 4231.
