---
published: false
---

# 3.10 Mapping roles to attributes - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **Two mappings, not one: a role onto a key range, a claim onto a subject**
   Settles that the chapter's title names two separate mechanisms with
   separate tables, separate features and separate consumers -
   `role_permissions` under feature `permissions` (a signon role onto a byte
   range of one key space) and `labac_rules` under feature `labac` (an IdP
   attribute or group onto an ABAC subject) - and that nothing maps a signon
   role onto an attribute; it also states the division of labour the whole
   part rests on, signon decides the levels and a service enforces them,
   signon depending on no other service. Source: `signon/README.md`
   §Architecture points 1-3 and §§permissions, LABAC;
   `signon/schema_permissions.yaml` and `signon/schema_labac.yaml` headers.

2. **A role is a name, re-read on every request**
   Settles the base layer the key-range mapping hangs off:
   `roles`/`user_roles`, `CurrentUser::require_role` re-reading roles from the
   database per request so a revocation lands immediately, `api::identity`
   answering the account and its roles as they are now (and returning nothing
   for an unknown, expired, unverified or suspended account), `api::{roles,
   add_role, delete_role, revoke_role}` as the whole management surface, and
   `last_seen_at` written at most once a minute rather than per request.
   Source: `signon/README.md` §Using it, §Without a browser (the `api` table),
   §Schema.

3. **`role_permissions`: a range of keys in one key space**
   Settles the table's exact shape and conventions: `role_id`, `scope` (the
   key space, `etcd` for an etcd server), `key` and `range_end` as `bytea`
   with etcd's range convention - an empty end is the key alone, a single zero
   byte is every key from the key on, otherwise an exclusive end - `perm` as 1
   READ / 2 WRITE / 3 READWRITE, `UNIQUE (role_id, scope, key, range_end)` so
   the same range granted again replaces, read per request as `user_roles` is,
   and `delete_role` taking a role's permissions with it even in a build
   without the feature. Source: `signon/schema_permissions.yaml` (every column
   description); `signon/README.md` §permissions.

4. **Adjacent grants cover together: what `permits` decides**
   Settles the actual decision procedure, which is union coverage rather than
   per-grant containment: the asked range must lie inside what the grants
   carrying the wanted permission cover *together*, computed by sorting the
   grants' intervals and sweeping - a grant starting past the covered stretch
   is a gap no later grant can close - with an unbounded grant answering yes
   at once, an empty or inverted range refused, and a `want` that is not 1, 2
   or 3 refused. Source: `signon/src/permissions.rs` `permits` (the sweep and
   its comment); the named unit tests in `signon/src/permissions_test.rs` -
   `adjacent_and_overlapping_grants_cover_together_and_a_gap_does_not`,
   `a_zero_byte_end_is_every_key_from_there_on`,
   `a_prefix_grant_covers_its_keys_and_ranges`,
   `an_empty_range_is_no_way_around_a_permission`,
   `no_grant_and_a_nonsense_want_let_nothing`; `etcd/agent.md` §Auth
   ("adjacent grants together", and a txn checked per range it compares, reads
   or writes).

5. **The TOML file is a working backup, and it can be out of step**
   Settles the degraded mode of the key-range half: with PostgreSQL not
   answering or the table absent, `of_user` and `of_role` answer from a TOML
   file (`permissions::set_file`, `SIGNON_PERMISSIONS_FILE`) while `grant` and
   `revoke` are skipped and say so in the log, the file answers exactly as
   written so a permission revoked in the table still stands in the file until
   the table answers again, and the file's own worked shape (a role with a
   prefix grant, a role with the whole space, users to roles). States plainly
   that the labac half has no such fallback. Source: `signon/README.md`
   §permissions "The file config, a functional backup" with its TOML block;
   `signon/src/permissions_test.rs` `the_file_serves_when_the_tables_cannot`,
   `the_file_config_reads_and_refuses_a_bad_permission`; `signon/README.md`
   §Architecture ("a basic file config serves the role mappings").

