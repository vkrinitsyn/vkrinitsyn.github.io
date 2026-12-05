# 08-provider-table - the provider table, PKCE, the domain helpers and the return path

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `signon`, trimmed where marked. The suite runs the
crate's library and binary tests with its default features, on the crate's
tree at 1.2.0 (published on crates.io on
2026-11-29). The in-process social providers, and with them the provider table
and the domain helpers, are part of the default build, so these tests are
compiled and run there. Every test quoted is pure logic: none needs a
database. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of the crate and `cargo`;
these tests need no database and no network.

**Chapter:** 3.08, *SSO: OAuth2, SAML and the broker*
**Supports:** the sections *One authorization-code flow, and a table instead
of a module per provider* - seven providers in one table, and exactly three
that never vouch for an address; *`state` is single-use and server-side, and
the PKCE verifier is kept nowhere* - the S256 challenge, and Apple's authorize
request with a form post and a nonce and no PKCE; *A customer IdP is learned
from discovery, pinned to the issuer named, and trusted only inside proved
domains* - the connection name, the domain of an address, the public mailbox
domains; and *Cross-site POSTs: two exemptions by exact path, and the return
path stays site-relative* - the return-path rule.

## What it shows

| test | what it checks | the chapter's status |
|---|---|---|
| `oauth::tests::all_seven_providers_are_registered` | Apple, Amazon, Google, Facebook, LinkedIn, GitHub and Microsoft are all in the table | **tested** |
| `oauth::tests::registry_keys_are_unique_and_lowercase` | no provider's key appears twice, and every key is lowercase | **tested** |
| `oauth::tests::only_amazon_facebook_and_microsoft_lack_email_verification` | the providers whose entry says they never vouch for an address are exactly Amazon, Facebook and Microsoft | **tested** |
| `oauth::tests::email_verified_accepts_bool_and_string` | `email_verified` counts as true only when it is `true` or the string `"true"`; false, any other string and an absent claim are not a vouch | **tested** |
| `oauth::tests::pkce_challenge_is_s256_of_the_verifier` | a fresh pair's challenge is the URL-safe, unpadded base64 of the SHA-256 of its verifier, and is not the verifier | **tested** |
| `oauth::tests::authorize_url_encodes_every_parameter` | GitHub's authorize request carries the client id, the callback, the state and the challenge, each encoded, with the method `S256`; no secret in the query; no nonce and no response mode for GitHub | **tested** |
| `oauth::tests::apple_authorize_url_asks_for_form_post_and_a_nonce_without_pkce` | Apple's authorize request asks for a form post, carries the nonce and the name and email scope, and sends no challenge | **tested** |
| `oauth::tests::apple_name_is_read_from_the_first_authorization_user_field` | the name Apple sends once is read from the first authorization's user field, first name alone or with the last; no name, or a field that is not JSON, gives none | **tested** |
| `oauth::tests::configured_refuses_empty_or_mismatched_credentials` | a provider with an empty client id or a blank secret is not configured, nor an unknown provider; Apple needs a developer key and every other provider a static secret, and the wrong kind is refused | **tested** |
| `oauth::tests::configured_debug_hides_secrets` | a configured provider's debug rendering does not contain its secret | **tested** |
| `sso::tests::slugs_are_url_safe` | a connection name of lowercase letters, digits and single hyphens is taken; capitals, an underscore, a leading, trailing or doubled hyphen, a slash and a dot are refused | **tested** |
| `sso::tests::domain_of_takes_the_last_at` | an address's domain is what follows its last `@`, even when a quoted local part holds one; an address with nothing after the `@`, or no `@`, has none | **tested** |
| `sso::tests::public_mailbox_domains_are_recognised_case_insensitively` | a public mailbox domain is recognised whatever its case and with a trailing dot; a company's domain is not | **tested** as a helper; its use at a domain claim is the SSO service's, **asserted** |
| `routes::tests::redirect_targets_stay_on_this_site` | a path with one leading slash is kept; two slashes, a slash and a backslash, a full URL to another site, a relative path and no path at all are all refused | **tested** |

## The run

```
== signon: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
   Compiling signon v1.2.0 [path cut]
[...]
running 87 tests
[...]
test oauth::tests::all_seven_providers_are_registered ... ok
test oauth::tests::apple_authorize_url_asks_for_form_post_and_a_nonce_without_pkce ... ok
test oauth::tests::apple_name_is_read_from_the_first_authorization_user_field ... ok
test oauth::tests::authorize_url_encodes_every_parameter ... ok
test oauth::tests::configured_debug_hides_secrets ... ok
test oauth::tests::configured_refuses_empty_or_mismatched_credentials ... ok
test oauth::tests::email_verified_accepts_bool_and_string ... ok
[... one line cut ...]
test oauth::tests::only_amazon_facebook_and_microsoft_lack_email_verification ... ok
test oauth::tests::pkce_challenge_is_s256_of_the_verifier ... ok
test oauth::tests::registry_keys_are_unique_and_lowercase ... ok
[...]
test routes::tests::redirect_targets_stay_on_this_site ... ok
test sso::tests::domain_of_takes_the_last_at ... ok
test sso::tests::public_mailbox_domains_are_recognised_case_insensitively ... ok
test sso::tests::slugs_are_url_safe ... ok
[...]

test result: ok. 87 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.79s
```

## What to look for

- **Three, and only three.** The table's own flags are what the account
  resolution reads, so the test that the non-vouching set is exactly Amazon,
  Facebook and Microsoft is the test that a fourth provider cannot quietly
  join it - or leave it.
- **A vouch is strict.** An absent claim, or a value that is merely truthy,
  is not a vouch.
- **PKCE where it is sent, and not where it is not.** GitHub's request
  carries the S256 challenge; Apple's carries a nonce and a form post and no
  challenge, as the table says.
- **One slash.** Every return path that could name another host is refused.

## What it cannot show

- **A sign-in.** No test here starts or finishes a flow. The callback, the
  state row, the account resolution and the mailed code are the crate's flow
  suite, which needs a database; see `ex/p3/08-flow-suite/`.
- **A customer connection.** The OIDC relying party's tests are behind a
  feature this run does not build; see `ex/p3/08-saml-and-oidc-tests/`.
- **The published package.** The tree is 1.2.0. None of these tests touches
  what 1.2.0 changes, and the run is of that tree, not of the package on the
  registry.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the crate's source,
which is internal and is not reproduced. Which features the suite builds is
read from the crate's manifest and the nightly's script.
