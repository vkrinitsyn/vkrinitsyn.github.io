# 10-the-crates-mapping-tests - what signon's tests of both mappings check, and why no run of them was read

**Class: Illustrative** - no run of these tests was read for this book, so no
output is shown. The nightly's `deps` suite, in the run `20261204-050027`,
builds `signon` from its tree at 1.2.0 (the release published on crates.io on
2026-11-29) with its default features only: `oauth`,
`cloudflare-email` and `jwt-rust-crypto`. Key-range permissions are behind
the feature `permissions` and LABAC behind `labac`, neither of them a
default, and each one's tests are in the module its feature switches on:
none of them is compiled in that run, whose 87 tests are the rest of the
crate. Of those 87, the tests of sign-in without a browser - the identity
check, the role list, the last-seen time - need a scratch PostgreSQL, and the
run gives them none, so they return early and pass having checked nothing.
No other run of the crate was read. The 1.1.0 release notes record 197 tests
passing with every feature; that is the release's statement, read as
**shipped**, not a run read here.
**Requires:** to run: a checkout of `signon` and `cargo`, built with the
features, for example `cargo test --features permissions,labac`. The tests
marked "database" below also need a scratch PostgreSQL the crate's test
helper can reach; without one they return early and pass having checked
nothing.

**Chapter:** 3.10, *Mapping roles to attributes*
**Supports:** the sections *A role's grant: a range of keys in one key
space*; *Adjacent grants cover together: the decision on a range*; *The TOML
file is a working backup, and it can be out of step*; *A mapping rule reads
one claim and gives up to five things*; *The subject is the result; the
version is its identity*; *Named levels: the highest rule, and a person's own
row above it*; *A ceiling caps actions, not levels; no rule means no
subject*; *The token carries an account, a version and the levels asked*; and
*A level asked lives in the session, never in the shared ids* - each claim
the chapter tags **shipped** with a test of its own in the crate.

## What it shows

The key-range tests, module `permissions`:

| test | what it checks | needs |
|---|---|---|
| `a_key_alone_is_let_only_where_it_is_granted` | a read grant on a key serves a read of it, not a write and not both; a longer key is another key; a range from the key holds more than the key | nothing |
| `a_prefix_grant_covers_its_keys_and_ranges` | a grant of both on the prefix `/x/` to `/x0` serves a key in it, the whole prefix and a sub-range, and nothing past its end or before its start | nothing |
| `a_zero_byte_end_is_every_key_from_there_on` | a grant of every key covers anything; a grant from a key on covers a range that starts after it and not one that starts before; a bounded grant never covers an unbounded range | nothing |
| `adjacent_and_overlapping_grants_cover_together_and_a_gap_does_not` | `a..c` and `c..e` cover `b..d` and `a..e`; overlapping grants listed in either order cover their union; a gap between two grants refuses the range across it and not a range inside one; a read grant and a write grant side by side do not cover a read across both | nothing |
| `no_grant_and_a_nonsense_want_let_nothing` | no grant serves nothing; a request for no permission, or for a permission past 3, is refused even under a grant of every key | nothing |
| `grants_revokes_and_reads_through_roles` | the table: a grant to a role that does not exist is not made; the same range granted again replaces its permission; a grant in another key space is not an etcd server's; an account with two roles has both roles' grants; a revoke; deleting a role takes its grants in every key space | database |
| `the_file_config_reads_and_refuses_a_bad_permission` | the TOML file read: a role's grants by key space, an account's roles, a reader of one prefix and a role with every key; a permission past 3 refused | nothing |
| `the_file_serves_when_the_tables_cannot` | with the table absent, the reads answer from the file and a grant or a revoke is skipped | database |

The mapping and token tests, module `labac`:

| test | what it checks | needs |
|---|---|---|
| `rules_match_by_name_prefix_regex_and_id_and_fill_their_captures` | the four match kinds and their captures: by name the value alone, by prefix the rest captured, by regular expression the whole value with its groups, by id the provider's group id; a capture written into a rule's output | nothing |
| `an_id_tokens_groups_become_claims` | an `id_token`'s `groups` claim, an array or one string, becomes one claim per group; a value that is not a string is dropped | the `oauth` feature too |
| `a_subject_is_made_of_the_claims_and_versioned_by_its_access` | from three claims: two groups, a label with its level and the lowest ceiling, with the ids of the rules that fired; a rule for another source does not fire; the same claims keep version 1; a contractor claim lowers the ceiling from 4 to 2 and moves the version to 2 | nothing |
| `a_persons_entry_and_the_roles_the_rules_give` | PostgreSQL roles in the order of the rules that gave them, each once, a capture written into one; a role less is the next version | nothing |
| `rules_and_a_persons_row_give_named_levels` | a capture `L5` gives 5; the highest matched rule counts; a negative value, a word and a bad name give nothing; a rule's ceiling leaves a named level alone; a person's row stands over the rules and moves the version, and the same again moves nothing | nothing |
| `a_token_carries_the_subject_and_its_version` | a token carries the account and the version; it fails under another key and after its expiry | nothing |
| `tokens_and_levels` | a token minted at a level carries it as its top; one minted with none carries no levels claim at all [a further check cut] | nothing |
| `the_token_page` | no key, no page; no subject, a refusal; otherwise a token of the subject's version, in JSON with its expiry and version, or a page with a copy button | nothing |
| `the_levels_a_call_asks` | nothing asked is no top; a level at or below the person's own is taken; above it, or of a name the person holds none of, refused [further cases cut] | nothing |
| `the_token_page_and_the_levels_asked` | the page mints a token at a level below the person's own and says the levels it carries; it refuses one above, or of a name not held | nothing |
| `subjects_and_the_acl_in_the_database` | a rule that does not compile refused when added; a subject stored as version 1, a token of it current until a remap moves the version to 2, then stale; the hook told of each version once | database |
| the test of one mapping at a time [name cut] | two remaps of one account at once give versions 1 and 2, each told to the hook once | database |
| `levels_in_the_database` | a literal level that is not a number of 0 or more, a bad name, or a name with no value, refused when the rule is added; a person's row before the first sign-in waits for it; a row set moves the version at once, keeps what the rules gave, and makes the token of the level before stale; the same again moves nothing; removed, the rules' level counts again | database |

Further tests in the `labac` module are chapter 09's (the evaluator and the
scales) and chapter 11's (what the SQL half reads).

## What to look for

- **The rule is the tests.** The key-range decision has no database in its
  way: five tests of a pure function state it, and the model in
  `ex/p3/10-two-mappings/` is written to the same rule.
- **The version is checked, not trusted.** Every token test that makes a
  token stale does it by moving the stored subject, never by touching the
  token.

## What it cannot show

- **That they pass.** No log of them was read. Running them takes a build
  with the features; the database ones take a scratch PostgreSQL too.
- **A consumer.** No etcd server and no proxy is in these tests. The
  consumers' own tests that ran are `ex/p3/10-etcds-ranges/` and
  `ex/p3/10-the-proxys-levels/`.
- **The SAML claims.** No test is aimed at turning a SAML assertion's
  attributes into claims; the chapter tags it **shipped**.

## Source

The test names, their modules and what each checks are read from `signon`'s
key-range and LABAC tests and source, which are internal and are not
reproduced; the feature gates from the crate's manifest and the modules'
declarations. The nightly's `deps` log of the run `20261204-050027` for
their absence from the 87 tests it ran, and `signon/release-notes/1.1.0.md`
for the 197.
