---
published: false
---

# 5.10 JWT against DPoP - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **A bearer token, and the single assumption under it**
   Settles the vocabulary before the product appears: RFC 7519 fixes the
   token's shape (header, claims, signature) and RFC 6750 the bearer usage
   rule - possession is the whole proof, so a copy is as good as the original,
   and every mitigation after that is about shortening the window or narrowing
   where the copy can be read. Source: standards (RFC 7519, RFC 6750, RFC
   8725).

2. **The console's session is a cookie, not a header**
   Settles what yui actually holds: a JWT (`aud: ytui`, the login `u`, the
   group `sub`, `exp` one hour - `TOKEN_LIFE_SECS = 3600`) signed HS256 with a
   purpose-derived key, carried in an encrypted private cookie named
   `Authentication`, HttpOnly, `Secure`, `SameSite=Strict`, seven-day max age,
   and re-issued by the refresh route which re-reads the group now and never
   trusts the token's. No script reads it and no `Authorization` header
   carries it. Source: `ytcluster_ui/src/ytc/auth.rs` (`Claims`, `new_token`,
   `refresh_token`, cookie build), `src/ytc/config.rs` (`ALGORITHM`,
   `purpose_key`, `SESSION_COOKIE`).

3. **Where a bearer token is unavoidable: the path through the database**
   Settles that the console is not the only client and the others cannot prove
   anything: a person reaches a node through ytproxy with signon's labac token
   from `GET /labac/token` - as the password of a login over TLS only, because
   it travels in clear text, or `SET labac.token` in a pooled session - eight
   hours unless set and thirty days at most, refused (28000) once the
   subject's version moves. `psql` can hold a token and cannot sign; that is
   the whole reason this chapter has two answers rather than one. Source:
   `signon/README.md` §LABAC (the token, `issue`/`current`),
   `ytproxy/README.md` §Subjects, `yt-cluster/arch1_22.md` §6.

4. **Proof of possession, as RFC 9449 defines it**
   Settles the standard against which the implementation is then read: a proof
   JWT with `typ: dpop+jwt` and the public key in its own header, the claims
   `htm`, `htu`, `iat`, `jti` and `ath`, the access token bound to the key's
   thumbprint through `cnf.jkt`, the `DPoP` authorization scheme in place of
   `Bearer`, and the server-issued nonce. Each element exists to answer one
   thing, and that mapping is what the next sections check the product
   against. Source: standards (RFC 9449); RFC 8705 named as the other
   sender-constraining option.

5. **What yui signs, field by field**
   Settles the shipped mechanism: the page makes an RSA-2048
   RSASSA-PKCS1-v1_5/SHA-256 key pair with Web Crypto, non-extractable and
   held only in page memory; the public JWK goes once with the login body
   (`dpop_key`), and login and register themselves carry no proof; every later
   request carries `DPoP: <proof>` with `htm`, `htu`, `iat`, `jti`; the server
   checks the signature against the JWK it stored for that login and not the
   one in the proof's header, which is the detail that makes the check mean
   anything. Source: `ytcluster_ui/web/src/dpop.ts`, `web/src/api.ts` (`send`,
   `login`), `src/ytc/auth.rs` (`DPoPClaims`, `verify_dpop_key`,
   `authenticate`).

6. **A proof is bound to the target the client sent**
   Settles where proof-of-possession implementations usually break -
   normalisation. The router reads `/auth/` as `/auth`, so the target as sent
   is kept separately (`SentTarget`, `sent_target`) and the proof is compared
   against path and query as sent, while `htu_target` strips the origin and
   the fragment from the proof's own claim. Both halves are covered by yui's
   own unit tests. Source: `ytcluster_ui/src/ytc/http.rs` (`SentTarget`, the
   trailing-slash test), `src/ytc/auth.rs` (`htu_target`,
   `a_dpop_target_is_the_full_path_with_its_query`).

7. **One proof, one request**
   Settles replay, defect first: the UI's own audit recorded a stage at which
   `jti` was parsed and never checked, so a captured proof was reusable inside
   its time window; the shipped code now keeps each `jti` with its `iat`,
   accepts an `iat` within 30 s either way, drops entries after 60 s and
   refuses a second use with 401. The test asserts all three refusals - a
   replay, another query, an old `iat`. Source: `ytcluster_ui/src/ytc/auth.rs`
   (`DPOP_SEEN`, `verify_dpop_key`,
   `a_dpop_proof_is_bound_to_its_query_and_used_once`),
   `ytcluster_ui/vue-plan.md` §4.1 for the earlier state.