6. **A mapping rule reads one claim and gives four things**
   Settles the rule's full contract: matched on `source` (saml, oidc, scim or
   any), a named `claim` (`groups` for group membership) and a `match_kind` of
   name, prefix, regex or id, constrained by a CHECK; giving an ABAC group
   (`$0` the value, `$1` on the captures), a label `key = value` with a level
   that caps what an entry matched through that label may give, an optional
   ceiling, an optional `pg_role` (the PostgreSQL group role a proxy logs in
   to a node as), and an optional named level; applied in id order and run by
   `remap` at each sign-in and each SCIM change, with `claims_of_oidc` and
   `claims_of_saml` reading the claims. Source: `signon/schema_labac.yaml`
   table `labac_rules`, column by column; `signon/README.md` §LABAC "Mapping
   rules"; `signon/src/labac_test.rs`
   `rules_match_by_name_prefix_regex_and_id_and_fill_their_captures`,
   `an_id_tokens_groups_become_claims`.

7. **The subject is the result; the version is its identity**
   Settles what a remap produces and how it is versioned: a subject of groups,
   labels, ceiling, `pg_roles` in rule order, named levels and the ids of the
   rules that fired (the "why" answer), stored one row per account in
   `labac_subjects` as `version` plus a JSON body; the version moves only when
   the access itself moved (`same_access` compares groups, labels, ceiling,
   roles and levels), so remapping unchanged claims returns the same version;
   and one remap of an account at a time, a sign-in and a SCIM change each
   continuing from the version the other wrote so no two states share a
   version, while a rule that fails to read fails the whole remap. Source:
   `signon/src/labac.rs` (`Subject`, `same_access`, the remap transaction);
   `signon/schema_labac.yaml` table `labac_subjects`;
   `signon/src/labac_test.rs`
   `a_subject_is_made_of_the_claims_and_versioned_by_its_access`,
   `remaps_one_at_a_time_and_rules_that_do_not_read`,
   `subjects_and_the_acl_in_the_database`; `arch1_22.md` §4 (the subject table
   replicated, each node reading it locally).

8. **Named levels: the highest rule, and a person's own row above it**
   Settles the second axis of the mapping, the one the title's "attributes"
   does not cover: a rule gives `level_name` and `level_value` (a number, or a
   capture of the claim, so `clearance = L5` becomes `sal = 5`) with the
   highest matched rule counting; a row in `labac_levels` for one person
   stands over every rule, takes effect at once and bumps the subject's
   version; no rule and no row is level 0, which reaches no row of a table
   that declares that level; and `sal` is only the default name - a schema may
   declare others, as the test fixture's `review` does. Source:
   `signon/README.md` §LABAC "Named levels"; `signon/schema_labac.yaml` tables
   `labac_rules` (`level_name`, `level_value`) and `labac_levels`;
   `signon/src/labac.rs` `set_level`; `signon/src/labac_test.rs`
   `rules_and_a_persons_row_give_named_levels`, `levels_in_the_database`.

