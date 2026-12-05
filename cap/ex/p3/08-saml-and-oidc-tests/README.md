# 08-saml-and-oidc-tests - the protocol libraries' own tests, and no run of them

**Class: Illustrative** - described from the text of `signon`'s own tests of
its SAML service provider, its canonicalization and its OIDC relying party,
in the crate's internal repository. No run of them was read for this book, so
no output is shown. All three are protocol libraries behind features that are
off by default, and the nightly's `deps` suite builds the crate with its
default features only: in the run `20261204-050027`, whose 87 `signon` tests
the provider table and the `id_token` verifier come from, none of these is
compiled. None of them needs a database.
**Requires:** a checkout of the crate, `cargo`, and a build with the crate's
SAML feature switched on (it brings the relying party with it). For the SAML
tests, either the signed fixture set or `openssl` on the machine, from which
the tests make an equivalent set; see below.

**Chapter:** 3.08, *SSO: OAuth2, SAML and the broker*
**Supports:** the sections *SAML: every narrowing is a refusal, and a review
gates its use* - what the verifier accepts and refuses, the signature-wrapping
defence, the bearer confirmation and the conditions, comments that cannot
split a signed value, the canonical form compared with libxml2's; and *A
customer IdP is learned from discovery, pinned to the issuer named, and
trusted only inside proved domains* - https endpoints, and a customer
connection that always gets PKCE and a nonce.

## What it shows

The SAML service provider:

| the test | what it checks |
|---|---|
| a signed assertion verifies | a signed `Assertion` from the configured provider, for this request, verifies |
| a signed response covering the assertion verifies | a signed `Response` holding one assertion verifies |
| the address comes from an attribute when `NameID` is not one | the address is read from an attribute when the subject is not an address |
| every attack and mismatch is refused | twelve variants derived from a good response after signing are each refused: unsigned; signed by a key that is not configured; `NameID` changed after signing; a SHA-1 signature; another audience; another recipient; a response to another request; another issuer; two forms of signature wrapping; a `DOCTYPE`; an `EncryptedAssertion` |
| expiry and not-before are enforced with skew | an expired response is refused, and a good one checked well after its expiry or well before its start is refused; one checked just inside the skew is taken |
| a comment inside `NameID` cannot truncate the address | the address read from a `NameID` with a comment inside it is the whole signed text, not the part before the comment |
| `a_response_for_another_request_id_is_refused_even_when_signed` | a validly signed response answering a request this provider did not make is refused |
| `idp_metadata_yields_entity_url_and_certificate` | a provider's metadata gives its entity id, its sign-in URL and its certificate |
| `authn_request_is_deflated_and_carries_relay_state` | the request sent by the HTTP-Redirect binding is deflated and carries its relay state, its id, this provider's consumer URL and issuer |
| `sp_metadata_names_entity_and_acs` | this provider's metadata names its entity, its consumer URL, and asks for signed assertions |
| `every_attribute_value_is_read_for_labac` | every attribute value of the assertion is read, for the mapping rules of chapters 09 and 10 |

The canonicalization:

| the test | what it checks |
|---|---|
| `matches_libxml2_exclusive_c14n` | a set of cases whose expected canonical form was produced by libxml2 comes out the same |
| `doctype_and_entities_are_refused` | a `DOCTYPE`, and an entity outside the five predefined ones, are refused |
| `a_comment_does_not_split_text` | text around a comment is read as one text |
| `undeclared_prefixes_and_duplicate_expanded_attributes_are_refused` | an undeclared prefix, and two attributes with the same expanded name, are refused |
| `excluded_subtree_is_left_out` | the signature's own element is left out of the canonical form of what it signs |

The OIDC relying party:

| the test | what it checks |
|---|---|
| `only_https_or_loopback_endpoints_are_accepted` | an https endpoint and a plain http one on the loopback address are taken; plain http elsewhere, a host that merely starts like the loopback address, and a script URL are refused |
| `authorize_url_carries_nonce_pkce_and_login_hint` | a customer connection's authorize request asks for a code, carries the nonce, the PKCE challenge, the address as a login hint and the OpenID scopes, keeps the provider's own query, and never carries the secret |
| `oidc_settings_debug_hides_the_secret` | the connection's debug rendering does not contain its secret |
| `discovery_url_handles_a_trailing_slash` | the discovery document's URL is built the same with or without a trailing slash on the issuer |

SAML tests named in words carry a prefix in the source that numbers an
internal document; it is left out here.

## How to run it

In a checkout of the crate:

```sh
cargo test --lib --features <the SAML feature> saml c14n oidc
```

**Which fixtures.** The crate's preferred fixtures are responses signed by an
independent XML-DSig implementation over libxml2, with the attack variants
derived from them after signing. That set is not in the repository. Where it
is absent, the tests make the same documents with the crate's own signer and
a key made on the machine, which checks the verifier's rules but not its
canonicalization against another implementation. A run should say which set
it used.

## What to look for

- **Every variant is a refusal.** Nothing in the attack table falls back to
  a weaker check: each is an error.
- **Structure, not `ID`.** The two wrapping variants are the ones a verifier
  that follows the document's own `ID` would accept.
- **One text.** The comment tests are the rule that the text a caller reads
  is the text that was signed.

## What it cannot show

- **A result.** No run of these was read. The chapter's tag for the SAML
  verifier and the relying party is therefore **shipped**, not **tested**,
  and the verifier's use for a customer connection waits on an external
  review in any case.
- **A real identity provider.** No source records a run against a real SAML
  provider or a customer's OIDC provider; customer connections end to end are
  the SSO service's, which was not read.
- **The skew and the size cap.** Their values are the code's and are not
  printed.

## Source

The test names and what each checks are read from the crate's source, which
is internal and is not reproduced; the signing helpers and the test keys were
not opened. The nightly's `deps` log of the run `20261204-050027` and the
crate's manifest for what that run compiled.
