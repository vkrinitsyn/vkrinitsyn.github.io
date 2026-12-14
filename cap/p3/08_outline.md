---
published: false
---

# 3.08 SSO: OAuth2, SAML and the broker - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 31 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Authentication is step one of four, and it ends at a subject**
   Fixes the chapter's boundary: `yt-cluster/arch1_22.md` (the author's
   four-point appendix, lines 199-213) says step 1 is "check user
   authentication in signon - oauth2, saml etc" and step 2 is authorization in
   ytproxy; `signon/README.md` §Architecture repeats it and adds that signon
   depends on no other service and etcd depends on signon, never the reverse.
   So this chapter ends where the identity provider's word becomes an account,
   and chapters 09-10 begin where that account becomes a subject.

2. **Three deployments in one crate, picked by a feature flag**
   `signon/README.md` §SSO and `Cargo.toml` [features]: `oauth` (default) is
   seven social providers signed in to in process; `sso` and `saml` are
   libraries with no routes, for a separate SSO service to drive; `sso-broker`
   is the site's half when a product federates; `test-support` is test signers
   for other crates' tests, `[dev-dependencies]` only. The deployment decides
   which invariants are even reachable, which is why it comes before the
   flows.

3. **One authorization-code flow, and a table instead of a module per
   provider**
   `signon/src/oauth.rs` (the `Provider` table and `ProfileShape`): one flow,
   described per provider by a table entry, so a new provider is a literal
   plus at most a profile shape. The five shapes and why each exists - OIDC
   userinfo, GitHub's `/user` plus `/user/emails`, Apple's `id_token`-only,
   Amazon, Facebook, Microsoft - with `DESIGN.md` §5 on what LinkedIn's
   retired `r_liteprofile` pair was replaced by.

4. **`state` is single-use and server-side, and the PKCE verifier is kept
   nowhere**
   `signon/src/oauth.rs` header states the rule - generated per attempt, only
   its hash stored, the callback deletes the row in the statement that reads
   it, so a replayed callback finds nothing. `signon/src/routes.rs`
   `oauth_start` shows the 1.2.0 change recorded in `release-notes/1.2.0.md`:
   with a host data key the verifier is derived from the state and stored
   nowhere, remade at the callback; without one it falls back to the stored
   verifier and logs that it is unkeyed. `Provider::pkce` is off only where a
   provider is not documented to accept it.

5. **What may join an existing account: a vouched address, and never a
   connection identity**
   `signon/src/oauth.rs` header and `DESIGN.md` §§3.4, 5: an identity is
   matched to an existing account only on a provider-verified address, because
   skipping that is a complete takeover - register at the provider with the
   victim's address and be handed their account, which the earlier account
   crate did. The Microsoft entry in `ProfileShape` names the nOAuth case: a
   tenant administrator's unverified, mutable `email`. The federated asymmetry
   is in `signon/src/flow_tests.rs` mod `brokered` - a social identity
   connects to whoever is signed in whatever its address, a
   customer-connection identity is placed by its own address and never joins
   the signed-in account, and connect is no way around enforcement.

6. **Two answers to an address nobody vouches for: a mailed code, or an
   account with no email**
   `signon/README.md` endpoint table (`/oauth/pending`,
   `/oauth/pending/{email,resend,confirm}`) and `DESIGN.md` §5: in process,
   Amazon, Facebook and Microsoft park a pending identity and finish on a
   mailed six-digit code, attempt-capped. Federated, there is no code step at
   all - `/sso/finish` creates a profile with `users.email` NULL and keeps the
   reported address only on the identity row, because an unvouched address on
   the account would let a later vouched sign-in merge into an account someone
   else created. `signon/src/broker.rs` header states the same rule in the
   code.

7. **`id_token` verification is where "from this IdP, for us, for this
   attempt" is decided**
   `signon/src/jwt.rs`: the key comes from the IdP's JWKS fetched over TLS
   from a configured URL, never from the token; `ACCEPTED` is asymmetric
   algorithms only, which closes the HMAC-with-the-public-key confusion and
   `alg: none`; `iss`, `aud`, `exp` and `nonce` are all required; 60 s leeway,
   a one-hour JWKS cache and a 60 s floor on refetching for an unseen `kid` so
   forged `kid`s cannot be turned into traffic at the IdP. One verifier serves
   Apple and every customer OIDC connection.