8. **Which threat each mechanism answers**
   The table the chapter exists to produce: a token in a log or a browser
   history, a token read by injected script, a request forged from another
   origin, a replayed request, a token copied off a shared workstation, a
   proxy that keeps headers - set against the encrypted HttpOnly cookie,
   `SameSite=Strict`, TLS, the one-hour expiry, the proof and the `jti` set.
   Each cell says which mechanism refuses it and which does not. Source: the
   mechanisms of the three sections above, read against RFC 9449 §Security
   Considerations and RFC 6750 §Threat Mitigation.

9. **Proof of possession needs a secure context**
   Settles a deployment constraint that is easy to meet and fatal to miss: the
   key pair comes from `crypto.subtle`, which a browser exposes only over
   HTTPS or on localhost, and the client says exactly that when it is absent;
   yui serves TLS itself with rustls on the certificate in its instance
   config, and a console put behind plain HTTP has no key pair, therefore no
   proof, and silently keeps only the cookie. Source:
   `ytcluster_ui/web/src/dpop.ts` (`generateKeypair`),
   `ytcluster_ui/src/http.rs` (`tls_config`), `ytcluster_ui/README.md` §The
   web UI.

10. **The key is registered per login, in memory**
    Settles the scope and lifetime of the binding, and names it as the design
    question the product has open rather than as a finished story: the
    registered JWK is held per login in the process, dropped at logout and at
    restart; a second browser's login replaces the first key; and where no key
    is registered the check does not run at all, which is what keeps an older
    client working. Whether the binding should be per session and whether it
    should survive a restart is recorded as undecided. Source:
    `ytcluster_ui/src/ytc/auth.rs` (`DPOP_KEYS`, `verify_dpop` early return,
    `logout`), `ytcluster_ui/vue-plan.md` §§4.1, 7, 8 (behaviour and the open
    decision, described not quoted - R4).

11. **A verifier that cannot mint**
    Settles why the signing algorithm is a boundary question and not a
    cryptography preference: yui's own session is HS256, where the holder of
    the key can make tokens as well as check them, which is acceptable only
    because the issuer and the checker are the same process; signon's labac
    and service tokens take an EC P-256 key in PEM and become ES256, so
    ytproxy holds the public half in `token_key_file` and can verify without
    being able to issue - and the algorithm is the key's, never the token's,
    which is the rule that closes the substitution class RFC 8725 is about.
    Source: `signon/README.md` §Keys and what the tables keep (1.2.0),
    `ytproxy/README.md` §security `token_key_file`,
    `ytcluster_ui/src/ytc/config.rs` (`ALGORITHM`), standards (RFC 8725).

12. **What an operator console actually needs**
    The chapter's verdict, derived and labelled as derived: the browser
    console needs both - a cookie-bound session because a header-borne token
    is readable, and a per-login proof because a cookie alone is replayable;
    `ytctl`'s console needs neither, since its access check is the app key and
    it talks to the database directly with no token and no network surface; a
    program takes a service account - client credentials, an API key or a
    PostgreSQL password; and `psql` gets a bearer token whose only mitigations
    are TLS, a short TTL and version invalidation. Source:
    `ytcluster_ui/vue-plan.md` §4.3 (the two tools compared),
    `yt-cluster/ytctl/workflow.md` §W8, `signon/README.md` §Service accounts,
    `ytproxy/README.md` §Subjects.

13. **Where the argument fails**
    The real concessions: nothing here is covered by the public test estate -
    the checks are yui's own unit tests and `yt-cluster-lite/tests` has none for
    the UI, so no claim in this chapter carries a tested tag; this is
    DPoP-shaped rather than RFC 9449 conformance, with no `cnf.jkt` binding,
    no `ath` (there is no bearer token to hash), no server nonce and no `DPoP`
    authorization scheme; the proof key is RSA-2048 with PKCS#1 v1.5 rather
    than an EC key; the replay set is per process, so a restart or a second
    instance forgets what it has seen; and the thing proof of possession
    cannot do is protect the operator from the service they signed in to,
    because the enforcement point can always act as the person. Source: the
    code cited above, the absence of UI checks in `yt-cluster-lite/tests/`,
    `yt-cluster/secrets.md` (the merged review's note that DPoP does not guard
    the person from the enforcement point).

