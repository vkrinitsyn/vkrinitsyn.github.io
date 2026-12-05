# 08-flow-suite - the sign-in flows and the broker, and no run of them

**Class: Illustrative** - described from the text of `signon`'s own flow
suite, in the crate's internal repository. No run of it that checked
anything was read for this book, so no output is shown. The suite drives the
crate's real router in process, against a mock provider or a mock SSO
service and a scratch PostgreSQL, and every test in it returns early when no
database is reachable. The nightly's `deps` suite, in the run
`20261204-050027`, builds the crate with its default features and has no
database: the five in-process tests below are compiled there and pass by
returning early, which proves nothing; the broker's tests are behind a
feature that is off by default and are not compiled at all.
**Requires:** a checkout of the crate, `cargo`, a scratch PostgreSQL the
crate's test harness can reach, and, for the broker's tests, a build with the
crate's broker feature switched on. The mock provider and the mock SSO
service are the suite's own and listen on loopback.

**Chapter:** 3.08, *SSO: OAuth2, SAML and the broker*
**Supports:** what the chapter's flows would show if run - *`state` is
single-use and server-side* (a replayed state); *What may join an existing
account* (the broker's asymmetry); *Two answers to an address nobody vouches
for* (the mailed code, and the account with no address); *The broker: a
ticket only the starting browser can spend*; *A federated site drops the
providers it loaded itself*; *Cross-site POSTs* (Apple's form post, the guard
elsewhere); and *What the cluster's own suite checks, and what it does not*,
for why the flows are tagged **shipped** and not **tested**.

## What it shows

In process, on a site that signs in to providers itself:

| the test | what it checks |
|---|---|
| providers come from the live snapshot | the provider list the front end reads is the registry's current snapshot; a provider taken out of it has no start and no callback |
| Apple's form-post callback signs in and keeps the first name | Apple's cross-site form post reaches the callback, signs the person in, and keeps the name Apple sent once |
| the origin guard still applies everywhere else | a cross-site post to any other path is refused |
| Amazon links to an existing account only after the code | an Amazon identity reporting an address that has an account is parked, and joins it only once the mailed code comes back |
| wrong codes burn the pending identity | after the capped number of wrong codes the right code no longer finishes the pending sign-in, and no account is made |
| a replayed state is refused | a second callback with a state already spent, even with a fresh code, makes no session and ends at the sign-in page's error |

On a federated site, against a mock SSO service (the broker's tests):

| the test | what it checks |
|---|---|
| `providers_this_process_loaded_are_dropped_once_federated` | providers the process loaded from its environment are gone once a broker is set |
| `the_provider_list_and_discovery_come_from_the_sso_service` | the buttons and the discovery of a connection are the service's answers |
| `no_profile_asks_then_creates_on_confirmation_only` | a sign-in with no account asks, and creates nothing until the answer is yes |
| `an_existing_profile_at_a_vouched_address_signs_straight_in` | a vouched address that has an account signs in to it |
| `a_ticket_is_worthless_in_another_browser_or_twice` | a ticket redeemed without its browser's cookie, or a second time, is refused with the single answer |
| `a_customer_connection_sign_in_carries_its_cap_and_reaches_the_hook` | a connection's session limit becomes the session's lifetime, and the site's hook runs after the sign-in |
| `amazon_asks_without_a_code_and_creates_a_profile_with_no_email` | an unvouched identity gets no code step and an account with no address |
| `an_unvouched_address_never_enters_the_account_at_that_address` | an unvouched address that matches an account does not enter it |
| `a_github_like_identity_with_no_email_creates_a_profile_with_none` | an identity reporting no address gets an account with none |
| `a_typed_address_that_has_an_account_is_refused` | a typed address that has an account here is answered with `409`, no session and no link |
| `a_typed_address_creates_a_profile_at_that_address` | a typed address with no account may create one at that address |
| `an_sso_identity_with_no_email_creates_a_profile_with_none` | a customer connection's identity with no address gets an account with none |
| enforcement is asked of the SSO service by domain | the `403` naming the connection is decided from the address's domain alone |
| `connect_links_a_provider_to_the_signed_in_account_whatever_its_address` | a social identity connects to whoever is signed in, whatever address it reports |
| `a_connection_identity_is_never_linked_to_whoever_is_signed_in` | a customer connection's identity never joins the signed-in account |
| `connect_is_no_way_around_enforcement` | connecting a social provider to an account in an enforced domain is refused, and so is a provider link made earlier |
| `a_created_profile_is_welcomed_and_a_second_one_from_the_browser_is_asked_first` | a created account is welcomed, and a second creation from the same browser is asked about first |

Tests named in words carry a prefix in the source that numbers an internal
document; it is left out here.

## How to run it

In a checkout of the crate, with a scratch PostgreSQL the harness can reach:

```sh
cargo test --lib flow_tests
cargo test --lib --features <the broker feature> flow_tests::brokered
```

Without a database every one of these returns early and is counted as
passed, which is why a passing line proves nothing unless the run had one.

## What to look for

- **Both directions of the asymmetry.** A social identity joins whoever is
  signed in; a connection identity never does. The two tests sit side by
  side so that a change that loosens one shows.
- **Enforcement first.** The connect test and the earlier-link case are what
  keep a person in an enforced domain from walking around the connection.
- **The address with no voucher.** Three tests end at an account with no
  address, and two at a typed address that may create and never enter: the
  rule the chapter puts above all the others.

## What it cannot show

- **A result.** No run of these with a database was read. The chapter's tag
  for the flows is therefore **shipped**, not **tested**.
- **A real provider or a real SSO service.** Both are the suite's mocks.
  The SSO service itself, its domain proofs and its enforcement settings were
  not read.

## Source

The test names and what each checks are read from the crate's flow suite,
which is internal and is not reproduced. The nightly's `deps` log of the run
`20261204-050027`, the crate's manifest and the nightly's script for what
that run compiled and that it had no database.
