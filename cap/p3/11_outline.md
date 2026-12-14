---
published: false
---

# 3.11 RLS against LABAC - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 30 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Enforcement is a deploy-time choice, not a property of LABAC**
   Settles that a table never declares how it is enforced: `SecurityMode { Off
   (default), Lsr(traversal), Rls }` is `MigrationOptions.security`, one mode
   per deploy, a mode read from text that is neither word is silently `Off`,
   and a YAML that still carries the old per-table `rls` key is refused by
   name - so a declared table enforces nothing until a deploy says so. Source:
   schema_guard/README.md §Row access: security (line 121, "The deploy's
   mode"); yt-cluster/arch1_22.md §6 "The mode" (owner, 2026-11-22); sge
   carries `security=lsr|rls` in `sg_migration`.

2. **The decision is one Rust function; the three places differ in who calls
   it**
   Settles that there is a single evaluator and three consumers of it, which
   is why the modes can agree: signon's `Acl` - `level(subject, kind, id)`
   (highest matching entry, shared down from a parent, private takes only its
   own, 0 denies, ceiling caps), `allowed`, `reach` (the ids), `predicate`
   (`{column} = ANY($n)` with the ids, for ytproxy), and `Why` naming the
   entry that gave the level. Source: signon/README.md §LABAC "The evaluator"
   (line 206ff); yt-cluster/arch1_22.md §4 "Evaluator".

3. **Place one: the application asks, and nothing in the database changes**
   Settles what the Rust place is good for and what it cannot do:
   `acl.allowed(&subject, kind, id, "approve")` with the approval scale (view
   1, comment 2, recommend 3, approve 4, veto 5, override 6, each level doing
   the ones below), used by an etcd server to count the approvals of a queue's
   messages; and the separate key-range surface -
   `permissions::permits(&perms, key, range_end, want)` over
   `role_permissions`, READ 1 / WRITE 2 / READWRITE 3 on etcd ranges. It
   filters no rows and every caller must remember to ask. Source:
   signon/README.md §LABAC "The approval scale" and §Without a browser,
   key-range permissions (line 169).

4. **Place two: policies in SQL, and what schema_guard installs to make them
   work**
   Settles the SQL half as a deployed artifact, not a hand-written policy:
   schema `labac` with `labac.ids(alias, action)`, `labac.level(name)`,
   `labac.any_id(alias, action)` and the registry `labac.tables`; under `Rls`
   row-level security is enabled and forced and one policy per action is made,
   the path's joins as an EXISTS whose keys come from the catalog at deploy
   time, `labac.enter` granted to the table's grantees. Source:
   schema_guard/README.md §Row access: security; yt-cluster/arch1_22.md §6
   (schema_guard 2.5.0, `src/labac.rs`, `labac.enter_session` for pooled
   connections).

5. **Place three: ytproxy rewrites the parse tree, never the text**
   Settles the lsr mechanism precisely: `[security] mode = "lsr"` (ytproxy's
   default when the table is present), the rewrite on the `sqlparser` tree so
   a name inside a string or comment is left alone, a Query and a Parse alike;
   a covered read gets `column = ANY('{values}')` for the statement's action,
   a path gets an EXISTS over its hops, a level adds `coalesce(level,0) <= n`,
   soft delete is an UPDATE of the declared column, and a statement prepared
   under one token, level or id set is rewritten again. Source:
   ytproxy/README.md §§Rewriting the SQL, [security], The lsr rewrite;
   yt-cluster/arch1_22.md §4 "Part 5" (`src/rewrite.rs`, `rewrite_labac.rs`,
   459 tests with `labac`).

6. **What rls means here: ytproxy switches the role, the extension locks it**
   Settles that rls is a role switch plus a lock, not PostgreSQL alone: every
   connection is ytproxy's own `rls_login`, entered per person with `SELECT
   yt_session_enter(<role>, <claims>)` - the role as SET ROLE sets it and the
   labac claims the policies read, both locked by the YT extension's hooks on
   ProcessUtility and ExecutorStart until `yt_session_leave(<one-time code>)`,
   so pooling survives and a code seen in a log is already spent; the login
   must be a member with SET of every role it enters and hold EXECUTE on the
   function, which is revoked from PUBLIC. Shipped: phase P3a done 2026-11-26.
   Source: ytproxy/README.md §[security]; yt-cluster/secrets.md
   §Implementation plan P3a and §Review: rls as a role switch (line 206).

7. **The hole that made the lock necessary**
   Settles why the lock exists, as a named finding with its status: a bare
   role switch can be undone from inside the session - `RESET SESSION
   AUTHORIZATION`, `DISCARD ALL`, `set_config('session_authorization'|'role',
   ...)`, `RESET ROLE` back into any role the proxy's login holds - and
   ytproxy refuses these only in text it parses, not in a function's or DO
   block's body, nor in a name built from pieces, while any login may make a
   function in `pg_temp`. Marked severe, "read from the code, not tested"; the
   interim workaround (no superuser, no membership in other persons' roles -
   which rules the switch out - or lsr) and the cost of the real fix
   (1,500-2,500 lines across five repos). Source: yt-cluster/secrets.md
   §Review: rls as a role switch, "The switch can be undone from inside the
   session"; §Implementation plan.

8. **No key in the database: why the token left the rls path**
   Settles finding V1 and its fix: the labac key once sat plain in `labac.key`
   of every database, so a dump, a backup or a replica minted a token for any
   person in rls mode (severe); labac:sql:6 reads the claims the session lock
   holds instead, ytserv drops `labac.key` from every database (YT-E1938), and
   `labac_key_secret`'s copies, `key_db_url` and the token's signature all
   leave the rls path. Also settles that the installed SQL-part version
   decides whether a key is there at all. Source: yt-cluster/secrets.md
   §Findings V1 (line 100); signon/README.md §LABAC "The SQL half, optional";
   signon/release-notes/1.2.0.md.

9. **Seven places a value shows in PostgreSQL**
   Settles the general rule a reader can apply to their own system, and the
   reason a token or key may not be a SQL value:
   `log_statement`/`log_min_duration_statement` with bind parameters,
   `log_min_error_statement` taking the whole failing text, pg_stat_statements
   keeping a utility statement's text verbatim with `track_utility` on,
   pg_stat_activity, auto_explain and pgaudit, a custom setting read back by
   the session itself with `SHOW`/`current_setting`, and an error message's
   DETAIL. So a `SET` with the value fails the rule and a bind parameter holds
   only while every log setting is pinned. Source: yt-cluster/secrets.md
   §Where a secret shows in PostgreSQL (line 239, the table).

10. **What the lsr rewrite cannot see**
    Settles lsr's structural blind spot and the refusals that fence it: a view
    or a function that reads a covered table is invisible to a rewrite of the
    statement's text, with three answers (cover the view itself, keep grants
    and existing functions off the subject's role, or use rls); and under
    `enforce` ytproxy refuses what would hide a read - a DO block, a CREATE of
    function, procedure, view, rule or trigger, an unparsed statement naming a
    covered table, `TABLE t`, an INSERT that updates on conflict, a COPY of a
    covered table, a string of more than one statement, PREPARE and LOAD -
    while without `enforce` such a statement goes on as written. Source:
    ytproxy/README.md §The lsr rewrite; yt-cluster/arch1_22.md §4 Review
    2026-11-21 (8 findings) and §6 Review 2026-11-21 (10 findings).

11. **What rls cannot do: a path back to its own table, and a role for every
    group**
    Settles the mirror-image limits: under `Rls` a path whose policy would
    come back to its own table - a tree, or two tables reading each other - is
    refused at deploy because the policy would recurse, and such a schema
    deploys under lsr, which takes it; and rls needs a real PostgreSQL group
    role per IdP group (`pg_role` on the mapping rule, `Subject.pg_roles`), a
    `[[backend]]` password per role, the role chosen by the tables the
    transaction's first statement touches and fixed for the transaction (42501
    for a later statement its role may not use, the transaction with it), with
    a bare BEGIN held by ytproxy until a statement names a table. Source:
    schema_guard/README.md §Row access: security; ytproxy/README.md §A
    person's node user; yt-cluster/arch1_22.md §6.

12. **A hidden parent denies in both modes, and both return the same rows**
    Settles the one invariant both SQL-side places uphold with different
    machinery, and the tested equivalence: a row reached through another
    covered table is reached only when that table's row is read - PostgreSQL
    does it under rls because a table's policies apply to a policy that reads
    it, ytproxy does it under lsr by adding each hop table's own select
    conditions and levels inside the EXISTS (`rewrite::Hops`), and a subject
    with the action on every resource of the alias is asked nothing of the
    path in either mode. The `labac` environment runs every person against
    every table in both modes and finds the same rows, differing in one place
    only: a refusal inside an open transaction is a database ERROR under rls
    (the session goes on) and ytproxy's own refusal under lsr, which ends the
    session (FATAL) - SQLSTATE 42501 in both. Source:
    yt-cluster-lite/tests/labac/README.md §What the checks show; ytproxy/README.md;
    schema_guard/README.md; yt-cluster/arch1_22.md §Levels (the hidden parent
    found by that environment).

13. **Choosing: the table**
    Delivers the chapter's contract as one decision table across the three
    places - who has to be trusted (the application, PostgreSQL, the proxy),
    what a client can get past, what the database can still do with the column
    and the plan, what each mode needs deployed (policies and roles against a
    registry and a schema map), and what each refuses rather than passes.
    Derived by selection from the five sources above; every row is a
    restatement, not a new claim, and the rows with no measured cost say so.

14. **Where the argument fails**
    Concedes what the sources will not support: no latency, throughput or
    plan-shape number exists for either mode or for the ExecutorStart hook, so
    the trade is qualitative; the role-escape finding was read from the code
    and never demonstrated, so the lock closes a hole whose exploitability was
    never shown; `Off` is the default, so most deployments enforce nothing; a
    mode mistyped in text becomes `Off` silently; the etcd subject-version key
    ytproxy would watch is not wired - it re-reads signon every `refresh_sec`
    and drops a subject's ids after three missed reads, so a revoked person's
    window is the timer plus the token's life; signon's `permissions` file
    fallback answers stale grants while PostgreSQL is away; and schema_guard's
    README still documents `labac.enter(token)` and a key table while signon
    1.2.0 takes the key out, so a reader must check which SQL-part version is
    installed. Source: the absence of measurements in all sources read;
    yt-cluster/arch1_22.md §4 "Not built"; ytproxy/README.md §Subjects;
    signon/README.md §Without a browser "The file config, a functional
    backup".

15. **What follows**
    Points forward without widening: chapter 12 is the schema artifact both
    SQL-side places read (`security: {schemaPath, alias, softDelete}` carried
    by Schema Guard), chapter 13 the column encryption that rides the same
    proxy and the same group keys, chapter 14 what the proxy may rewrite in
    and redact out, and chapter 19 the `labac` end-to-end check this chapter
    borrowed one result from. Source: cap/PLAN.md §4 Part 3;
    yt-cluster-lite/tests/labac/README.md.

## What no source provides

- No measured cost of either mode anywhere in the sources: no latency,
  throughput, plan-shape or row-count figure for the lsr rewrite's added
  predicates and EXISTS, for the rls policies, or for the session lock's
  ExecutorStart hook (which runs on every statement and every query of a
  function). A reader choosing between the modes gets no price, which is
  exactly what Part 1's chapters normally supply.
- The Rust place has no worked application example. The sources show
  `acl.allowed()` used by an etcd server counting approvals and
  `permissions::permits()` over key ranges, but no application filtering its
  own rows with `reach()` or `predicate()` outside ytproxy - so the plan's
  first-named place is the thinnest documented of the three.
- No scaling statement for either mode: no limit or guidance on how many
  covered tables, how deep a `schemaPath`, or how much EXISTS nesting through
  hop tables is workable, and no note on what a path of three or more hops
  does to a plan.
- No demonstration of the role escape the session lock closes - the finding is
  explicitly "read from the code, not tested", and no topology or unit test
  reproduces the bypass before the fix (only `34c_session_lock.sh` exercises
  the lock after it).
- No operator-visible story for a refusal: what an operator sees in each mode
  when a statement is refused, beyond "said once in the log" for an
  unresolvable path or an unknown alias. `yt_audit` exists for column
  encryption, not for a row-access refusal.
- No migration guidance between modes. The sources say an lsr deploy takes
  labac's policies away and row-level security with them unless the table has
  its own, but nothing on moving a live deployment lsr -> rls or back, nor on
  what happens to sessions during it.
- What either mode does for a client that connects straight to PostgreSQL,
  bypassing the proxy, is never stated in any source. It is derivable (under
  rls no claims are entered, so `labac.ids` matches nothing and a forced
  policy denies; under lsr nothing filters at all), but a derived claim rather
  than a documented one - and it is the single most useful sentence a reader
  wants from this chapter.
- The written book has never introduced ytproxy: zero occurrences across
  cap/p1/ and cap/p4/, and yt/pillars.md names neither ytproxy nor LABAC. The
  chapter must either introduce the enforcement point itself or depend on Part
  3 chapters 04 and 09-10, which are still stubs.
- Only one identity provider is exercised (FerrisKey 0.10.0, with its own
  group-mapper quirk), so nothing in the sources shows a second IdP's groups
  reaching either mode.

## In the contract, in no source read

- The plan's "three places enforcement can live" holds for the decision, not
  for row enforcement. No shipped path enforces row access in Rust: the Rust
  evaluator always feeds either the generated policies or the proxy's rewrite.
  The Rust place, as the sources have it, enforces object-level and key-range
  decisions (`allowed`, `permits`) - the chapter has to narrow the claim
  rather than invent a third row filter.
- The plan's phrase "the trade each makes" cannot be delivered as a priced
  trade. No source measures anything about either mode, so the trade is a
  comparison of mechanisms, trust boundaries and refusals only, and the
  chapter must say so where Part 1 would have given numbers.
- Part 3's part-level status warning in PLAN.md - "a substantial share of the
  LABAC enforcement story is Design as of 2026-11-21 and the chapters say so
  in their first paragraph" - is not supported for this chapter and should not
  be written into it. secrets.md's implementation plan records every phase
  done as of 2026-11-26 (P3a the session lock, P3b ytproxy in skv, P7 the
  column encryption), the two modes are tested end to end in
  yt-cluster-lite/tests/labac, and unit counts are given (ytproxy 494, signon labac
  24, schema_guard labac 21). The honest tags here are shipped and tested,
  with "not published yet" on signon 1.2.0 and schema_guard_tokio 2.6.0 and
  "uncommitted" on the 2026-11-21 work.
- The session-secret handle in secrets.md §What meets the proposal (`SELECT
  yt_session_open('<handle>')`, redeemed by the extension with ytserv over
  gRPC, bound to the backend's pid) must not be presented as the design: the
  same file marks it "Superseded by the next review", and only the session
  lock stands. It belongs in the chapter, if at all, as a rejected
  alternative.
- "RLS against LABAC" as a contest between two technologies is not what the
  sources describe, and the chapter title should not be delivered that way:
  RLS is one of LABAC's own deploy modes, generated from the same declarations
  by schema_guard, comparing against the same `labac.ids()`. There is no
  source for RLS as an independent alternative to LABAC.

## On the sources

Read in full or in the relevant part: yt-cluster/secrets.md (64,179 bytes -
§Findings V1 at line 100, §F1 analysis at 149, §Review: rls as a role switch
at 206, §Where a secret shows in PostgreSQL at 239, §What meets the proposal
at 256, §Review against security best practice at 409 with R1-R19, §R2 in
detail at 442, §Implementation plan at 504 with P1-P7 all marked done
2026-11-26); yt-cluster/arch1_22.md (37,366 bytes - §4 signon labac feature at
line 174, §6 Security modes, persons and the schema map at 253, including
\"The mode\", \"The alias\", \"schemaPath\" and \"Levels - sal\"); cap/PLAN.md
§4 Part 3 and §Where the source material is; cap/p3/00-part.md; the stub
cap/p3/11-rls-against-labac.md and 11_status.md; for house style
cap/p1/16-consistency-as-configuration.md (29,938 bytes, 13 H2 +
Examples/Sources) and cap/p4/01-the-glue-moved-into-the-database.md (15,815
bytes, 8 H2 + the two closers); Russian section wording taken from
cap/ru/p1/16-consistency-as-configuration.md, where the two standing closers
are «Где довод не работает» and «Что дальше».  The plan names only two sources
for this chapter and they are not enough on their own: the mechanisms live in
four more files, all present. Read as well: ytproxy/README.md (§Rewriting the
SQL at line 126, §[skv], §[security] with `mode`, `rls_login`, `enforce`,
`refresh_sec`, §Subjects, §A person's node user, §Levels, §The schema map,
§The lsr rewrite, §Column encryption at 315); schema_guard/README.md §Row
access: security (2.5.0) at line 121 (SecurityMode Off/Lsr(traversal)/Rls, the
generated policies, the hidden parent, the refusal of a self-returning path);
signon/README.md (§Without a browser and key-range permissions at 169, §LABAC
at 206, §Groups that encrypt columns at 279) and
signon/release-notes/1.2.0.md; yt-cluster-lite/tests/labac/README.md (the FerrisKey
fixture, the four table shapes, and \"Both modes give the same rows\" with the
ERROR/FATAL divergence). PLAN.md's source table does not list ytproxy/ at all
- worth adding there, since this chapter and chapters 13-14 cannot be written
without it.  Two discrepancies a writer must handle, not smooth over. First,
versions disagree across repos: schema_guard/README.md still documents
`labac.enter(token)` and the labac key table (2.5.0 text), while signon 1.2.0
with labac:sql:6 and schema_guard_tokio 2.6 removes the key and reads the
claims `yt_session_enter` locked; signon 1.2.0 is marked \"Not published yet\"
and both crates are patched to checkouts until they ship. Second, status
drifted after PLAN.md's Part 3 warning was written (2026-11-21): secrets.md's
plan table records all seven phases done by 2026-11-26, so the design-heavy
framing the part annotation promises is wrong for this chapter specifically.
Nothing invented: every section's substance traces to one of the files above.
No measurement of either mode exists in any of them, which is the chapter's
main concession and is carried in \"Where the argument fails\" rather than
papered over. Projection of 30 K characters is set by what the sources carry -
five independent mechanism descriptions plus a tested equivalence result - and
sits just above p1/16's 29.9 K at a comparable 15 H2 sections; it is the
richest seam in a part the plan rates thin, so it should not be read as a
target for its neighbours.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Режим контроля доступа задаётся при развёртывании, а не самой LABAC
2. Решение принимает одна функция на Rust: места различаются лишь тем, кто её
   вызывает
3. Место первое: спрашивает приложение, в базе не меняется ничего
4. Место второе: политики в SQL и то, что для них устанавливает schema_guard
5. Место третье: ytproxy правит дерево разбора, а не текст запроса
6. Что здесь означает rls: ytproxy подменяет роль, расширение её запирает
7. Дыра, из-за которой замок понадобился
8. Никакого ключа в базе: почему токен ушёл с rls-пути
9. Семь мест, где значение проступает в PostgreSQL
10. Чего перезапись lsr не видит
11. Чего не может rls: путь, возвращающийся в свою таблицу, и роль под каждую
    группу
12. Скрытый родитель запрещает в обоих режимах, и строки оба отдают одни и те
    же
13. Выбор: сводная таблица
14. Где довод не работает
15. Что дальше
