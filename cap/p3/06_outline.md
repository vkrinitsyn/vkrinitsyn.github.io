---
published: false
---

# 3.06 Identity: `signon` - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **`signon` is a crate, and it solves half the problem**
   Settles what the subsystem is before anything is claimed of it: a Rust
   crate a back office mounts (`signon::router`, `signon::migrate`,
   `AccountState`), not a service; each site keeps its own database and no
   identity is shared between sites; it depends on nothing - `etcds` depends
   on signon, never the reverse. And the division the rest of Part 3 is read
   against: authentication in signon, authorization in the services (ytproxy's
   rewrite, RLS against `labac.ids()`, an etcd server's key ranges). Status in
   the sentence: 1.1.0 shipped 2026-11-22, 1.2.0 'Not published yet', the LLM
   guardrail 'described here, built later' and therefore **Design**. Sources:
   `signon/README.md` §Architecture and §Using it; `signon/DESIGN.md` preamble
   and §2; `signon/release-notes/1.1.0.md`, `1.2.0.md`.

2. **An account is one row, and both of its halves are optional**
   The `users` row is the whole account: `email` nullable and UNIQUE (an
   account made from a brokered sign-in whose provider vouched for no address
   has none and can never be found by address, yet reads `email_verified =
   true` because nothing is waiting), `password_hash` nullable (SSO-only
   accounts never set one), `suspended` as a flag read per request rather than
   baked into a token. Why NULL is the right answer rather than a placeholder
   address: an unvouched address on `users.email` would let a later vouched
   sign-in merge into an account someone else created. Sources:
   `signon/schema.yaml` `users` column descriptions; `signon/DESIGN.md` §5
   (the no-email rule); `README.md` §Endpoints `/me`.

3. **argon2id at the crate's defaults, and a password policy that is length
   and nothing else**
   Settles the hashing and the policy, and why neither carries a tuned number:
   `Argon2::default()` with a per-password `SaltString` because the crate's
   defaults track OWASP guidance and pinned local numbers would only stop
   tracking them; policy is 8 to 256 characters plus 'not equal to the email',
   with composition rules refused on NIST SP 800-63B grounds and the 256 cap
   present because argon2 cost is linear in input length, so an unbounded
   field is a free denial of service. Also the one class of auth message that
   is deliberately specific - a rejected *new* password says why. Sources:
   `signon/src/password.rs` (`MIN_LEN`, `MAX_LEN`, `check_policy`, `hash`,
   `verify`); `signon/DESIGN.md` §2.

4. **One answer for every rejection**
   The enumeration contract stated as a contract, not a feature: `/register`
   answers the same `201` and the same body whether or not the address was
   taken; `/verify/resend` and `/password-reset/request` always `200`; every
   credential failure - no account, wrong password, unverified, suspended, bad
   token - is one `401 {"error":"invalid credentials","code":"SO-E001"}`. The
   timing half: `login` verifies against `password::dummy_hash()`, a real hash
   computed once per process and never matched, so an unregistered address is
   not measurably faster. And the hardest case - with `Mailer::is_healthy`
   failing, the three mail-sending endpoints answer `503` to *every* caller,
   checked before any per-address lookup, because a `503` that appeared only
   for addresses that would really have triggered a send would leak exactly
   those during an outage. Sources: `signon/DESIGN.md` §§1, 4; `README.md`
   §Endpoints and §Languages and codes; `src/password.rs`.

5. **Sessions are rows, and the cookie is not one of them**
   Opaque DB-backed sessions instead of JWT, and the three properties that
   follow: the cookie is 32 random bytes and `sessions.token_hash` holds only
   its sha256 hex, so reading the table yields no usable cookie; `sessions.id`
   is a separate uuid used for listing and revoking; `via` records how the
   session was established (`password`, `verify`, `reset`, `oauth:<provider>`,
   `sso:<connection>`) so exactly the sessions one connection minted can be
   ended. Revocation is the point: password change and reset revoke every
   other session, `GET /sessions` lists with the current one flagged, `DELETE
   /sessions/{id}` is scoped to the caller in SQL. The numbers: 30-day
   `session_ttl`, an hourly `spawn_housekeeping` sweep of expired rows,
   cookies `HttpOnly`, `SameSite=Lax`, `Secure` (droppable only by
   `INSECURE_COOKIES=1` for local plain HTTP). JWT is named and refused: it
   would put `verified` and `roles` in a blob still valid after suspension.
   Sources: `signon/schema.yaml` `sessions`; `DESIGN.md` §§2, 3.1, 3.2;
   `src/config.rs` (`session_ttl`), `src/lib.rs` (`spawn_housekeeping`),
   `src/current_user.rs`.

6. **No secret is compared in application code**
   The invariant that removes a whole class of timing and race bugs rather
   than mitigating it: link and session tokens are looked up *by their own
   hash*, so there is no Rust-side comparison to time; verify and reset tokens
   are checked and spent in one statement (`UPDATE ... WHERE token = $1 AND
   used = false RETURNING ...`), so no window exists between validating a
   token and consuming it; the short code is matched inside the same guarded
   `UPDATE` that spends it. The single stated exception is `CLIENT_IP_KEY`, a
   configuration secret compared with `token::constant_time_eq` over sha256 of
   both sides so the length does not leak either. Sources: `signon/DESIGN.md`
   §§1, 4; `signon/schema.yaml` `password_resets` description; `src/token.rs`.

7. **A mailed code the database cannot read, and the key it takes from the
   cluster**
   The 1.2.0 change and the chapter's one direct tie back to chapter 05: with
   a host data key of 32 bytes or more (`Config::with_data_key`, in YT from
   the cluster's secret store), a mailed six-digit code is stored as
   `HMAC-SHA256(data key, H1)` where the page itself computes `H1 =
   hex(SHA-256("signon-code/1|" + salt + "|" + code))` - salt the address for
   a verification code, the token's hash for a pending sign-in - and the PKCE
   verifier is derived from the data key and the OAuth state rather than
   stored at all. Status stated: without a data key both paths still work, the
   code as its unkeyed hash and the verifier as it is, said once in the log,
   and 1.2.0 is **not published yet**. Sources: `signon/README.md` §Keys and
   what the tables keep (1.2.0); `src/config.rs` `data_key`,
   `src/code_hash.rs`; `signon/schema.yaml` `users.verify_code`;
   `release-notes/1.2.0.md`.

8. **What the schema keeps, and the one secret kept in the clear**
   The contract item 'what the tables keep', table by table, from the schema's
   own column descriptions: `users`, `user_identities` (a row per linked
   provider, so one account can hold several - which two nullable `oauth_*`
   columns cannot express), `password_resets`, `sessions`,
   `roles`/`user_roles` (grants read per request so revocation is immediate),
   `auth_events` (append only, never a password or a token - chapter 18 reads
   it), `oauth_states`, `pending_identities`, `user_browsers`, `subscribers`,
   `mail_log`. What is kept hashed and what is not: `verify_token_hash` and
   `token_hash` are sha256 of a value never stored, and `unsubscribe_token` is
   the one secret stored in the clear - forced, not sloppy, because a link in
   mail sent long ago has to keep working and all it can do is turn that mail
   off. Also recorded against a person: `signup_ip`, `last_login_ip`,
   `last_login_at`. Sources: `signon/schema.yaml`; `README.md` §Schema;
   `DESIGN.md` §§3.3, 6.

9. **The origin guard, and a browser mark that is not a boundary**
   Two things that look like security and are priced differently. The origin
   check on state-changing requests is explicitly belt-and-braces -
   `SameSite=Lax` plus a JSON-only API already blocks a cross-site form post,
   which cannot set `Content-Type: application/json` - and exists because an
   allow-list (`ALLOWED_ORIGINS`, defaulting to `APP_BASE_URL` alone) is one
   line of middleware and removes the argument; it has exactly two exemptions,
   Apple's `form_post` callback carrying our single-use state and the RFC 8058
   one-click unsubscribe, and nothing else. `signon_browser` is the
   counter-example: a 400-day random HttpOnly host-only cookie whose hash and
   the accounts it touched live in `user_browsers`, used only to ask before a
   second sign-up from one browser (`409 registered_here`), decided by the
   cookie alone so it cannot tell a new address from a taken one - and the
   source calls it a nudge, not a security boundary. Sources:
   `signon/DESIGN.md` §4 and §5 (the exemptions); `README.md` §Endpoints
   `/register`, §`signon_browser`, §Environment; `src/routes.rs`
   (`BROWSER_COOKIE_DAYS`).

10. **Who the caller is, and the limits that depend on the answer**
    Every per-address limit rests on one question - which address is the
    client's - so the chapter settles it first: the tunnel's
    `CF-Connecting-IP`, unless the site's Worker vouches for another with
    `CLIENT_IP_KEY`, in which case `X-Client-IP` replaces it for limits,
    sessions, audit rows and the recorded sign-up address; a forwarded header
    without the right key is stripped, because the tunnel hostname is public.
    Without this a Worker forwarding to another zone makes every visitor the
    Worker's own address and every per-address bucket one global bucket. Then
    the budgets themselves, with their windows: register 10 per IP and 3 per
    address an hour, login 30 per IP and 10 per address in five minutes
    (shared with `api::sign_in`), mail 10 and 3 an hour, code submission 20
    per IP in five minutes, plus the narrower 60-second per-account resend
    cooldown and a 5-attempt cap on the six-digit code, which a 32-byte token
    does not need. Sources: `signon/DESIGN.md` §§3.5, 4; `README.md`
    §Environment; `src/routes.rs` constants, `src/api.rs`, `src/config.rs`
    (`resend_cooldown`, `max_verify_attempts`).

11. **One check per request would be one replicated write**
    The one place signon reasons about living inside this book's cluster, and
    the chapter's reason for being in Part 3 rather than an appendix.
    `signon::api` serves callers that are not browsers - an etcd server's Auth
    API first - over the same accounts and sessions: `api::sign_in` applies
    `/login`'s limits and refusals and returns `SignedIn { token, user_id,
    expires_in }` with no cookie, `via` is stored on the session (`etcd`) so
    `revoke_sessions_via` ends them all at once, and `api::identity` writes
    `last_seen_at` at most once a minute (`TOUCH_EVERY`) for the stated reason
    that a caller checks per request and a replicated database would otherwise
    carry a write per request. Beside it, the degradation rule: the tables
    stay in the site's database, and with PostgreSQL not answering or a
    feature's tables absent, a TOML file serves the role mappings while the
    other table operations are skipped. Sources: `signon/README.md` §Without a
    browser and §Architecture; `src/api.rs` (`TOUCH_EVERY`);
    `yt-cluster/arch1_22.md` decision on signon's tables and the file fallback
    (mechanism only).

12. **What this design deliberately avoids**
    The second half of the chapter's contract, in two registers. The mistakes
    refused by name as classes, not as a history: passwords under an unsalted
    fast hash; a signing key as a source literal; a unique index over (login,
    password), which leaks 'someone already has this password' as an insert
    failure; an enum discriminant read through an unsafe pointer cast; and
    token claims carrying `verified` and `roles`, so a suspension takes effect
    only when the token expires. Then what is **Not built**, each with its
    reason: MFA/TOTP (no site asks yet; a column can be added when one does),
    account deletion and soft-delete columns (no product has the feature, and
    unused `deleted_on` columns are how an older schema ended up with six),
    per-account notification channels with proof of ownership, translated
    frontends (the API and the mail are in six languages, the web components
    are English), and cross-site SSO, refused on the grounds that two sites
    are two products with two customer sets. Sources: `signon/DESIGN.md` §§1,
    2, 7; `README.md` §Languages and codes.

13. **What is tested, and from where**
    R2 applied to the whole chapter, and the section that concedes the most.
    `cargo test` covers the pure logic only - token shapes, the password
    policy, the rate-limiter window, redirect validation, email normalisation,
    mail-template contents, the PKCE challenge, the provider registry. The
    request path is exercised two ways, neither of them a public artifact: a
    41-check smoke script that drives a *running* service over HTTP and reads
    the verification, reset and subscription links back out of its log, which
    belongs to the site and is not in this repository; and
    `src/flow_tests.rs`, the real router in-process against a scratch Postgres
    (`SIGNON_TEST_DB`), skipped with a note where there is none, covering
    sessions, the welcome, the `registered_here` question and the
    forwarded-address rule. Signing fixtures and keys are generated on first
    run and never checked in. So the honest tag for this chapter is
    **Shipped**, not **Tested** in this book's sense: no check in
    `yt-cluster-lite/tests/` exercises an account path. Sources: `signon/README.md`
    §Tests; `src/flow_tests.rs`, `src/fixture_keys.rs`.

14. **Where the argument fails**
    Real concessions, each from the source itself. (1) The rate limiter counts
    *within one process* and says so: run signon in more than one process -
    the obvious shape in a multi-node cluster - and the effective
    credential-stuffing budget multiplies by the instance count; moving the
    counters to Postgres or Redis is named as the fix at that point, and is
    not done. (2) It also fails open on a poisoned mutex, deliberately. (3)
    The enumeration guard holds only while the mail relay is healthy and the
    uniform `503` is what carries it; a relay that is up but silently dropping
    is outside the model. (4) `users` records `signup_ip` and `last_login_ip`,
    so an identity schema that stores no password stores a location trail. (5)
    Nothing documents a commit level for these tables, or what a cluster
    partition does to a sign-in; the once-a-minute `last_seen_at` write is the
    only acknowledgement in the sources that this database is replicated at
    all. (6) The argon2 parameters are a dependency's defaults, which is the
    right call and also means no chapter can print them. (7) No number in this
    chapter is measured. Sources: `src/ratelimit.rs` module documentation;
    `DESIGN.md` §4; `schema.yaml` `users`; absence of any signon figure in
    `yt-cluster-lite/tests/`.

15. **What follows**
    Hands off the three threads this chapter opened and deliberately did not
    close: chapter 07 takes the same accounts and asks what a program signs in
    with (service accounts: client credentials, an API key, a PostgreSQL
    password, each secret hashed, each closable at once); chapter 08 takes the
    provider side, where the 'never link on a bare address' rule this chapter
    only named gets its flows; and chapters 09 to 11 take what a signed-in
    subject is *allowed* to do, which is the half of the problem section 1
    said signon does not solve. Sources: `signon/README.md` §§Service
    accounts, SSO, LABAC; PLAN.md §4 Part 3 rows 07-11.

## What no source provides

- No measurement of any kind. signon's sources contain no latency, no
  throughput, no argon2 verify cost, no rate-limiter behaviour under load, no
  sign-in rate. R3 cannot be served, so this will be the first Part 3 chapter
  with no price list at all - unlike every Part 1 chapter, which had one.
- No public test artifact. The 41-check smoke script is the site's and not in
  the repository; `src/flow_tests.rs` needs a scratch Postgres and is skipped
  without one; nothing in `yt-cluster-lite/tests/` covers an account path. The
  chapter can say **Shipped** and must not say **Tested**.
- Nothing says how signon's tables behave inside a YT cluster: no commit level
  is documented for `users` or `sessions`, nothing states what a partition
  does to a live session or to a sign-in, and nothing says whether signon runs
  once per cluster or once per node - which decides whether the in-process
  rate limit is the real limit or the limit times N.
- The argon2 parameters are nowhere recorded (crate defaults, by design), so
  the chapter cannot state memory, time or parallelism cost, and a dependency
  bump moves them silently.
- No session or token lifetime rationale: 30 days, 24 hours, 1 hour and 60
  seconds are constants in `src/config.rs` with no stated derivation.
- MFA/TOTP and account deletion are stated as not built with reasons, but
  nothing in the sources reasons about what their absence costs an operator
  facing a compliance requirement - which chapter 18 (audit-ready) will need
  and cannot get from here.
- A large share of README/DESIGN - the updates-and-news mailing list, double
  opt-in, `mail_log`, the welcome and follow-up mail, the two mail providers,
  the six-language error-code table - is claimed by no Part 3 chapter. Chapter
  17 covers `alerts.md` and feature `notify`, not this. Either chapter 06
  absorbs the account-mail opt-out mechanics or the plan grows a row.
- An author question for VERIFY.md: `yt-cluster/arch1_22.md` is headed 'Design
  only, nothing implemented yet' while its own section 4 marks the signon work
  [done] and tested but uncommitted. Which status the book prints for
  signon-in-YT needs the author's answer, not a guess.

## In the contract, in no source read

- Nothing in the plan's thesis is unsupported outright - accounts, argon2,
  sessions, what the tables keep and what is deliberately avoided are all
  covered, the last two unusually well. The limits below are partial support,
  not absence.
- 'argon2' can be named and justified but not parameterised: the sources state
  'the crate's defaults' and pin no numbers, so the chapter cannot print cost
  parameters or a verify time.
- The plan's source list (`signon/README.md`, `DESIGN.md` §§1-4) does not
  reach the contract's 'what the design deliberately avoids' in full - the
  not-built list is `DESIGN.md` §7 - nor 'what the tables keep', which lives
  in `schema.yaml`'s column descriptions and in `src/` constants. The row
  should name both.
- Nothing supports a cluster-specific identity story beyond one sentence
  (`TOUCH_EVERY`) and one decision (the tables stay in the database, with a
  file fallback for role mappings). A reader wanting 'identity in a
  multi-master cluster' gets a crate that is cluster-agnostic by design; the
  chapter has to say that rather than imply integration.
- R4 withholds the form, though not the substance, of `DESIGN.md` §§1 and 3:
  both are decision logs comparing named predecessor code. The mistakes can be
  published as classes; the comparison, the services and the dates cannot.

## On the sources

Every source the plan row names exists and was read in full: signon/README.md
(41,968 bytes) and signon/DESIGN.md (17,663 bytes). Nothing is missing. Three
sources the row does not name carry a large part of this chapter's substance
and should be added to PLAN.md: signon/schema.yaml (27,540 bytes), whose
per-column descriptions are the primary evidence for 'what the tables keep'
and the only place the NULL-email and unhashed-unsubscribe-token reasoning is
written against a column; the crate's constants, which are the only place the
chapter's numbers exist (signon/src/password.rs 8/256 and `dummy_hash`,
src/routes.rs 10/3 per hour, 30/10 per five minutes, 20 per five minutes,
400-day browser cookie, src/config.rs 30-day session, 1-hour reset, 24-hour
verify, 60-second cooldown, 5 attempts, src/api.rs TOUCH_EVERY, src/lib.rs
hourly sweep, src/ratelimit.rs the in-process scope admission); and
signon/release-notes/{1.0.0,1.0.1,1.1.0,1.2.0}.md, which is where status is
datable - 1.1.0 on 2026-11-22, 1.2.0 'Not published yet'.
yt-cluster/arch1_22.md is the only yt-cluster document that mentions signon at
all; it is internal under R4 and carries owner-dated decisions and inline
author notes, so only two mechanism facts are taken from it (signon's tables
stay in the database with a TOML file fallback for role mappings, and etcds
depends on signon and never the reverse) and nothing from it is quoted. R4
treatment for this chapter: signon is internal, so the chapter describes
shipped behaviour and converts DESIGN.md §§1 and 3 from a comparison of
predecessor code into named classes of mistake, without the predecessors, the
owners or the dates. No key, certificate or credential file in the tree was
opened; src/fixture_keys.rs was read only for its filenames, to establish that
test keys are generated locally and never checked in. The plan's own volume
table calls Part 3 'thin' overall, which is right for the part and wrong for
this chapter: at roughly 87 KB of directly relevant text it is the
best-sourced chapter in the part, and the shortfall is entirely in evidence -
no measurement, no public check - rather than in material.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. `signon` - библиотека, и она решает лишь половину задачи
2. Учётная запись - это одна строка, и обе её половины необязательны
3. argon2id на значениях по умолчанию, и политика пароля только по длине
4. Один ответ на любой отказ: защита от перебора адресов и от замеров времени
5. Сессия - это строка, и cookie в ней нет
6. Секрет не сравнивают в коде приложения
7. Код из письма, который база прочитать не может, и ключ, который он берёт у
   кластера
8. Что хранит схема, и единственный секрет, лежащий открытым
9. Защита по origin и отметка браузера, которая границей не является
10. Кто такой вызывающий, и во что обходятся лимиты при неверном ответе
11. Одна проверка на запрос - это одна репликационная запись
12. Чего в этой схеме нет намеренно
13. Что проверено и чем
14. Где довод не работает
15. Что дальше