9. **A ceiling caps actions, not levels; no rule means no subject**
   Settles the two fail-closed edges. The ceiling: the lowest ceiling among
   the matched rules wins, it caps what the ACL entries give and it never caps
   a named level - so a contractor rule lowers what someone may do without
   touching clearance. And authentication succeeding is not authorization
   existing: an account no rule has mapped gets 403 from the token page, which
   the public fixture exercises directly (one person signs in at the provider
   and is refused a token, and another loses every group and is refused on the
   next sign-in). Source: `signon/schema_labac.yaml` `labac_rules.ceiling`
   description; `signon/src/labac_test.rs`
   `a_subject_is_made_of_the_claims_and_versioned_by_its_access` (the lowest
   ceiling, the next version); `signon/README.md` §LABAC the token ("403 for
   an account no rule has mapped yet"); `yt-cluster-lite/tests/labac/40_login.sh`
   and `60_regroup.sh` (`403 no_subject`).

10. **The token carries an account, a version and the levels asked**
    Settles the chapter's load-bearing design claim: the labac token is a
    pointer, not a claims bearer - a JWT whose body is the account id, the
    subject version, issue and expiry, and the levels it was minted at, with
    no groups, no labels and no reachable ids in it; `current` answers the
    subject only while the version is still the current one, so a token of an
    older subject is stale the moment the mapping moves; the enforcing side
    must therefore read the subject, which in the cluster is a replicated
    table read locally; the key decides the algorithm, never the token - an EC
    P-256 PKCS#8 PEM signs ES256 so a verifier holds only the public key and
    can mint nothing, any other bytes are an HS256 secret; the TTL is 8 hours
    unless set and 30 days at most; an empty key signs and checks nothing.
    Source: `signon/src/labac.rs` (`TokenClaims`, `issue`/`issue_at`,
    `verify`, `current`, `MAX_TTL`); `signon/src/labac_test.rs`
    `a_token_carries_the_subject_and_its_version`, `tokens_and_levels`,
    `no_enter_token_under_a_pem`; `signon/README.md` §LABAC the token and
    §Keys and what the tables keep (1.2.0) "Token keys"; `arch1_22.md` §4 (JWT
    carries the subject's id and version).

11. **A level asked lives in the session, never in the shared ids**
    Settles voluntary de-escalation and its boundary: `GET
    /labac/token?level=2` or `?level.review=1` mints a token whose asked level
    is that token's top, a session may lower it further and reset it, and
    neither may go above the person's own level or above the token's - a
    request above either is refused, as is a level of a name the person has
    none of; the top and the asked level live in the session, never in the ids
    a person's sessions share, and a statement prepared under one token or
    level is rewritten again under another. Also settles where the token is
    presented: a `SET` from an application, or as the password of a database
    login for `psql`. Source: `signon/README.md` §LABAC "A level asked";
    `signon/src/labac.rs` `asked_levels`, `verify_levels`;
    `signon/src/labac_test.rs` `the_levels_a_call_asks`,
    `the_token_page_and_the_levels_asked`;
    `yt-cluster-lite/tests/labac/40_login.sh` (the asked-level checks and the two
    403s); `arch1_22.md` §6 (the per-session epoch, the token reaching the
    proxy by `SET` or as the password).

12. **Groups change at the provider: five people, two modes, the old token
    refused**
    The chapter's worked end-to-end evidence, from the one public fixture: a
    group tree at an OIDC provider, four rules reading group paths by regex
    and by name into two ABAC groups, a PostgreSQL role and two named levels,
    and six people whose mapped subjects are asserted literally - the groups,
    the roles, the levels and the tops each sign-in produces, including a
    person with a department and no level at all. Then the change: a clearance
    raised, a department left, every group dropped; the previous token keeps
    its old access until the next sign-in, the new token carries the new
    access, and the earlier token is refused for being of an older subject -
    the same outcome under both enforcement modes. Source:
    `yt-cluster-lite/tests/labac/README.md` §The fixture and §What the checks show;
    `yt-cluster-lite/tests/labac/signon.json` (the four rules and the entries);
    `40_login.sh` and `60_regroup.sh` (the asserted answers, the 28000
    refusals, the two modes).

13. **Three consumers, three staleness windows**
    Settles the honest answer to "how fast does a mapping change land", which
    is different for every consumer: signon itself re-reads roles and
    permissions per request, so a change there is immediate; the etcd server
    caches a token's account and permissions 5 seconds per node, so a revoked
    role or session works on for up to that long on a node that just checked
    it, and a management call changes the database rather than another node's
    cache; the proxy re-reads signon on a `refresh_sec` timer (2 seconds in
    the fixture, which sleeps 5 before asserting the refusal). The push path
    that would make it immediate exists on signon's side as a hook and is not
    built on the other - stated here, priced in the next section. Source:
    `signon/schema_permissions.yaml` (read per request); `signon/README.md`
    §Using it; `etcd/agent.md` §Auth (the 5 s cache) and §Known gaps ("a
    revoked role or session works on for up to 5 s"); `arch1_22.md` §§4-5;
    `yt-cluster-lite/tests/labac/60_regroup.sh` (the sleep and the refusal).

14. **Where the argument fails**
    Concedes, with status on each: the version-bump push is **not built** -
    signon offers a `SubjectHook` and the cluster would write an etcd key the
    proxy and the UI watch, but the proxy polls on a timer instead, so "caught
    at once" is really "caught within the refresh interval"; the key-range
    half has **no running-cluster evidence** at all, because the etcd server's
    Auth feature is **not adopted yet** by the cluster's own services and
    needs a shared peer secret and signon's tables in the cluster database
    first, leaving `permits` covered by unit tests only; the labac half has
    **no file fallback**, so an unreachable database denies rather than
    degrades, the opposite of the role half; a bumped version invalidates
    every one of a person's tokens, and no source shows any way to revoke one
    token - there is no denylist, only TTL and a bump; the token doubles as a
    database password, and no source analyses a bearer token in that position
    (sender constraint is Part 5's question, not answered here); where an
    external policy server is configured it, not these rules, decides the
    levels of its kinds, cached per subject version, so the mapping's answer
    is then only partly signon's; and the two internal notes disagree on
    whether a person's subject reaches the proxy, the later one recording it
    as built and the public fixture exercising it, both calling the code
    uncommitted. Source: `arch1_22.md` §§4-6; `etcd/agent.md` §Auth - not
    adopted yet, §Known gaps; `signon/README.md` §§Architecture, LABAC (OPA).

15. **What follows**
    Hands over to chapter 11: this chapter produced a subject and a token, and
    the next one settles the three places the resulting decision can be
    enforced - in Rust, in SQL beside row-level security, or as a statement
    rewrite in the proxy - and what each gives up; chapter 12 then makes the
    level a schema artifact. Source: `cap/PLAN.md` §4 Part 3 rows 11-12;
    `arch1_22.md` §6 (the two modes, `rls` and `lsr`).

## What no source provides

- No numbers of any kind. Nothing measures what a remap costs at sign-in, how
  large a subject table gets, how `permits` behaves over many grants, or what
  the per-request role read costs a replicated database - so under R3 this
  chapter can publish no performance figure at all. The one timing it can
  state is a test script's own `refresh_sec` of 2 seconds and its 5-second
  sleep.
- No SCIM worked example. `remap` is documented as running at each SCIM change
  and `source` accepts `scim`, but no source shows a provisioning run; the
  public fixture drives OIDC sign-ins plus provider admin-API group edits.
- No SAML-side example. `claims_of_saml` and the SAML groups attribute are
  named, and the SAML verifier has its own fixtures, but nothing shows a SAML
  assertion mapped through `labac_rules` end to end.
- No operator guidance for authoring rules. Nothing covers conflicting rules
  beyond "id order", how to review a rule set, how to test one before it is
  live, or what the rule editor looks like (the UI side is Part 5).
- No adoption or migration path. Nothing describes moving an existing
  role-based deployment onto rules, nor how roles and ABAC groups are meant to
  coexist in one deployment over time.
- No audit of a mapping decision. `auth_events` exists in the schema and the
  evaluator can answer "which entry gave this level", but no source says a
  remap or a rule change is recorded anywhere, so this chapter cannot claim an
  audit trail for the mapping itself; chapter 18 may be able to.
- Standards background has to come from the specifications, not from these
  sources: the OIDC `groups` claim, SAML attribute statements, JWT algorithm
  confusion as the reason the key decides the algorithm, and the external
  policy server's request/response contract. The part's own plan already
  anticipates this.
- No figure material is pre-drawn. The claim-to-subject-to-token path and the
  three staleness windows both want a diagram, and no source supplies one; the
  fixture's README has an ASCII path diagram that can be redrawn.

## In the contract, in no source read

- "Roles to attributes", taken literally. No source maps a signon role onto an
  ABAC group, label or level. The rules read identity-provider attributes and
  group claims, never signon roles. The two vocabularies touch in exactly two
  places - deleting a role drops its key-range permissions, and the etcd
  approval feature reads both a subject's groups and its signon roles - and
  the chapter has to say so rather than invent a role-to-attribute bridge.
  This is a correction the plan row should take.
- Immediate propagation of a version bump to the enforcing side. The hook
  exists in signon; the etcd key the proxy and the UI would watch is
  explicitly not built, and the proxy polls instead. Any sentence implying the
  bump is pushed would be invented.
- Revocation of a single token. No source describes a denylist, a token id, or
  any way to kill one token without bumping the subject's version and so
  killing all of them.
- Sender-constrained tokens (DPoP or any proof of possession) for the labac
  token. The token is a bearer and is also usable as a database password; no
  source analyses that, and the DPoP question is listed in Part 5's outline,
  not answered in any Part 3 source.
- Any claim about how this key-range model differs from upstream etcd's own
  permission check. The sources state only what this implementation decides
  (coverage by adjacent grants together); nothing here documents upstream
  etcd's semantics, so a comparison would need the upstream specification as a
  source.
- A settled status for a person's subject reaching the proxy. Two internal
  notes dated a day apart disagree, and both describe the code as uncommitted;
  the chapter can state the later status and that the fixture exercises it,
  but cannot assert a shipped, committed build.

## On the sources

Both sources the plan row names exist and were read. `signon/README.md` is at
signon/README.md (41,968 bytes); its §permissions is the section headed
"Without a browser (`signon::api`), and key-range permissions (feature
`permissions`)", lines 169-205, and §LABAC runs 206-291. `arch1_22.md` is at
yt-cluster/arch1_22.md (37,366 bytes); the relevant parts are §4 "signon
`labac` feature" (lines 174-252) and §6 "Security modes, persons and the
schema map" (lines 253-399).  Beyond the row, five further sources carry this
chapter and should be added to the plan row: signon/schema_permissions.yaml
and signon/schema_labac.yaml (the authoritative column-by-column shape of
`role_permissions`, `labac_rules`, `labac_levels` and `labac_subjects`, with
descriptions the README compresses); signon/src/permissions.rs with
permissions_test.rs (11 tests, 6 of them pure logic on `permits`);
signon/src/labac.rs with labac_test.rs (27 tests, named in a way that reads as
a specification); etcd/agent.md §Auth, §Approvals, §"Auth - not adopted yet"
and §Known gaps (the only account of the consumer of the key-range mapping,
and the 5-second cache); and yt-cluster-lite/tests/labac/ - README.md, signon.json,
40_login.sh, 60_regroup.sh - which is the only end-to-end evidence for the
whole mapping path and the only place its outcomes are asserted literally.  R4
handling. `yt-cluster-lite/tests/**` and `etcd/` are public and quotable with
attribution, so the fixture's rules, people and asserted answers, and the etcd
Auth contract, can be reproduced. `signon` and `yt-cluster/arch1_22.md` are
internal. signon's identifiers are nevertheless safe to name: the crate is
published and the fixture builds against signon 1.1 from crates.io, so
`labac_rules`, `role_permissions`, `labac_levels` and `labac_subjects` are
public API surface, consistent with the plan's "mechanism plus public
identifiers only" assumption. `arch1_22.md` is a dated decision log with owner
attributions, review counts and uncommitted-work notes: used here for status
and for the proxy-side mechanism only, never quoted, and its review lists are
not reproduced. No key, certificate or credential was read; `env.sh` in the
fixture holds per-run container passwords and is referenced only for the fact
that they are per-run.  One status conflict to resolve before writing, and it
belongs in the chapter rather than being smoothed over: §4/§5 of arch1_22.md
record that a person's subject through the proxy (a JWT login) is not built,
while §6, dated a day later, records persons as done in the proxy's own
security module, and the public fixture drives a person's token end to end in
both modes. The later note plus the fixture is the status to publish; both
notes call the code uncommitted, so the chapter states "built and exercised,
not released" rather than "shipped".  Size. Part 3 is the thin part overall,
but this chapter sits on its best-sourced ground: two schema files with
per-column descriptions, 38 named unit tests, and a public fixture whose
scripts assert the mapping's output person by person. That supports four real
tables (the rule's columns, the subject's fields, the token's claims, the
fixture's people), three or four quotable blocks from the public scripts, and
a failure section with five genuine concessions - hence 27 K rather than the
part's thinner median. Nothing in the projection depends on prose that would
have to be invented.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Два отображения, а не одно: роль - в диапазон ключей, утверждение - в
   субъект
2. Роль - это имя, перечитываемое на каждом запросе
3. `role_permissions`: диапазон ключей в одном пространстве ключей
4. Смежные разрешения покрывают вместе: что решает `permits`
5. TOML-файл - рабочий резерв, и он может расходиться с таблицей
6. Правило отображения читает одно утверждение и выдаёт четыре вещи
7. Субъект - это результат, а версия - его тождество
8. Именованные уровни: самое высокое правило и своя строка человека над ним
9. Потолок ограничивает действия, но не уровни; нет правил - нет субъекта
10. Токен несёт учётную запись, версию и запрошенные уровни
11. Запрошенный уровень живёт в сессии, а не в общих идентификаторах
12. Группы меняются у провайдера: пять человек, два режима, прежний токен
    отвергнут
13. Три потребителя - три окна устаревания
14. Где довод не работает
15. Что дальше