8. **A customer IdP is learned from discovery, pinned to the issuer named, and
   trusted only inside proved domains**
   `signon/src/oidc.rs`: the discovery document's `issuer` must equal the one
   it was fetched from (OIDC Discovery §4.3); endpoints must be https or
   loopback; token-endpoint authentication follows what the document says it
   accepts; RFC 9207 `iss` is checked when advertised; and a userinfo `sub`
   that disagrees with the `id_token` is refused so userinfo cannot graft
   another person's address onto the sign-in. `signon/src/sso.rs` adds the
   domain half - `valid_slug`, `domain_of`, and `PUBLIC_MAILBOX_DOMAINS`,
   refused outright because claiming one would hand the claimant every user of
   that mailbox provider. `signon/src/broker.rs` `BrokerIdentity` carries the
   consequence in its fields: `email_verified`, and `email_typed` which may
   create a profile at that address and never enter an existing one.

9. **SAML: every narrowing is a refusal, and the verifier is switched off**
   `signon/src/saml.rs` header is the accept/refuse list verbatim in
   structure: a signed `Assertion` or a signed `Response` holding exactly one,
   RSA-SHA256/512 over exclusive C14N, exactly one `Reference` to the signed
   element's own `ID`; refused are `DOCTYPE`, `EncryptedAssertion`, more than
   one `Assertion`, duplicate `ID`s, SHA-1, any other transform, and an
   IdP-initiated response. `KeyInfo` is ignored in favour of the configured
   certificates, and every value is read from inside the signed element
   located structurally - the signature-wrapping defence. `signon/src/c14n.rs`
   says why it is hand-written (no `xmlsec1` headers on the host) and what
   makes that acceptable, including the comment-merging rule that kills the
   `user@evil.com<!---->.victim.com` class. Status in the same header and in
   `signon/src/saml/tests.rs`: pending external review, tested against
   fixtures signed by an independent implementation and C14N compared with
   libxml2.

10. **The broker: a ticket only the starting browser can spend, on the site it
    was minted for**
    `signon/src/broker.rs`: `/sso/finish` redeems the ticket over the internal
    API with this site's own key plus the `ta_sso_bind` cookie the SSO service
    set when the sign-in started, so a ticket minted for another site or
    another browser is worthless; every refusal is the same
    `credential_error()` - DESIGN §4's uniform 401 reaching the SSO handlers -
    and the finish path is rate-limited per IP. `signon/README.md` endpoint
    table gives the three answers `/sso/finish` can give (`ok`, `no_profile`,
    `409` for a typed address that already has an account), and
    `/sso/discover` is asked by domain only.

11. **A federated site drops the providers it loaded itself, and nobody gets
    an account they did not ask for**
    `signon/README.md` §SSO: with a broker set, providers this process loaded
    from `OAUTH_*` are dropped, so no in-process provider path runs beside the
    service and around its switches; `signon/src/flow_tests.rs` has that as a
    named check. The second half is `/sso/create-profile` and `broker.rs`'s
    `CREATE_TTL_MIN`: a sign-in with no matching profile asks before one is
    made, the question stays answerable for a bounded window, the
    `registered_here` browser question comes before the token is spent, and
    cancelling creates nothing. `signon/src/sso.rs` `SsoRegistry` is the live
    configuration a snapshot is replaced in whole, never patched, so one
    request sees one coherent provider list.

12. **Cross-site POSTs: two exemptions by exact path, and `redirect_to` stays
    site-relative**
    `signon/src/routes.rs` `origin_guard`, `cross_site_post_allowed` and
    `is_one_click_unsubscribe`: the guard is belt to `SameSite=Lax` plus a
    JSON-only API, a missing `Origin` is allowed because that is not the
    attack, and exactly two paths are exempt - Apple's `form_post` callback
    and RFC 8058 one-click unsubscribe - matched by exact shape with a comment
    that it must never widen to anything under `/oauth`. A federated site
    receives no IdP posts at all. `safe_redirect` in the same file is the
    open-redirect rule and says why it matters here specifically: an open
    redirect on an endpoint that has just set a session cookie is a
    credential-leak primitive.

