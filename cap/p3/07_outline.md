---
published: false
---

# 3.07 Authentication for machines - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 21 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Three ways in, one row, and no way in until one is set**
   A service account is one row of `service_accounts` - name (its OAuth2
   client id, UNIQUE), `pg_role`, `groups` as a JSON array, three hashed
   secret columns, `enabled`, `created_at`, `rotated_at` - and
   `service::create` makes it enabled with no credential at all and refuses a
   name containing ':'; each of the three ways is switched on separately by
   `ServiceConfig`. Sources: signon/schema_service.yaml, signon/src/service.rs
   (`create`, `ServiceConfig`), signon/README.md §Service accounts.

2. **Client credentials: RFC 6749 §4.4, and nothing above it**
   `POST /token` takes the client id and secret as a form or as HTTP Basic,
   refuses any other `grant_type`, answers `{access_token, token_type: Bearer,
   expires_in}` with `Cache-Control: no-store` for an hour unless `token_ttl`
   says otherwise, gives one `invalid_client` for a wrong id and a wrong
   secret alike, and 404s `unsupported_grant_type` when the way is off.
   Sources: signon/src/service.rs (`token`, `basic`, `oauth_error`),
   signon/README.md §Service accounts.

3. **The token is a claim; the row is the authority**
   `verify` checks the signature alone, while `service::current` re-reads the
   row - the account enabled, the token issued at or after `rotated_at` to the
   whole second - and returns the role and groups as they are now, not as the
   token says them. Sources: signon/src/service.rs (`current`, `claims`),
   signon/src/service_test.rs (`a_token_stops_with_its_account`),
   yt-cluster/arch1_22.md §4 review 2026-11-21.

4. **The algorithm is the key's, never the token's**
   An EC P-256 private key in PKCS#8 PEM signs ES256 and the checker holds
   only the public half, so it can verify and cannot mint; any other bytes are
   an HS256 secret shared by both sides; a token whose header names a
   different algorithm is refused, and the clock leeway is 5 s rather than the
   library's minute. Sources: signon/src/jwt_key.rs, signon/src/service.rs
   (`issue`, `claims`), signon/README.md §Keys and what the tables keep
   (1.2.0), yt-cluster/secrets.md A5/R13.

5. **An API key is looked up by its hash, never compared**
   `rotate_api_key` returns an `sk_…` string once and stores only its SHA-256;
   `by_api_key` rejects anything without the prefix before it queries, then
   finds the row *by* the hash - signon's standing invariant that no secret is
   ever compared in application code, so there is nothing to time. Sources:
   signon/src/service.rs (`rotate_api_key`, `by_api_key`), signon/DESIGN.md §4
   Security invariants.

6. **The PostgreSQL password is argon2, and a wrong name costs a wrong
   password's time**
   `set_pg_password` demands at least 12 characters and keeps an argon2 hash;
   `by_pg_password` verifies against a dummy hash when the name is unknown or
   the column is NULL, so an attacker learns nothing from how long the answer
   took. Sources: signon/src/service.rs (`set_pg_password`, `by_pg_password`),
   signon/src/service_test.rs (`three_ways_in_each_rotated`),
   signon/schema_service.yaml.

7. **Rotation and the switch are the whole of revocation**
   Each rotate call and `set_enabled` writes `rotated_at`, which both retires
   the previous secret at once and makes every token issued before that second
   uncurrent; switching an account off closes all three ways together and
   drops it from `all_enabled`; there is no token list, no `jti` and nothing
   to deny-list. Sources: signon/src/service.rs (`rotate_client_secret`,
   `rotate_api_key`, `set_enabled`, `current`), signon/src/service_test.rs,
   signon/README.md §Service accounts.

8. **A machine's subject: its groups, one role, version 1 forever**
   `ServiceAccount::subject()` hands LABAC the account's groups and its single
   `pg_role`, with no labels, no ceiling and `version: 1` always - so a
   program is evaluated exactly as a person is, except that a machine's
   subject version never moves and no `SubjectHook` fires for it. Sources:
   signon/src/service.rs (`subject`, `group_list`), signon/README.md
   §Architecture point 3, yt-cluster/arch1_22.md §4 (a person's version bump
   through the hook).

9. **In the proxy, a machine is its database user name**
   ytproxy reads every enabled service account and keys its allowed ids and
   groups by the account name, which is the session's database user; the set
   is re-read every `refresh_sec` (30 s in the sample config) and merged
   rather than replaced, and the node session runs as the account's `pg_role`.
   Sources: ytproxy/README.md §[security] and §Subjects,
   ytproxy/src/rewrite_labac.rs (`read`, the only call into
   `signon::service`), yt-cluster/arch1_22.md §4 Part 5.

