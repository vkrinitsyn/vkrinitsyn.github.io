---
published: false
---

# 3.07 Authentication for machines - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A service account is a row of its own table, apart from a person's accounts | **shipped** - `signon/schema_service.yaml` table `service_accounts`; `signon/README.md` §Service accounts |
| The name is unique and is the OAuth2 client id | **shipped** - `schema_service.yaml` `name` (`UNIQUE`) and table description; `signon/src/service.rs` `ServiceAccount::name` doc |
| A name containing ':' is refused at creation, because HTTP Basic splits at the first colon | **shipped** for the refusal - `src/service.rs` `create`; `src/service_test.rs` `three_ways_in_each_rotated` ("no ':' in a client id"). The reason is **derived** from `service.rs` `basic` (`split_once(':')`) and `a_token_carries_the_account_and_its_role` |
| One PostgreSQL role per account; groups as a JSON array | **shipped** - `schema_service.yaml` `pg_role`, `groups`; `src/service.rs` `ServiceAccount` |
| Three secret columns: client secret SHA-256, API key SHA-256, PostgreSQL password argon2; each empty until set | **shipped** - `schema_service.yaml` `secret_hash`, `api_key_hash`, `pg_password_hash` (nullable) |
| A switch on by default, a creation time, a rotation time | **shipped** - `schema_service.yaml` `enabled` (default true), `created_at`, `rotated_at` |
| An account is made enabled with no credential | **shipped** - `src/service.rs` `create` doc ("enabled, with no way in until one is set") |
| Each way is off until the host turns it on, each separately | **shipped** - `src/service.rs` `ServiceConfig` ("everything off unless set"); `README.md` §Service accounts |
| All three ways lead to one row, one role, one set of groups | **derived** - `src/service.rs`: `by_client_credentials`, `by_api_key`, `by_pg_password` all return the same `ServiceAccount` |
| Shipped in 1.1.0 behind a feature off by default | **shipped** - `signon/release-notes/1.1.0.md` §New and opening paragraph |
| The client-credentials grant of RFC 6749 §4.4; one token endpoint | **shipped** - `src/service.rs` `routes`, `token` doc ("RFC 6749 4.4"); `README.md` §Service accounts table |
| Client id and secret as form fields or HTTP Basic | **shipped** - `src/service.rs` `token`, `basic`; `README.md` §Service accounts ("form or HTTP Basic") |
| Answer: `access_token`, `token_type: Bearer`, `expires_in`, `Cache-Control: no-store`; a signed JWT; lifetime a setting with a short default | **shipped** - `src/service.rs` `token`, `ServiceConfig::token_ttl`; `README.md` ("a short JWT"). The default's value is in the code only and is not printed |
| Another grant type is `unsupported_grant_type` | **shipped** - `src/service.rs` `token` |
| No credentials, unknown id, wrong secret, switched-off account: one `invalid_client` | **shipped** - `src/service.rs` `token` and `by_client_credentials` (`AND enabled`) |
| A client id asking too often is turned away by a per-client-id limit | **shipped** - `src/service.rs` `TOKEN_PER_CLIENT` and the limiter check in `token`; `README.md` §Service accounts ("rate limited per client id"). The numbers are the code's and are not printed |
| With the way off the endpoint answers not found | **shipped** - `src/service.rs` `token` (`NOT_FOUND`) |
| The client secret is made like chapter 06's session token, 32 random bytes, shown once, kept as SHA-256 | **shipped** - `src/service.rs` `rotate_client_secret` (`crate::token::secret`, `crate::token::hash`); `README.md` ("shown once"); 32 bytes per chapter 06's row on the same generator (`06_status.md`) |
| Chapter 01's rule allows SHA-256 for 32 random bytes | **derived** - an internal note rule, as stated in chapter 01 |
| The client secret is checked by one query for name and hash among enabled accounts | **shipped** - `src/service.rs` `by_client_credentials` |
| One grant only; no refresh token, scope, discovery, introspection or revocation endpoint | **not built** - `src/service.rs` (the only route is `/token`, the only grant `client_credentials`); `README.md` §Service accounts |
| The token states id, name, role, groups | **shipped** - `src/service.rs` `TokenClaims`, `issue` |
| The signature check returns the account as the token states it | **shipped** - `src/service.rs` `verify`, `claims`; `README.md` ("`verify` checks the signature alone") |
| The current check: signature and expiry, account on, issued at or after the last rotation or switch; role and groups from the row | **shipped** - `src/service.rs` `current`. Covered by `src/service_test.rs` `a_token_stops_with_its_account`; no run of it read: the nightly's `deps` run `20261204-050027` builds `signon` with its default features, which leave the service accounts out, and the test needs a scratch PostgreSQL besides (see `ex/p3/07-the-crates-own-tests/`) |
| The documentation names the current check as how a token is taken | **asserted** - `README.md` §Service accounts |
| A role changed in the row shows on the next check; switching off ends earlier tokens; switching on does not revive them | **shipped** - `src/service.rs` `current`. Covered by `src/service_test.rs` `a_token_stops_with_its_account` ("the role now", "off", "issued before the switch"); no run of it read: the nightly's `deps` run `20261204-050027` builds `signon` with its default features, which leave the service accounts out, and the test needs a scratch PostgreSQL besides (see `ex/p3/07-the-crates-own-tests/`) |
| The comparison is to the whole second; a token of the rotation's second stands | **shipped** - `src/service.rs` `current` (comment and `floor(extract(epoch ...))`, `iat >= r`) |
| A token carrying the role would hold it until expiry; the row makes it revocable without a list | **derived** - `src/service.rs` `current` read against chapter 06's sessions argument (`signon/DESIGN.md` §1) |
| The algorithm is the key's; validation built from the key's algorithm; `exp` and `sub` required; a token naming another algorithm is refused | **shipped** - `src/service.rs` `issue`, `claims` (`Validation::new(alg)`, `required_spec_claims`); `README.md` §Keys and what the tables keep (1.2.0) ("The algorithm is the key's, never the token's") |
| A few seconds of clock skew allowed | **shipped** - `src/service.rs` `claims` (`leeway`). The value is not printed |
| 1.1.0: HS256 shared secret; the checker could sign too | **shipped** - `src/service.rs` `ServiceConfig::token_key` doc ("the HS256 key"); the consequence is **derived** from HS256 being symmetric |
| 1.2.0: an EC P-256 PKCS#8 PEM key signs ES256, the checker holds only the public half and can make no token; other bytes stay HS256 | **shipped** (1.2.0, published on crates.io 2026-11-29) - `README.md` §Keys and what the tables keep (1.2.0); `release-notes/1.2.0.md` §New ("ES256 tokens"); `src/service.rs` `issue`/`claims` comments. The key module itself was not opened |
| The same rule covers the LABAC token | **shipped** (1.2.0) - `README.md` §Keys ("the labac and service token keys") |
| The API key: fixed prefix plus 32 random bytes, shown once, SHA-256 | **shipped** - `src/service.rs` `rotate_api_key`; `README.md` §Service accounts table; `schema_service.yaml` `api_key_hash` |
| A string without the prefix is refused before any query; the row is found by the hash among enabled accounts | **shipped** - `src/service.rs` `by_api_key`; `src/service_test.rs` `three_ways_in_each_rotated` (`"nope"`) |
| No secret compared in application code | **asserted** as an invariant - `signon/DESIGN.md` §4 third bullet; the lookups are **shipped** (`src/service.rs`) |
| An API key has no expiry and no signature; it lasts until rotated or switched off | **derived** - `src/service.rs` `by_api_key`, `rotate_api_key`, `set_enabled` |
| The PostgreSQL password is chosen by an administrator, kept as argon2, with a minimum length of its own | **shipped** - `src/service.rs` module doc ("an admin's"), `set_pg_password`; `schema_service.yaml` `pg_password_hash`; `src/service_test.rs` (`"short"` refused). The length is not printed |
| Chapter 01's rule puts a chosen value under argon2 | **derived** - an internal note rule, as stated in chapter 01 |
| An unknown name or an unset password still runs argon2 against the never-matching hash | **shipped** - `src/service.rs` `by_pg_password` (`password::dummy_hash`); mechanism owned by chapter 06 (`06_status.md`) |
| The password check is under the crate's tests | **shipped** - `src/service.rs` `by_pg_password`. Covered by `src/service_test.rs` `three_ways_in_each_rotated` (right, wrong, unknown name); no run of it read: the nightly's `deps` run `20261204-050027` builds `signon` with its default features, which leave the service accounts out, and the test needs a scratch PostgreSQL besides (see `ex/p3/07-the-crates-own-tests/`) |
| `ytproxy` does not call the password check | **derived** - search of internal code for `signon::service`: one hit, internal code `read` (`all_enabled`); no caller in `etcd/`, `rppd/` or internal code `*.rs` either |
| Every credential write and every switch stamps the rotation time | **shipped** - `src/service.rs` `rotate_client_secret`, `rotate_api_key`, `set_pg_password`, `set_enabled` (`rotated_at = now()`) |
| A rotation overwrites the previous credential, which stops working at once; one of each kind at a time | **shipped** - `src/service.rs` `rotate_client_secret`, `rotate_api_key`, `set_pg_password`; one column per kind in `schema_service.yaml`. Covered by `src/service_test.rs` `three_ways_in_each_rotated` ("rotated"); no run of it read: the nightly's `deps` run `20261204-050027` builds `signon` with its default features, which leave the service accounts out, and the test needs a scratch PostgreSQL besides (see `ex/p3/07-the-crates-own-tests/`) |
| Any rotation, whichever way, ends every token issued before that second | **derived** - one `rotated_at` per row (`schema_service.yaml`), read by `current` (`src/service.rs`) |
| Switching off closes all three ways in one statement and drops the account from the proxy's list | **shipped** - `src/service.rs` (`AND enabled` in every lookup, `all_enabled`); `README.md` ("closes every way at once"). Covered by `src/service_test.rs` `three_ways_in_each_rotated` ("off: not listed", "off: no way in"); no run of it read: the nightly's `deps` run `20261204-050027` builds `signon` with its default features, which leave the service accounts out, and the test needs a scratch PostgreSQL besides (see `ex/p3/07-the-crates-own-tests/`) |
| No token list, no token id, nothing to deny-list | **derived** - `src/service.rs` `TokenClaims` (no `jti`); no table beyond `service_accounts` in `schema_service.yaml` |
| A machine's subject: its groups, its one role, no labels, version 1 always | **shipped** - `src/service.rs` `ServiceAccount::subject` and its doc; `src/service_test.rs` `labac_sees_a_service_account_by_its_groups`; `README.md` §Architecture item 3 |
| A person's subject comes from mapping rules with a version every change moves, told through the embedder's hook | **shipped** - `README.md` §LABAC, mapping rules bullet; owned by chapter 10 |
| A machine's change is seen only by reading the row again | **derived** - constant version in `ServiceAccount::subject`; internal code `read` |
| In `ytproxy` a service account is the account named as the session's database user | **shipped** in `ytproxy` - an internal note the SQL, "Subjects" paragraph |
| The proxy reads every enabled account with the ACL on its refresh interval, works out ids per kind and action, keeps them by name with the groups | **shipped** in `ytproxy` - internal code module doc and `read`; an internal note `[security]` sample (`refresh_sec`). The sample's interval is not printed |
| Column encryption reads the same groups | **shipped** in `ytproxy` - internal code `groups_by_user`, `service_groups` |
| Changes take effect on the next read | **derived** - internal code `read` replaces the by-name map each round |
| Signon unread for too long: every subject's ids are dropped | **shipped** in `ytproxy` - internal code module doc and `drop_all`. The round count is not printed |
| In the RLS mode the proxy enters a connection for the service account as for a person, with the session lock | **shipped** in `ytproxy` - an internal note the SQL, `mode = "rls"` bullet |
| The proxy proves a login against its own verifiers: SCRAM-SHA-256 it makes, or a SCRAM verifier or md5 hash from a PgBouncer user list | **tested** in `ytproxy` for the check - `auth::scram::tests::rfc7677_test_vector_matches_on_both_sides`, `verifier_text_round_trips`; `auth::tests::scram_login_succeeds_and_reports_the_backend`, `scram_wrong_password_is_refused_on_both_sides`, `a_startup_user_other_than_the_configured_one_is_refused`, `md5_login_succeeds_both_ways`, `md5_wrong_password_is_refused_on_both_sides`, `a_malformed_stored_verifier_is_an_error_not_a_wrong_password`; `pgbouncer::userlist::tests::the_three_kinds_of_secret_are_told_apart`; `pgbouncer::tests::a_plaintext_userlist_password_becomes_a_verifier_that_logs_in` - the nightly's `deps` suite, run `20261204-050027`, `logs/20261204-050027/deps.log` (483 passed, default features, no database; see `ex/p3/07-proxy-login/`). **shipped** for the configuration - an internal note (`ytproxy --hash`, `[[users]]`) and §PgBouncer configuration (`auth_file`) |
| The proxy's one call into the service-account side is the enabled list | **derived** - search of internal code, as above |
| The encryption jobs: `ytserv` signs in to `ytproxy` as a service account of its own, at the top encryption level; the leader checks the requester's level at approval; audit rows name the requester | **design** - an internal note decisions (mechanism only); `README.md` §Groups that encrypt columns ("The jobs log in to ytproxy as a service account of their own"); `release-notes/1.2.0.md` §New. internal code module doc read for the approval and the named requester |
| 1.2.0 is published on crates.io | **shipped** - crates.io lists `signon` 1.2.0, published 2026-11-29, not yanked; `release-notes/1.2.0.md` still says "Not published yet"; `signon/version.md`. Corrected from **design** |
| The browserless sign-in: the program relays a person's credentials and holds no service account | **shipped** - `README.md` §Without a browser (`api::sign_in`, `identity`); owned by chapter 06 |
| Claims: `sub`, name, role, groups, `iat`, `exp`, and nothing else | **shipped** - `src/service.rs` `TokenClaims` |
| No issuer, audience, scope, token id or holder binding; a bearer token in RFC 6750's sense | **derived** - `src/service.rs` `TokenClaims`, `token` (`token_type: Bearer`) |
| RFC 8705, RFC 7523, DPoP (RFC 9449), introspection (RFC 7662), revocation (RFC 7009) | **not built** - absent from `src/service.rs` and `README.md`; the RFCs are named as background and were not read |
| Shipped in 1.1.0 dated 2026-11-22 | **shipped** - `release-notes/1.1.0.md` |
| Four tests; two pure, two against a scratch PostgreSQL and skipped without one | **asserted** - `src/service_test.rs` (`a_token_carries_the_account_and_its_role`, `labac_sees_a_service_account_by_its_groups`, `three_ways_in_each_rotated`, `a_token_stops_with_its_account`; the last two return early without `test_pool`). No public run, and none in the nightly: the `deps` run `20261204-050027` builds `signon` with its default features, and its 87 `signon` tests include none of the four (**derived** from `logs/20261204-050027/deps.log` and `Cargo.toml` `[features]`) |
| The whole suite passes with every feature | **asserted** - `release-notes/1.1.0.md` §Tested (197 tests) |
| The public leveled-access suite migrates the feature for the table's sake and uses no service account | **shipped** as a statement of the public suite - `yt-cluster-lite/tests/labac/README.md` §Notes, "Service accounts" bullet |
| The crate's HTTP surface for machines is the token endpoint; accounts are made, rotated and switched by library calls | **derived** - `src/service.rs` `routes` (one route); `create`, `rotate_*`, `set_pg_password`, `set_enabled` are library functions; `README.md` §Service accounts |
| Nothing is measured | **derived** - no latency, throughput or cost figure in `signon/README.md`, `release-notes/`, an internal note or `yt-cluster-lite/tests/labac/README.md` |
| No source says which way suits which program, or why to turn on more than one | **derived** - absence across `README.md` §Service accounts, `src/service.rs` module doc and an internal note |