13. **What the cluster's own run verifies, and what it does not**
    `yt-cluster-lite/tests/labac/README.md`, `40_login.sh` and `host/src/main.rs`:
    a real OIDC provider (FerrisKey) in containers, and the smallest possible
    site mounting signon calls `signon::jwt::verify_id_token` against the
    provider's issuer, audience and JWKS, then refuses an unverified address
    and an account whose address signon has not verified. Three named refusals
    pass: text that is no token, a good token of another realm, and a token
    with one signature character changed - all `401 id_token`, one shape. And
    the honest limit, stated in the host's own review note: a script's
    password grant has no browser to bind to, so no nonce is asked; the
    redirect flow, `state`, PKCE and the nonce are covered only in
    `signon/src/flow_tests.rs` against a mock provider.

14. **Where the argument fails**
    Concedes, from the sources: no MFA or TOTP, deliberately not built
    (`DESIGN.md` §7); the SAML verifier is built and switched off pending an
    external review that no source records as having happened
    (`signon/src/saml.rs`); the typed-address fallback carries an accepted
    residual risk; the brokered flow's session cap, SCIM gate and enforcement
    live in a separate SSO service, not in signon, so a site that mounts only
    `sso-broker` inherits none of them by itself; and nothing in
    `yt-cluster/**` describes a cluster running such a service, so for a YT
    Cluster today this is a library with one test host, not an operated
    deployment. No figure or number in this chapter is measured - there is no
    sign-in latency, no JWKS cost, nothing R3 can price.

15. **What follows**
    The handoff the code already marks: `jwt::IdClaims.groups` and
    `saml::Assertion.attributes` carry `[labac]` tags in `signon/src/jwt.rs`
    and `signon/src/saml.rs` - what an identity provider says of a person is
    exactly what chapter 09's levels and chapter 10's mapping rules consume,
    and `release-notes/1.1.0.md` names `labac::remap` as the thing that runs
    at each sign-in. Chapter 11 then takes the subject to the three places
    enforcement can live, and chapter 19 is the end-to-end check this chapter
    only borrowed a third of.

## What no source provides

- No measurement of any kind. Nothing in any source times a sign-in, a JWKS
  fetch, a discovery fetch or a ticket redemption, so R3 cannot be satisfied
  for a single figure. The chapter has to be written with no numbers at all,
  which is unusual for this book and should be said once rather than papered
  over.
- No record that the SAML external review happened, was scheduled, or has a
  reviewer. Both signon/src/saml.rs and trust-atria-project/SSO.md §7 state it
  as a precondition; neither says anything about its status, and no file in
  signon or yt-cluster updates it. The chapter can only report the gate, not
  its state.
- No evidence the SAML SP was ever run against a real IdP. SSO.md §7 names
  Okta, Entra ID and Google Workspace as the switch-on condition; the only
  tests are fixture-based (signxml, libxml2). Nothing records an
  interoperability run.
- No OAuth2/OIDC/SAML standards text in the source material. The chapter needs
  RFC 6749, RFC 7636, RFC 9207, OIDC Core and Discovery, SAML 2.0 Core and
  XML-DSig cited from the standards themselves; the code cites clause numbers
  but does not quote them, and the plan's own Part 3 source-volume note
  already anticipated that standards background must be brought in.
- No SSO-specific threat model in prose. The takeover scenarios exist as
  one-line comments in oauth.rs, oidc.rs and jwt.rs (bare-address linking,
  nOAuth, signature wrapping, HMAC confusion, login CSRF, open redirect after
  a session cookie). A chapter on invariants needs them laid out as a model;
  chapter 01's threat model is about the cluster's nodes, not an identity
  edge.
- No stated rule for how an IdP session's lifetime relates to a cluster
  session's. The labac host's own review note says the id_token signs the
  person in for as long as it lasts (five minutes at FerrisKey); the
  per-connection session cap exists only in the separate SSO service. No
  source states what a YT Cluster deployment should do.