10. **The cluster's own jobs hold service accounts**
    The column-encryption apply and revert jobs are machines with accounts:
    ytserv signs in to ytproxy as a signon service account of its own at `enc`
    level 6, the leader checks the requester's own `enc` level at approval,
    and every audit row names the requester - the one worked example of a
    machine identity inside the product. Sources: yt-cluster/secrets.md §P7
    decisions (The job's login; the signon row, R7), signon/README.md §Groups
    that encrypt columns.

11. **The other machine surface: a daemon that authenticates people**
    `signon::api` is the browserless path, built for an etcd server's Auth
    API: `sign_in` with the caller's own client address and a `via` mark that
    `revoke_sessions_via` can end wholesale, `identity` re-reading roles per
    request but writing `last_seen_at` at most once a minute because a
    replicated database would otherwise take a write per request,
    `add_account` for the first `root`, and key-range permissions with a TOML
    fallback when PostgreSQL does not answer - here the program proves a
    person's credentials, not its own. Sources: signon/README.md §Without a
    browser (`signon::api`), signon/release-notes/1.1.0.md,
    yt-cluster/arch1_22.md decisions of 2026-11-21.

12. **What the token does not say**
    The claim set is `sub, name, role, groups, iat, exp` - no issuer, no
    audience, no scope, no `jti`, no sender binding - so a one-hour life and a
    limit of 60 tokens per client id per five minutes carry the weight that
    the standard's optional parts (RFC 8705 mutual-TLS client authentication,
    `private_key_jwt`, DPoP) would carry, and those are named here as
    background, not as built. Sources: signon/src/service.rs (`TokenClaims`,
    `TOKEN_PER_CLIENT`, the limiter check in `token`).

13. **Status: shipped in signon, unused in the test estate**
    Service accounts shipped in signon 1.1.0 on 2026-11-22 and the ES256 token
    keys in 1.2.0 (both tagged), under four tests in `service_test.rs` of
    which the two database ones skip silently without a scratch Postgres; the
    LABAC end-to-end environment migrates the feature only so the table exists
    and states that no service account is used; and no operator surface
    creates or rotates one - signon's mounted endpoints are `/account`,
    `/news`, `/token` and `/labac/token`, so the path is a library call or
    SQL. Sources: signon/release-notes/1.1.0.md, signon/src/service_test.rs,
    yt-cluster-lite/tests/labac/README.md §Notes, signon/README.md endpoint tables.

14. **Where the argument fails**
    Concedes, from the sources themselves: ytproxy never calls
    `by_pg_password` - a client's login is proven by ytproxy's own SCRAM or
    md5 verifier file, PgBouncer-style, so signon's argon2 column is a
    facility an embedder may use and not the check in force today; a bearer
    token is not bound to its sender, so for up to an hour a copy works from
    anywhere; a machine's frozen subject version means a group change reaches
    the proxy only on its timer, with ids dropped after three missed reads;
    and an HS256 key lets whoever checks a token also mint one. Sources:
    ytproxy/README.md §§auth_file/Subjects, ytproxy/src (only `all_enabled` is
    called), signon/src/service.rs, signon/src/jwt_key.rs.

15. **What follows**
    Chapter 08 takes the human flows this chapter deliberately left out
    (OAuth2, SAML, the broker), 09 and 10 define the levels and the mapping a
    machine's groups feed into, 13 returns to the encryption jobs whose logins
    appeared here, and 19 says what the estate actually verifies. Source:
    cap/PLAN.md §4 Part 3.

## What no source provides

- No measurement of any kind: no latency for `/token`, no count of tokens
  issued, no behaviour of the per-client-id limit under load. Nothing in the
  sources turns any claim here into a number.
- No operator workflow. Nothing in `ytctl`, `yui` or signon's HTTP surface
  creates a service account, rotates its secret or lists what a program may
  reach; the only documented path is a library call (`service::create`,
  `rotate_*`, `set_pg_password`) or hand-written SQL. A chapter for a working
  engineer wants the command, and there is none.
- No end-to-end evidence. `yt-cluster-lite/tests/labac/README.md` states plainly
  that the environment migrates the feature for the table's sake and that no
  service account is used, so none of the three ways has been exercised
  against a running cluster, only in signon's own tests.
- No audit record for a machine. `auth_events` in `schema.yaml` is a person's
  table; no source shows a token request, an API-key use or a service
  account's PostgreSQL sign-in reaching an audit row, which is awkward beside
  chapter 18's promise.
- No key-distribution story for the service token key. ytproxy's
  `token_key_file` is signon's *labac* token key, and secrets.md R2 plans for
  both keys to arrive through the secret store instead; who holds the service
  token key's public half, and how it gets there, is stated nowhere.
- No guidance on choosing among the three. No source says which way suits
  which kind of program, nor whether an account should hold more than one
  credential at a time.
- No per-credential least privilege. All three ways yield the same subject and
  the same `pg_role`, so a read-only API key cannot be weaker than the account
  itself; nothing in the sources discusses scoping a credential below its
  account.
- Nothing on the OAuth2 periphery: no discovery document, no introspection, no
  revocation endpoint, no refresh. The chapter can describe only the grant
  that exists.

## In the contract, in no source read