14. **What follows**
    Hands over the three chapters that use this one's vocabulary: approvals as
    a modelled process, where a queue entry signed like a JWT or a DPoP proof
    - signer, groups, step, times, a replay id, a payload hash - is specified
    and not built; LABAC in the interface, where the token's claims decide
    what a user may see and the UI is explicitly not the thing that decides;
    and audit, which records the acts these tokens authorise. Source:
    `ytcluster_ui/TODO.txt` §flows (design), PLAN §4 Part 5 rows 11-13.

## What no source provides

- No measurement of any kind. Nothing anywhere prices proof of possession: no
  figure for the browser's RSA-2048 signing cost per request, none for
  server-side verification, none for the added bytes per request. A chapter in
  this book's style wants one number here and there is none; it would have to
  be measured or declared absent.
- No public test coverage. `yt-cluster-lite/tests` contains no UI, auth or DPoP
  check at all (grep over its markdown: none). The only evidence is yui's
  in-repo unit tests, so under R2 nothing in this chapter can be tagged
  tested, only shipped plus unit-tested.
- No written threat model. The chapter's central table (which threat each
  mechanism answers) has no source document behind it; PLAN §Source volume
  already notes Part 3 needs a threat model written, and this chapter depends
  on the same missing artifact.
- No key lifecycle for the registered JWK. Nothing covers rotation, revocation
  of a single browser's key, or an administrator ending one device's binding;
  the only operations found are register at login and drop at logout or
  restart.
- No account of what a 401 does to the operator in practice. The client's
  unauthorized handler and the status-code routing exist, but no source
  describes the recovery path an operator sees when a proof is refused
  mid-task.
- No screenshots. Step 4 for this part calls for real UI screenshots, and the
  sign-in and refused-proof screens are not captured anywhere in the
  repositories read.
- mTLS-bound tokens (RFC 8705) are the alternative this system is unusually
  well placed to use, since nodes already hold certificates from the cluster's
  own CA (pillar 23), but no source considers it for the console; any
  comparison is the book's own and must be labelled derived.

## In the contract, in no source read

- `arch1_22.md`, named in the plan as a main source, carries no
  bearer-versus-proof material. Its only token content is the labac JWT (the
  subject's id and version, the etcd key that invalidates a stale one) and the
  SQL-rewrite path. The plan's source row for this chapter should be corrected
  to `ytcluster_ui/src/ytc/auth.rs`, `web/src/dpop.ts`, `web/src/api.ts`,
  `src/ytc/http.rs`, `ytcluster_ui/vue-plan.md`, `signon/README.md` and
  `ytproxy/README.md`, with `arch1_22.md` demoted to the labac-claims
  reference.
- "Which one an operator console needs" is asserted by no document. No source
  states a verdict; it is derived from the two consoles' actual surfaces (yui
  over HTTP with a cookie, ytctl over a database connection with the app key).
  The chapter must carry it as derived, and it is a VERIFY entry for the
  author.
- Any conformance statement about RFC 9449 is derived. No source assesses the
  implementation against the RFC; the gaps listed in "Where the argument
  fails" (no `cnf.jkt`, no `ath`, no nonce, no `DPoP` scheme) are my reading
  of the code against the standard, not a claim any document makes.
- Proof of possession for a person's token through ytproxy is design, not
  code. `secrets.md` describes ytproxy holding "a JWT bound to the client by
  DPoP" from the signon login, but signon's sources contain no DPoP, no `cnf`
  and no `jkt` anywhere (grep over `signon/src`: none). The chapter must say
  the sender-constrained person token does not exist yet, and the shipped
  alternative is the rls mode's claims through `yt_session_enter`, which
  carries no token at all.
- No release-notes entry establishes DPoP as a released feature. yui's 0.4.0
  notes do not mention it; the mechanism is in the shipped source, ported from
  the removed Ext JS UI. Status is "in the shipped code, unit-tested", not
  "announced in a release".