- No figure source for the brokered flow. The only topology drawing is the
  ASCII diagram in trust-atria-project/SSO.md, which is another product's
  hostnames and process names and cannot be reproduced; a figure for this
  chapter has to be drawn from the mechanism, with generic names.
- No operator-facing guidance for a cluster: which providers a cluster
  operator would register, where credentials live in a cluster (SecretKV,
  chapter 05, is never connected to OAUTH_* in any source), or how the SSO
  service would be deployed beside ytserv. The only registration checklist is
  another product's, one-off and dated.
- No DPoP, token binding or sender-constrained token material, although the
  part's source-volume note in PLAN.md lists DPoP as background Part 3 needs.
  Nothing in signon implements or mentions it.

## In the contract, in no source read

- The row's "Main sources" column is incomplete and should be corrected rather
  than written around. `signon/README.md` §SSO is about 1.6 K and names no
  flow steps at all; it points the reader at DESIGN.md §5, which gives
  per-provider notes and the 2026-10 additions but no callback sequence. "The
  flows" exist only in code - `oauth.rs`, `oidc.rs`, `jwt.rs`, `saml.rs`,
  `c14n.rs`, `broker.rs`, `routes.rs` - and in `trust-atria-project/SSO.md`,
  which the plan does not name and R4's table does not classify.
- "The security invariants every handler upholds" is DESIGN.md §4, and §4 is
  almost entirely about the email, password and session handlers: the uniform
  401, the mail-relay 503, CF-Connecting-IP and CLIENT_IP_KEY, the cookie
  attributes, the signon_browser cookie. Those belong to chapter 06, not here.
  The SSO-specific invariant list does exist, but as the "Security invariants"
  section of trust-atria-project/SSO.md - another product's internal planning
  document. Either the thesis narrows to the SSO handlers' own invariants
  (which the code states, handler by handler) or the sources column has to
  admit SSO.md.
- Nothing supports SSO at the cluster's own edge. ytproxy takes signon's labac
  token or a PostgreSQL password, never an IdP assertion; the sign-in happens
  in a site that mounts signon. A reader who finishes a chapter titled this
  way expecting to configure OAuth2 against ytserv or ytproxy would be wrong,
  and no source offers the configuration they would look for.
