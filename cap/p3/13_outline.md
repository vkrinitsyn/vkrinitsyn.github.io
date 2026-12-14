---
published: false
---

# 3.13 Column encryption - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 28 K characters across 14 sections; the sources carry more than the
chapter needs.

## The sections

1. **Encryption is declared by a group, not by a table**
   The unit of column encryption is a labac group whose row says so:
   `labac_groups(name, encryption, config jsonb)` in signon, one row per group
   that encrypts, read by ytproxy together with the subjects - so the question
   "is this column encrypted" is answered by who the reader is, not by the
   table's DDL. Backed by signon/README.md §"Groups that encrypt columns
   (`labac_groups`)" (l.279), signon/schema_labac.yaml (tableName
   `labac_groups`, l.247-268), ytproxy/README.md §"Column encryption (feature
   `colenc`)" (l.315), and yt-cluster/secrets.md §"Subproject: transparent DB
   column encryption" §Main config.

2. **What the group's JSON says about each column**
   The seven fields of one entry keyed `db.schema.table.column`: `secret`
   (required), `previous` (a rotation's older key), `source` {column, type}
   (the plain column an apply reads from), `version_column` (each row's key
   name), `in_place` (the same column holds plain values to encrypt),
   `recovery`, `type` (what the client sees). The field table is in
   yt-cluster/secrets.md §Main config; the same shape is published in
   ytproxy/README.md §Column encryption and parsed as `Decl`/`ColSpec` in
   ytproxy/src/colenc/map.rs (l.70-160) and signon/src/labac.rs (l.1140-1160).

3. **The declaration holds a secret's name, never a key**
   Settles where the key material actually is: the JSON names a store (skv)
   secret, ytproxy opens it as an approved store member over etcd's `/secret/`
   mirror, and the opened key lives per client session for `key_ttl_sec` and
   no longer than to the session's next idle point, zeroized when it goes;
   keeping it out of swap and core dumps is the service unit's job
   (`MemorySwapMax=0`, `LimitCORE=0`), with no crate for it in the proxy.
   Backed by ytproxy/src/colenc/keys.rs (module header, `key_from_secret`),
   ytproxy/README.md §Column encryption + its `[colenc]`/`[skv]` TOML,
   ytproxy/release-notes/0.3.0.md, and secrets.md R8.

4. **`enc` is a second level, beside `sal`**
   Two independent gates: a reader needs membership of a group that names the
   column and an `enc` level that reaches the action - `enc` is a named level
   set by signon's mapping rules or `labac_levels` exactly as `sal` is, so the
   right to decrypt is held apart from the right to reach the row. The scale:
   1 rotate, 2 decrypt, 3 decrypt and encrypt, 4 request apply, 5 request
   revert, 6 admin. Backed by ytproxy/src/colenc/access.rs (the `ENC` constant
   and the six levels, `Who::of`), signon/README.md §labac_groups,
   signon/release-notes/1.2.0.md, and secrets.md §P7 decisions.

5. **Cumulative levels are weak separation of duties, and that was the
   decision**
   States the trade plainly rather than hiding it: each level performs every
   level below, so one person at 5 may decrypt, rotate and abolish - the
   review raised it against NIST SP 800-53 AC-5/AC-6 and the answer was to
   keep the scale cumulative, with a revert done by one person, audited and
   alerted, level 1 never getting a plain value back, and level 6 alone
   permitted to update a row's label columns - the last enforced in PostgreSQL
   by column privileges (`labelAdmin`), with the table-level UPDATE revoked on
   every run. Backed by secrets.md R1, R3, R5 and G4;
   schema_guard/src/table.rs `encryption_sql` (l.229-270) and src/schema.yaml
   `labelAdmin` (l.247); schema_guard/release-notes/2.6.0.md.

6. **The envelope binds a value to its column, its key and its row**
   The stored form is `YTE1 | key-name length | key name | nonce(12) |
   ciphertext | tag(16)`, AES-256-GCM, with AAD framing `ytcolenc/1`, the full
   `db.schema.table.column`, the key's name and the row's primary key as
   PostgreSQL prints it - so a value copied to another row, column or key does
   not open; and on the way out it travels as a pack `YTP1 | statement tag |
   column index | row key | envelope`, so a value is opened only for the
   statement that asked at the column it named. Backed by
   ytproxy/src/colenc/envelope.rs (module header, `aad`, `seal`) and its
   envelope_test.rs (`a_value_opens_at_its_place_only`,
   `each_seal_takes_a_fresh_nonce`), plus secrets.md R4 and R14.

7. **The column map refuses before a session starts**
   Four refusals that happen at map build, not at query time, and each is a
   design consequence rather than a bug: a table whose primary key is unknown
   cannot hold an encrypted column (the AAD needs the row's key); a key of a
   type ytproxy cannot print as PostgreSQL does (date, numeric, char(n))
   refuses the column, leaving integer, uuid and text; two groups naming one
   column unalike refuse it until they agree, never picking one by chance; and
   a group whose JSON does not parse has its columns refused with an alert
   instead of being treated as plain. Backed by ytproxy/src/colenc/map.rs
   (module header, `PkType`, l.240-250) and map_test.rs
   (`the_map_joins_groups_and_refuses_what_does_not_agree`,
   `a_key_of_another_type_refuses_the_column`,
   `a_broken_groups_columns_are_refused`), plus secrets.md G3 and G16.

8. **What the database and the cluster give up on an encrypted column**
   The real price, stated as losses: no compare, sort, LIKE, index, JSON
   operator or GIN on the column; equality only under a deterministic mode
   that would leak which rows are equal, and which is not offered; and two
   cluster-specific losses Part 4's document chapters make concrete - an
   encrypted JSON value merges whole instead of path by path, and the same
   value written on two nodes becomes two different ciphertexts, a divergence
   the plain copies would not have had. Backed by yt-cluster/secrets.md
   §"Review: encryption in ytproxy" ("What the database can no longer do",
   "What YT can no longer do") and the refusal list in ytproxy/README.md
   §Column encryption.

9. **Apply, revert and rotate are cluster jobs, not a migration script**
   Settles how an existing column is converted: `SELECT
   ytp_colenc_job('apply'|'revert'|'rotate', 'db.schema.table.column')`
   through ytproxy, which checks the group and the level the kind needs and
   writes a `yt_job` row whose params it signs with its store key; the leader
   approves only a signature it can verify against the key the operator
   approved, only within an hour of the request, one active job per table;
   then the leader drives 500-row batches back through the node's ytproxy as
   the job login, so the crypto and the audit take the one code path, with the
   requester's level and groups read again at every batch. Backed by
   yt-cluster/ytserv/src/state/colenc_job.rs (module header,
   BATCH/FRESH/FAILURES), ytproxy/src/colenc/job.rs (module header, `Kind`),
   and secrets.md R7, G2, G6, G9.

10. **A column is not encrypted until the older plaintext is gone**
    The caveat the apply job states in its own report: plain values survive in
    PostgreSQL's WAL, dead tuples, replicas, backups and the cluster WAL, so
    apply ends compacted on every node - pg_repack where the extension and its
    tool are present, VACUUM FULL where they are not, announced as the job
    starts because it locks the table, confirmed only once every live node has
    said so in `yt_audit`, with a lock timeout and five tries per node. Backed
    by secrets.md R6, G7, G8 and §"Apply, revert and rotation";
    yt-cluster/ytserv/src/state/colenc_job.rs (COMPACT_TRIES, the compaction
    pass).

11. **Refusal is the default answer, and a value that will not open ends the
    session**
    Fail-closed as the engine's posture: a comparison, ORDER BY, GROUP BY or
    function argument on an encrypted column is refused (`IS [NOT] NULL`
    excepted), as are COPY, cursors, SQL PREPARE, INSERT ... SELECT into one,
    ON CONFLICT DO UPDATE of one, an UPDATE of the key of a table that has
    one, a search path set in the same statement text, and a `*` that the
    schema map cannot expand; a missing key is an error, never ciphertext
    handed over; a value that does not open ends the session; every refusal is
    audited and alerted. Backed by ytproxy/src/colenc/plan.rs (module header,
    "Not built here, refused") and plan_test.rs
    (`anything_else_on_an_encrypted_column_is_refused`,
    `other_statement_kinds_and_a_search_path_in_the_same_text_are_refused`),
    plus secrets.md R11, G12, G13. Points forward to ch 14 for the wire-level
    in/out surface.

12. **What is built, what is covered, and what is not published**
    The chapter's status section, stated not implied: the engine exists -
    3,636 lines in ytproxy's `src/colenc/` with 21 unit tests across five test
    files; the cluster's side is covered by one integration script,
    topology/34d_colenc.sh, whose five checks are `yt_audit` on every node,
    its append-only grants, and three refusals of a job row (no params,
    requester's level too low, no verifiable ytproxy signature), while the
    sealing and opening stay with the unit tests; demo 3 runs the whole path
    with a PDF sealed on the way in and read back through pdftotext by a
    second person, with the node showing only the envelope; and ytproxy 0.3.0,
    signon 1.2.0 and schema_guard_tokio 2.6.0 all say "not published yet",
    while the labac end-to-end rig still builds on signon 1.1 and schema_guard
    2.5 and therefore exercises none of this. Backed by ytproxy/src/colenc/*,
    yt-cluster-lite/tests/topology/34d_colenc.sh,
    yt-cluster-lite/tests/demo/labac/{prepare.sh,director.sh,fixture.sh,schema.yaml},
    yt-cluster-lite/tests/labac/README.md, and the three release-notes files.

13. **Where the argument fails**
    Real concessions: the `recovery` flag is parsed by signon and carried
    through ytproxy's map and nothing acts on it, so R12's cryptographic erase
    is a decision and not a mechanism - the recovery wrap in the store is per
    master-key version (D12), not per secret; nothing anywhere measures what
    column encryption costs, so R3 has no figure to print for a sealed read, a
    sealed write or an apply over a table of known size; "transparent" holds
    for bare reads and simple keyed writes only, and the refusal list is the
    application redesign no source works through; in place, a row's state is
    decided by its version column and never by its bytes, so a mis-set version
    column is a wrong answer with no error; and the proxy is by design the
    single place a plain value exists. Backed by ytproxy/src/colenc/map.rs and
    source.rs (`recovery` carried, unused), yt-cluster/ytserv/skv-secrets.md
    §D12, secrets.md R15/G15 and the DPoP note in §"Review against security
    best practice", and the absence of any colenc entry in
    yt-cluster-lite/tests/BENCH.md.

14. **What follows**
    Hands off the three threads this chapter deliberately keeps short: ch 14
    takes the proxy's in-and-out rewrite surface itself (RowDescription,
    DataRow, literals and Bind, the envelope CHECK that makes a miss fail
    closed); ch 15 takes the rotate job together with revocation and the
    operator's recovery key; ch 18 takes `yt_audit` as an audit record meant
    to be read. Backed by cap/PLAN.md §4 Part 3 rows 14, 15 and 18, and by
    secrets.md §"Review: encryption in ytproxy" and R9, which are those
    chapters' named sources.

## What no source provides

- No measurement of any kind. There is no latency or throughput figure for a
  sealed read or write, no cost for the apply job over a table of known size,
  no key-cache hit rate, and no cost for the cluster-wide use counter in etcd.
  yt-cluster-lite/tests/BENCH.md has no colenc entry. R3 therefore has nothing to
  print, and the chapter cannot price column encryption at all - which is
  awkward for a book whose Part 1 priced every commit level.
- No end-to-end automated check of the engine. topology/34d_colenc.sh covers
  the cluster's audit table and the leader's job approval only, and says so in
  its own header; the labac integration rig (yt-cluster-lite/tests/labac/) still
  builds host/ on signon 1.1 and schema_guard_tokio 2.5, so it exercises none
  of this; demo 3 is a scripted demonstration with no assertions. The chapter
  can claim Tested for the proxy's unit-level behaviours and for the cluster's
  job gate, and nothing broader.
- Nothing is published. ytproxy 0.3.0, signon 1.2.0 and schema_guard_tokio
  2.6.0 each open with "Not published yet", and the publish order is still an
  owner's step. A reader cannot install what the chapter describes, and no
  source gives a date.
- No application-side story for the loss of indexing. Every source lists what
  is refused on an encrypted column; none shows an application that filtered,
  sorted or joined on a column and was changed to stop. A working engineer's
  first question - what do I do about the WHERE clause - has no answer in the
  material.
- No procedure for the divergence the design names. secrets.md states that the
  same value written on two nodes becomes two ciphertexts, "a conflict the
  copies would not have had in plain", and then says nothing about how recon
  or the cluster's self-healing resolves one. Part 1's divergence chapters
  predate the subproject.
- No comparison with the alternatives a reader already knows: pgcrypto,
  PostgreSQL TDE forks, and client-side or proxy-side products in the same
  shape. The sources never make the comparison, so it has to come from those
  products' own public documentation under R5.
- Standards background must come from outside the repos: NIST SP 800-38D (GCM
  nonce budget and AAD), SP 800-57 part 1 §6.1 (key hygiene) and part 2, SP
  800-88 (cryptographic erase), and Bell-LaPadula no-write-down for the
  label-integrity argument. The review table cites these by name but does not
  explain any of them.
- The `type` field's exact semantics for a binary client are only in code.
  plain.rs settles that the sealed form is the value's text form for every
  type but bytea, and that a binary parameter or result is accepted only where
  the binary form is the text's bytes (text, varchar, json, xml), jsonb's
  version-byte form, or bytea's - and refused otherwise. No prose document
  states this, so the chapter is reading source for it.

## In the contract, in no source read

- The part-level status warning in PLAN.md §4 Part 3 - "a substantial share of
  the LABAC enforcement story is Design as of 2026-11-21" - does not hold for
  this chapter and the chapter must correct it rather than repeat it. P7 is
  marked done, the engine exists in ytproxy/src/colenc/ with tests, and the
  three release-notes files describe it as shipped-but-unpublished. Writing
  this chapter as Design would be false.
- secrets.md's own sentence "The column encryption is not built: these are
  rules for its design, nothing to work around today unless said" is
  superseded inside the same file by §Subproject's opening "Built (P7,
  2026-11-26)" and by the implementation plan's P7 **done** row. The chapter
  cannot cite the first line without the second, and the plan's thesis wording
  ("as a subproject") inherits the stale framing.
- Drop-in transparency is not supported. The sources' own term is "transparent
  DB column encryption", but every source that describes the engine lists what
  it refuses - comparisons, ORDER BY, GROUP BY, functions, COPY, cursors, SQL
  PREPARE, INSERT ... SELECT, ON CONFLICT DO UPDATE, an UPDATE of a key. The
  chapter can claim transparency for bare reads, RETURNING, INSERT ... VALUES
  and keyed UPDATE, and nothing more.
- R12's cryptographic erase is a decision with no implementation. The
  `recovery` flag is read by signon (src/labac.rs) and carried through
  ytproxy's map (src/colenc/map.rs, source.rs) and nothing in the engine acts
  on it; the store's recovery wrap is per master-key version
  (ytserv/skv-secrets.md D12), not per secret. "Without a recovery copy,
  deleting the key erases the data for good" cannot be stated as behaviour.
- A deterministic equality mode is not built. secrets.md's review mentions
  AES-SIV as the only way to get equality and says to keep it off by default;
  there is no SIV and no deterministic path anywhere in ytproxy. The chapter
  must say equality is not available, not that it is available and
  discouraged.
- G23 - K rows have no integrity - is left **open** in secrets.md's own review
  table. R4 keeps an unpatched weakness out of the book, so the chapter cannot
  use it even though it sits in this work's review, and must stop at the
  mechanism (a changed K row fails its fingerprint check and is refused).
- The owner's dated decision log, the per-phase token and line estimates, and
  the named reviewers' finding tables in secrets.md are internal under R4. The
  chapter may carry the resulting rules as mechanism and the status as status;
  it may not reproduce the deliberation, the dates-plus-owner attributions, or
  the open TODO rows.

## On the sources

Both sources the plan names exist, at the paths and under the headings it
gives. signon/README.md §"Groups that encrypt columns (`labac_groups`)" is at
line 279 of signon/README.md (41,968 bytes); secrets.md §"Subproject:
transparent DB column encryption" is at line 323 of yt-cluster/secrets.md
(64,179 bytes). Between them they are about 8 K of directly relevant prose,
and the adjacent §"Review: encryption in ytproxy" (l.280-322), the R1-R19
best-practice table (l.409-480), §"Repos to modify", §"P7 decisions" and the
G1-G34 review table (l.556-597) add roughly another 25 K that is about this
chapter and nothing else. This is the best-sourced chapter in Part 3 and
contradicts the part's "thin" rating in PLAN.md §"Source volume per part".
Four sources the plan does not name turned out to be load-bearing, and each is
MIT-licensed and therefore publishable under R4 - which also answers, for this
chapter, the open R4 question about naming internal identifiers:
`labac_groups`, the `enc` scale, the `YTE1` envelope, `colenc` and its config
keys are all published in the projects' own public READMEs.  -
ytproxy/README.md §"Column encryption (feature `colenc`)" (l.315-363) - the
whole contract in one page, with the `[colenc]` TOML. MIT.  -
ytproxy/src/colenc/ - 3,636 lines over 15 files, each module opening with a
doc header that states its rule and cites the review finding it answers; 21
`#[test]` functions in envelope_test.rs (3), map_test.rs (4), plain_test.rs
(1), plan_test.rs (10), wire_test.rs (3). The named tests are what the
chapter's Tested claims rest on.  - schema_guard/src/table.rs `encryption_sql`
+ src/schema.yaml (`encrypted`, `labelAdmin`) + release-notes/2.6.0.md - the
PostgreSQL-side half: the envelope CHECK added NOT VALID, the version column
made when undeclared, and the REVOKE-then-GRANT of column-level UPDATE each
run. MIT.  - yt-cluster/ytserv/src/state/colenc_job.rs (372 lines) - the
leader's side of apply/revert/rotate, with BATCH=500, FRESH=3600 and the
compaction pass.  Evidence of exercise, with its limits:
yt-cluster-lite/tests/topology/34d_colenc.sh (104 lines, C1-C5) is in run_a.sh's
PART_3 list, and its own header says ytproxy's sealing and opening are left to
unit tests. yt-cluster-lite/tests/demo/labac/ is a complete worked path -
fixture.sh gives people `enc/2` and `enc/3` groups, prepare.sh builds ytproxy
`--features colenc` and enrolls it in the store with the operator approving on
the leader, schema.yaml declares `docs.file` as the column the group `staff`
encrypts, and director.sh scene 5 has the operator store a PDF, the boss read
it back through pdf2text, and the node show only the envelope. That is the
chapter's best illustration and it is a demonstration, not a check.  Also read
for orientation and not cited as evidence:
cap/p1/16-consistency-as-configuration.md (house style, the shape of "Where
the argument fails"), cap/p4/01-the-glue-moved-into-the-database.md (the
part-contract framing this chapter follows), cap/p3/00-part.md, cap/part3.md,
yt-cluster/ytserv/skv-secrets.md (D12, for the recovery-wrap finding), and
vkrinitsyn.github.io/yt/pillars.md (only pillar 14 is relevant, and only as
the store this chapter depends on).  Nothing named by the plan was missing.
Two things named in the plan's own prose turned out stale rather than absent:
the part's 2026-11-21 Design warning, and secrets.md's "not built" line - both
listed under unsupported.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Шифрование объявляет группа, а не таблица
2. Что JSON группы говорит о каждой колонке
3. В объявлении стоит имя секрета, а не ключ
4. `enc` - второй уровень, рядом с `sal`
5. Накопительные уровни - слабое разделение обязанностей, и это было
   осознанным решением
6. Конверт привязывает значение к колонке, ключу и строке
7. Карта колонок отказывает ещё до начала сессии
8. Что теряют база и кластер на шифрованной колонке
9. Apply, revert и rotate - это кластерные задания, а не скрипт миграции
10. Колонка не зашифрована, пока жив прежний открытый текст
11. Отказ - ответ по умолчанию, а значение, которое не открылось, завершает
    сессию
12. Что построено, что покрыто и что не опубликовано
13. Где аргумент не работает
14. Что дальше