- Password hashing is stated two ways by two sources and only one is current:
  `ytctl/workflow.md` §W8 says SHA3-512 with a salt, while the code hashes
  with Argon2id and re-hashes a legacy SHA3 hash at the next successful login.
  If the chapter touches passwords at all it must cite the code and flag the
  doc as stale; better, leave passwords to ch. 09 and keep this chapter on
  tokens.

## On the sources

Read in full or in the relevant part: `cap/PLAN.md` §4 Part 5 and the
editorial rules; `cap/p5/00-part.md`; `cap/p5/10-jwt-against-dpop.md` and
`10_status.md` (stubs); `cap/p1/16-consistency-as-configuration.md` (headings,
and `ru/p1/16` for the canonical Russian section names «Где довод не работает»
and «Что дальше»); `cap/p4/01-the-glue-moved-into-the-database.md` in full, as
the model for publishing a subsystem's own contract. Primary technical ground
truth: `ytcluster_ui/src/ytc/auth.rs` (1,562 lines - `Claims`,
`TOKEN_LIFE_SECS`, the private `Authentication` cookie, `authenticate`,
`DPoPClaims`, `htu_target`, `DPOP_SEEN`, `verify_dpop`/`verify_dpop_key`,
`login`, `logout`, `refresh_token`, and the three DPoP tests),
`src/ytc/config.rs` (`ALGORITHM = HS256`, `purpose_key`), `src/ytc/http.rs`
(`SentTarget`, `sent_target`, the trailing-slash test, `tls_config`),
`web/src/dpop.ts` (64 lines, the whole client), `web/src/api.ts` (`send`,
`login`), `ytcluster_ui/README.md`, `ytcluster_ui/TODO.txt` §flows,
`ytcluster_ui/vue-plan.md` §§4.1-4.4, 6.1, 7, 8,
`ytcluster_ui/release-notes/0.4.0.md`; `signon/README.md` §§Architecture,
Without a browser, LABAC, Service accounts, Keys and what the tables keep,
Tests; `ytproxy/README.md` §security and §Subjects; `yt-cluster/arch1_22.md`
(labac JWT, security modes) and `yt-cluster/ytctl/workflow.md` §W8;
`yt-cluster/secrets.md` (the two DPoP mentions only);
`vkrinitsyn.github.io/yt/pillars.md` (23, 24, 25). Checked for absence: `grep
-i dpop` over `signon` markdown and `src` - none; over `yt-cluster-lite/tests`
markdown - none, so the public test estate covers nothing in this chapter. Two
R4 judgements the author should settle before this chapter is written. First,
`secrets.md` §Findings and the G-table are "mechanisms only": the chapter's
one use of that file is the merged review's note that DPoP does not guard a
person from ytproxy, which is a design position rather than a weakness, and
the fixed G30 entry is deliberately left out. Second,
`ytcluster_ui/vue-plan.md` is an internal design document, so its finding
table and open-decision list are described as shipped behaviour and an
undecided design point, never quoted, with no owner names or deliberation
dates - but the behaviour itself (the registered key is per login, in memory,
and a restart means the check cannot run until each login registers again) is
a disclosure the author may prefer to narrow, and section 10 is where it sits.
Terminology for the Russian edition: JWT, DPoP, HS256, ES256, RS256, cookie,
`jti`, `htu`, `htm`, `iat`, `cnf.jkt`, `ath` stay as identifiers per R8,
glossed on first use («подтверждение владения (DPoP)»).

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Токен-носитель и единственное допущение под ним
2. Сессия консоли живёт в cookie, а не в заголовке
3. Где носитель неизбежен: путь через базу
4. Подтверждение владения, как его определяет RFC 9449
5. Что подписывает yui: поле за полем
6. Доказательство привязано к цели в том виде, в каком её отправил клиент
7. Одно доказательство - один запрос
8. На какую угрозу отвечает каждый механизм
9. Подтверждению владения нужен защищённый контекст
10. Ключ регистрируется на логин и живёт в памяти процесса
11. Проверяющий, который не может выписать токен
12. Что действительно нужно консоли оператора
13. Где довод не работает
14. Что дальше