- The broker's deployment status cannot be stated for YT Cluster. SSO.md's own
  status line is "built, not yet deployed" and refers to another product's two
  sites and its own SSO service; `signon 1.2.0` is "not published yet".
  Nothing in yt-cluster/** mentions an SSO service, a broker or a ticket. The
  chapter can say shipped-in-the-crate and tested; it cannot say deployed, and
  must not imply a cluster runs one.
- MFA is absent from the thesis but cannot be absent from the chapter.
  DESIGN.md §7 records TOTP as deliberately not built, with the schema leaving
  room. A Part 3 chapter about signing people in that never says so would let
  a reader finish believing otherwise, which R2 forbids - so this is a thesis
  omission, not a source gap.
- SCIM 2.0 provisioning and deprovisioning, enforcement across sign-in paths,
  and the per-connection session cap are real and built, but live in the
  separate SSO service and are documented only in SSO.md §§4, 8. They are not
  signon's, they are not YT Cluster's, and the plan's thesis does not reach
  them. Recommend they stay out of this chapter and be named once as the
  service's half, not summarised.

## On the sources

Read in full or in the relevant part: `signon/README.md` (42.0 K; §SSO at line
643 is only ~1.6 K, the endpoint table at 67-169 carries the `/oauth/*` and
`/sso/*` surface, §Architecture at 15 carries the four-step framing),
`signon/DESIGN.md` (17.7 K; §2 Decisions, §3 what it adds, §4 Security
invariants, §5 OAuth2/SSO, §7 Deliberately not built), `signon/Cargo.toml`
[features], `signon/release-notes/1.1.0.md` and `1.2.0.md`,
`signon/version.md`. Code read as ground truth for the flows, since the prose
does not contain them: `src/oauth.rs` (33 K, provider table, state and PKCE
rules), `src/oidc.rs` (10.9 K, read end to end), `src/jwt.rs` (15.6 K, header
and ACCEPTED), `src/saml.rs` (23.5 K, header and settings), `src/c14n.rs`
(22.8 K, header and test names), `src/broker.rs` (36 K, header,
BrokerIdentity, finish path), `src/sso.rs` (4.8 K, read in full),
`src/routes.rs` (87.8 K, origin_guard, cross_site_post_allowed, safe_redirect,
oauth_start), `src/flow_tests.rs` (94 K; 42 async tests, of which 6 cover the
in-process provider path and 17 the brokered half in mod `brokered`),
`src/saml/tests.rs` (11 tests, including a 12-case attack table and the
comment-in-NameID case), `src/c14n.rs` tests (5, one against libxml2).
Cluster-side sources: `yt-cluster/arch1_22.md` (37.4 K) is the only yt-cluster
document that mentions signon at all; its lines 174-215 carry the author's
four-step architecture and the `[done]` status marks.
`yt-cluster-lite/tests/labac/` is the one place the cluster's own test suite signs
a person in at a real identity provider: `README.md`, `40_login.sh` and
`host/src/main.rs` (which calls `signon::jwt::verify_id_token` with no nonce,
and says in a dated review note why). `vkrinitsyn.github.io/yt/pillars.md` has
no pillar about SSO, OIDC, SAML or identity - grep returns nothing - so this
chapter has no pillar to anchor to and the plan's row does not claim one.  Two
R4 flags for the author, both needing a decision before step 2 writes the
chapter. First: `trust-atria-project/SSO.md` (69.6 K) is the broker's real
specification - the end-to-end sign-in, the callback check order, §7 SAML, §8
SCIM, a 14-item \"Security invariants\" list and a 19-case test inventory.
`signon/src/saml.rs` cites it by name ("SSO.md §7"), so it is the upstream of
code the book describes. But it is another product's internal planning
document: Trust Atria branding, real hostnames, two site names,
environment-variable names, plan gating, a GitHub project-board link, dated
decision logs, and a status line reading "Built 2026-10-05, not yet deployed".
R4's table does not classify this repository at all. The skeleton above uses
it only where signon's own code states the same mechanism, and never cites it
for a section's backing; if the author classifies it as
internal-mechanism-only, the chapter stands as outlined. Second: SSO.md still
calls the crate `user_mgmt`, its pre-rename name, so any quotation would need
the R1 treatment.  One naming caution: the site repository holds no abridged
copy of these - `vkrinitsyn.github.io` has nothing under a `signon/` path - so
unlike Part 4's rppd and etcd there is no wrong-file trap here. Nothing was
read from `signon/priv.key`, `fixture_keys.rs` or any certificate;
`src/testing.rs` was read only for what the feature exposes, and the test keys
themselves are not in the book.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Аутентификация - первый из четырёх шагов, и заканчивается он субъектом
2. Три развёртывания в одном крейте, выбор - флагом сборки
3. Один поток authorization code и таблица вместо модуля на каждого провайдера
4. `state` одноразовый и серверный, а верификатор PKCE не хранится нигде
5. Что может присоединиться к существующей записи: подтверждённый адрес - и
   никогда личность от корпоративного подключения
6. Два ответа на адрес, за который никто не поручился: код по почте или запись
   без адреса
7. Проверка `id_token`: единственное место, где решают «от этого IdP, для нас,
   для этой попытки»
8. IdP заказчика: узнан из discovery, привязан к заявленному issuer и доверен
   только внутри подтверждённых доменов
9. SAML: каждое сужение - это отказ, и проверяющий код выключен
10. Брокер: билет, который потратит только начавший браузер и только на том
    сайте, для которого он выписан
11. Федеративный сайт выбрасывает своих провайдеров, и никому не достаётся
    незапрошенная учётная запись
12. Межсайтовый POST: два исключения по точному пути, и `redirect_to` только
    относительный
13. Что проверяет собственный прогон кластера, а что нет
14. Где аргумент не работает
15. Что дальше