- The thesis's three ways are each fully supported, but the PostgreSQL
  password's *checker* is not: signon's README and arch1_22.md both say
  ytproxy checks it, and ytproxy's own README and source show it
  authenticating clients from its `[[users]]`/`auth_file` verifiers and
  calling only `signon::service::all_enabled`. The chapter must present
  `by_pg_password` as a built facility, not as the path in use, and say so in
  the first paragraph.
- Nothing supports a claim that machine authentication is measured, audited
  end to end, or verified in the test estate; status for this chapter is
  shipped-and-unit-tested, not measured.
- No source supports presenting the client-credentials path as a complete
  OAuth2 authorization server. There is one grant, no scopes, no audience, no
  introspection and no revocation endpoint; RFC 8705, `private_key_jwt` and
  DPoP can appear only as standards background explicitly marked as not built.
- `yt-cluster/arch1_22.md` opens with "Design only, nothing implemented yet"
  and later marks §4 [done] but uncommitted as of 2026-11-21. Its design-note
  status is superseded by signon's tagged 1.1.0/1.2.0 releases, so the chapter
  must take status from the release notes and the git tags, and should not
  cite the design note's own status line.

## On the sources

Read in full or in the relevant part, all absolute: signon/README.md (41,968
bytes - §Architecture, §Endpoints, §Without a browser + key-range permissions,
§LABAC, §Groups that encrypt columns, §Service accounts, §Keys and what the
tables keep (1.2.0), §Schema, §Tests); signon/schema_service.yaml (the
`service_accounts` table, column by column); signon/src/service.rs (276 lines,
read whole - the single most load-bearing source for this chapter: `create`,
`rotate_client_secret`, `rotate_api_key`, `set_pg_password`,
`by_client_credentials`, `by_api_key`, `by_pg_password`, `TokenClaims`,
`issue`, `verify`, `claims`, `current`, `TOKEN_PER_CLIENT`, the `/token`
handler); signon/src/service_test.rs (4 tests; two `#[tokio::test]` ones
return early without `test_pool`); signon/src/jwt_key.rs (the ES256/HS256
rule); signon/DESIGN.md §4 Security invariants and §7 Deliberately not built;
signon/release-notes/1.1.0.md (service accounts shipped 2026-11-22, 197 tests
with all features) and version.md; yt-cluster/arch1_22.md (37,366 bytes - head
decisions, §4 signon labac incl. the service-accounts answer and both
2026-11-21 reviews, §6 security modes); ytproxy/README.md §[skv], §[security],
§Subjects, §A person's node user, and the auth_file/SCRAM-passthrough
paragraphs; ytproxy/src/rewrite_labac.rs (`read`);
yt-cluster-lite/tests/labac/README.md §Notes; yt-cluster/secrets.md (the
repos-to-modify table and §P7 decisions, The job's login);
vkrinitsyn.github.io/yt/pillars.md (checked: pillars 14, 23, 24 exist; none
covers machine identity, so no pillar is cited in this chapter). House style
absorbed from cap/p1/16-consistency-as-configuration.md (29,938 bytes, 15 H2s)
and cap/p4/01-the-glue-moved-into-the-database.md (15,815 bytes, 9 H2s - the
contract-publishing posture this part needs); part annotation from
cap/p3/00-part.md. Notes on sourcing: (1) PLAN.md §"Where the source material
is" does not list signon - it is its own sibling repo at signon, and that is
where the 42 K README and DESIGN.md are; there is no abridged site copy of it
to confuse with the real one. (2) The plan names only `signon/README.md`
§Service accounts and `arch1_22.md`; §Service accounts is ~1.6 K characters,
far too thin on its own, so I went to the module, its tests, the schema file
and the release notes for the mechanism, and to ytproxy and the labac estate
for who consumes it - all named per section above. (3) Verified by grep across
ytproxy/, etcd/, rppd/, sge/, schema_guard/ and yt-cluster-lite/: the only
consumer of `signon::service` anywhere is ytproxy/src/rewrite_labac.rs:118
(`all_enabled`); `service::current`, `by_api_key` and `by_pg_password` have no
caller outside signon's own tests. That negative result is the chapter's main
concession and belongs in the status paragraph, not only in "Where the
argument fails". (4) Existing stubs to replace:
cap/p3/07-authentication-for-machines.md (1,031 bytes) and its 07_status.md
(516 bytes), which step 2 writes together.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три входа, одна строка - и ни одного входа, пока его не выдали
2. Client credentials: RFC 6749 §4.4 - и ничего сверх
3. Токен - лишь утверждение; право даёт строка таблицы
4. Алгоритм определяет ключ, а не токен
5. API-ключ находят по хешу, а не сравнивают
6. Пароль PostgreSQL - argon2, и неверное имя стоит столько же, сколько
   неверный пароль
7. Ротация и выключение - это и есть весь отзыв доступа
8. Субъект машины: его группы, одна роль и вечная версия 1
9. В прокси машина - это имя её пользователя в базе
10. Собственные задания кластера работают под сервисными учётными записями
11. Другая машинная поверхность: демон, который аутентифицирует людей
12. О чём токен молчит
13. Статус: в signon поставлено, на тестовом стенде не используется
14. Где этот довод не работает
15. Что дальше
