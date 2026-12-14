---
published: false
---

# 3.14 Filtering input and output - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 28 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Why the plain value may exist only in the proxy**
   Settles the placement decision: a plain value inside PostgreSQL has seven
   documented exits - log_statement and log_min_duration_statement with bind
   parameters, log_min_error_statement, pg_stat_statements (track_utility on
   by default, so a SET carries its text), pg_stat_activity, auto_explain and
   pgaudit, a custom setting readable back by the session itself, and an error
   message's DETAIL - which is why the filter is in ytproxy and not in the
   extension; the cluster then stores and replicates ciphertext and every log
   and the cluster WAL see only that. Source: yt-cluster/secrets.md §Review:
   rls as a role switch (the 'Where a secret shows in PostgreSQL' table) and
   §Review: encryption in ytproxy ('Yes, ytproxy is the better place').

2. **The rewrite happens on the parse tree, never on the text**
   Settles the mechanism's one invariant: ytproxy changes a statement on its
   SQL parser's tree, so a name inside a string or a comment is left alone; a
   simple Query and a Parse are rewritten alike, and a statement Parsed again
   on another node is the rewritten one. Also names the parser - sqlparser
   0.52 with the visitor feature - so the reader knows the filter's reach is a
   third-party grammar's reach. Sources: ytproxy/README.md §Rewriting the SQL;
   ytproxy/src/rewrite.rs module doc; ytproxy/Cargo.toml.

3. **The way in was always rewritten; the way out was only forwarded**
   Settles the asymmetry the chapter exists to explain, in the source's own
   words: 'ytproxy already rewrites what comes in (lsr, rewrite.rs); what goes
   out it only forwards today' - row filtering needed no output path because
   the node returns only rows the rewritten statement selected, while column
   encryption needs one. Dates the change to ytproxy 0.3.0 (feature colenc),
   and states that 0.3.0 is written up as not yet published. Sources:
   yt-cluster/secrets.md §Review: encryption in ytproxy;
   ytproxy/release-notes/0.3.0.md.

4. **The filter reaches what the statement names, and nothing else**
   Settles the coverage rule for the input path: a read of a covered table in
   a join, a subquery, a CTE or a union gets its predicate, a path gets an
   EXISTS, an unqualified name is resolved along the search path, and `*` is
   expanded from the schema map - but a view or a function that reads a
   covered table is invisible to a filter that works on the text's names, so
   the remedies are covering the view itself (`orders*` covers partitions and
   children), keeping direct grants, or the rls mode. Defers the mode choice
   to chapter 11. Sources: ytproxy/README.md §The lsr rewrite;
   ytproxy/src/colenc/plan.rs module doc (name resolution, `*` refused without
   the map's columns).

5. **Failing closed is a list of refusals, and the list is the design**
   Settles that the filter's security property is a deny list of statement
   shapes rather than a proof: under `enforce` ytproxy refuses a DO block, a
   CREATE of a function, procedure, view, rule or trigger, `TABLE t`, an
   INSERT from a query, an INSERT that updates on conflict, a COPY of a
   covered table, an UPDATE that moves a row along its path or sets the
   covered column to an id the subject may not update, a session with no
   subject, and any statement it cannot parse that names a covered table -
   42501 - while without `enforce` such a statement goes on as written with
   whatever predicates could be added. Also: a string of more than one
   statement is refused and PREPARE and LOAD are off the safe list. Sources:
   ytproxy/README.md §The lsr rewrite; yt-cluster/arch1_22.md §6 (Review
   2026-11-21); yt-cluster/secrets.md R11.

6. **The statements ytproxy answers itself and never passes on**
   Settles that part of the input filter is terminating rather than rewriting:
   `SET labac.level`, `SET labac.level.<name>` and `RESET labac.level` are
   answered by ytproxy between transactions and never sent to a node, a level
   above the subject's own or above the token's is refused 42501, `SET
   labac.token` sent any other way (the extended protocol, mid-batch) is
   refused and never sent, and SET ROLE, SET SESSION AUTHORIZATION and
   set_config of the role are refused for a person and in the rls mode. The
   admin endpoint's SHOW commands are answered as data from the proxy's own
   state. Sources: ytproxy/README.md §[security] Levels and §the admin
   endpoint; yt-cluster/arch1_22.md §6 (Review 2026-11-21 ytproxy items).

7. **Sealing on the way in: a literal, a Bind, and a key taken first**
   Settles the write path exactly as built: a value of INSERT ... VALUES or of
   `SET col = ...` in an UPDATE that names its row by key is sealed - a
   literal at once in a simple query, a literal turned into a parameter
   ytproxy adds in the extended protocol, a client parameter sealed at each
   Bind with the Parse's type forced to bytea (oid 17); a key the INSERT left
   to the table is taken first (a uuid made in the proxy, an integer from the
   column's sequence, for which the session's node user needs USAGE) because
   the key is in the AAD; the version column is set to the key's name. What
   may be sealed is also bounded: the value's text form for every type but
   bytea, binary accepted only where the binary form is the text's bytes
   (text, varchar, char, name, json, xml), jsonb's version byte, or bytea's,
   anything else in binary refused; and a key column must be an integer, a
   uuid or text, because the proxy must write the key as PostgreSQL prints it.
   Sources: ytproxy/src/colenc/plan.rs, wire.rs (parse_types, bind), plain.rs;
   yt-cluster/secrets.md R4, G16.

8. **Opening on the way out: a pack that carries the statement's own tag**
   Settles the output mechanism and corrects the design it replaced. The
   design said the way out would be found from the protocol: a RowDescription
   names a plain column's table OID and attribute number, so a
   declared-encrypted column's DataRows would be opened and its advertised
   type changed from bytea to the declared one, while an expression, a view or
   a function result - having no table OID - would go out as closed
   ciphertext. As built, a read of an encrypted column (a bare column of the
   outer select list or of RETURNING) is instead rewritten into a pack the
   node computes and returns: `YTP1 | tag (16) | column index (u16) | key
   length (i32) | the row's key | envelope`, where the tag is the statement's
   own random value with a zero first byte, so a value is opened only for the
   statement that asked at the column it named - a plain column whose bytes
   look like a pack, or a pack from another statement, is not one; the
   client's types come from the node's RowDescription and
   ParameterDescription. Sources: ytproxy/src/colenc/envelope.rs (Pack),
   plan.rs, wire.rs; yt-cluster/secrets.md §Review: encryption in ytproxy (the
   design) against §Implementation plan P7 'as built'.

9. **The envelope's AAD, and what the CHECK cannot prove**
   Settles what binds a ciphertext to its place and what the database-side
   guard is worth: the envelope is `YTE1 | name length (u8) | key name | nonce
   (12) | ciphertext | tag (16)`, AES-256-GCM, with AAD framing a constant
   label, the column `db.schema.table.column`, the key's name and the row's
   primary key as PostgreSQL prints it (a composite's parts joined by a zero
   byte), so a value copied to another row, column or key does not open; the
   key's name - never the key - says which of the column's keys opens it,
   which is what makes a rotation readable. The CHECK schema_guard puts on the
   column proves a shape, not authenticity: it was fixed from a 4-byte prefix
   test to the envelope's whole shape, and for an in-place column a row's
   state is decided by its version column, never by its bytes. Sources:
   ytproxy/src/colenc/envelope.rs; yt-cluster/secrets.md R4, R15, G5, G15.

10. **What the column can no longer do - in the database, and in the cluster**
    Settles the price, in two registers. In PostgreSQL: no comparison, sort,
    LIKE, index, JSON operator or GIN on the column, so ytproxy refuses a
    comparison (IS [NOT] NULL excepted), ORDER BY, GROUP BY, a function's
    argument, a subquery's or CTE's select list, COPY, a cursor, SQL-level
    PREPARE, INSERT ... SELECT into one, ON CONFLICT DO UPDATE of one, and an
    UPDATE of the key of a table that has one. In the cluster, the part only
    this book can say: a document table's path-by-path JSON merge is gone
    because an encrypted value merges whole, and the same value written on two
    nodes is two ciphertexts under random nonces - a conflict the plain copies
    would not have had. Sources: yt-cluster/secrets.md §Review: encryption in
    ytproxy; ytproxy/README.md §Column encryption; ytproxy/src/colenc/plan.rs.

11. **A refusal is three texts: the client's, the log's and the audit's**
    Settles the output filter nobody thinks of as one: what a refusal is
    allowed to tell. A rejected token tells the client only that the token is
    refused while the log says why, and a token login is accepted only under
    `token_user` so that the question asked reveals no user names; a refusal
    carried as a DETAIL was moved into the primary message because a terse
    client does not show DETAIL (nightly 2026-11-27, N4); each decrypt,
    encrypt, label update, job request and refusal is written as who, which
    column and which rows - never a value - to the log and, with `audit_url`,
    to the extension's append-only synced `yt_audit`, with a refusal and a
    value that does not open going to `yt_alert` as well; and the admin
    endpoint leaves user, database and application names and client addresses
    out of its rows unless `admin_detail` is set. Sources:
    yt-cluster/arch1_22.md §6; yt-cluster/secrets.md R9, R10, N4;
    ytproxy/README.md §Column encryption, §the admin endpoint.

12. **Keys live in the session, not in the pool**
    Settles the hazard a filtering pooler creates and how it is bounded: keys
    are held per client session for `key_ttl_sec` and no longer than to its
    next idle point, then zeroed; keeping them out of swap and core dumps is
    the service unit's job (`MemorySwapMax=0`, `LimitCORE=0`) after mlock and
    PR_SET_DUMPABLE were dropped as crates; each key's encryptions are counted
    cluster-wide in etcd under `/colenc/uses/<secret>` in blocks, warning past
    2^31 and sealing nothing near 2^32. The pooling rules behind it: a backend
    that was left state is reset with DISCARD ALL before another session takes
    it, and a statement planned before the column map changed is planned again
    at its Bind or refused. Sources: ytproxy/README.md §Column encryption and
    §Session state; yt-cluster/secrets.md R8, R14, R16, G14, G32,
    §Dependencies this work added.

13. **Status: built and unit-tested, absent from the end-to-end check**
    Settles R2 for the chapter in one table. Shipped and tested: the lsr
    rewrite and the rls entry, covered by the public labac environment
    (FerrisKey, signon, schema_guard, ytproxy in both modes, six people, four
    table shapes), whose checks state that both modes give the same rows and
    differ only in that an lsr refusal inside an open transaction is FATAL
    where an rls one is an ERROR, 42501 either way. Built but not published
    and not in any end-to-end check: column encryption - ytproxy 0.3.0,
    feature colenc, roughly 31 unit tests across its nine modules, nothing in
    yt-cluster-lite/tests/labac mentioning it. Design only: deterministic equality
    (AES-SIV). Sources: yt-cluster-lite/tests/labac/README.md;
    ytproxy/release-notes/0.3.0.md; ytproxy/src/colenc/*_test.rs;
    yt-cluster/secrets.md §Implementation plan.

14. **Where the argument fails**
    Concedes, each from a source: the filter's reach is its parser's reach, so
    a statement sqlparser cannot read is refused under `enforce` and passed
    without it; the allow-list was demonstrably incomplete when reviewed - a
    view, MERGE and a table from a query passed beside an encrypted table
    (G12), a search path set in the same text resolved names differently
    (G13), a label column set through a tuple assignment or ON CONFLICT DO
    UPDATE escaped the admin check (G1), and the rewrite's own join alias
    collided with a client's `ytp_j1` and let a statement through unfiltered
    (arch1_22 review 2026-11-22); a literal written into a prepared
    statement's text stays in ytproxy's memory as long as the statement, and a
    revert writes plain values as bound parameters, which statement logging
    with parameters would show - both recorded as left as written; erasure
    without a recovery copy is an operator procedure, not a feature (R12); and
    nothing in any source read gives a figure for what the parse, plan, seal
    and open cost per statement, so R3 forbids this chapter a performance
    claim of any kind. Sources: yt-cluster/secrets.md G1, G12, G13, P7 'Left
    as written', R12; yt-cluster/arch1_22.md §6.

15. **What follows**
    Hands over: chapter 15 takes the key the pack names and the use counter
    this chapter stops at and turns them into rotation, revocation and the
    recovery key; chapter 18 reads back the `yt_audit` rows this chapter
    writes; chapter 19 is the labac environment in full, and states which of
    this chapter's mechanisms it does not exercise. Source: cap/PLAN.md §4
    Part 3.

## What no source provides

- No number anywhere. No source read gives the cost of the parse-and-plan
  pass, of a seal or of an open - per statement, per row or per column - and
  no benchmark in yt-cluster-lite/tests measures ytproxy at all. Under R3 the
  chapter cannot say the filter is cheap or expensive, which is the first
  question a working engineer asks of a proxy that parses every statement.
- No end-to-end check for the output path. yt-cluster-lite/tests/labac exercises
  lsr and rls row filtering only; no script seals a column and reads it back,
  so every colenc claim in this chapter rests on module-level unit tests and
  on the implementation note in secrets.md.
- No captured protocol trace. The in and out paths are described in prose
  (Parse types, Bind, RowDescription, DataRow packs) but no source shows one
  statement's messages before and after the rewrite, which is the figure and
  the worked example this chapter most needs.
- No compatibility survey. The refusal list rejects shapes ordinary ORMs emit
  by default (ORDER BY, GROUP BY, cursors, INSERT ... SELECT, COPY), and
  nothing says what share of real application SQL survives `enforce` on an
  encrypted column - so the chapter can list the refusals but cannot price
  adoption.
- The parser's limits are undocumented. Because an unparseable statement
  naming a covered table is refused, sqlparser 0.52's PostgreSQL coverage is
  the filter's coverage; no source enumerates what it fails to parse.
- What the node's own log holds after a rewrite is not stated. The chapter can
  say the node never sees a plain value, but no source says what a rewritten
  statement looks like in log_statement or pg_stat_statements once envelopes
  are literals, which is the natural follow-up to the chapter's opening table.
- Russian terminology. The sources coin 'envelope', 'pack', 'fail closed' and
  'label' in English only; the mirrored edition has to settle Russian terms
  for them, and no glossary entry exists yet (Appendix A is unwritten).

## In the contract, in no source read

- 'Redact on the way out' in the plan's thesis is wider than the sources.
  There is no generic output redaction: no masking, no partial value, no
  per-level projection of a plain column. The only output transformations any
  source supports are opening an envelope for a session entitled to it,
  leaving ciphertext closed otherwise, and omitting names and client addresses
  from the admin endpoint's rows. A chapter promising redaction in the
  data-masking sense would be inventing it.
- The design's output mechanism - identifying an encrypted column by the
  RowDescription's table OID and attribute number and rewriting its advertised
  type from bytea to json/jsonb/text - was not what was built; the built path
  is the YTP1 pack with the statement's own tag. The chapter must present the
  OID approach as a superseded design, not as the mechanism.
- Deterministic equality through AES-SIV is named in the review as the only
  way to keep equality, to be kept off by default. Nothing in ytproxy's
  Cargo.toml, envelope.rs or release notes shows it exists; it is design, and
  the chapter cannot describe its behaviour, only its absence.
- The review's AAD (table, column, key id, row primary key) and the built AAD
  (a constant label, the column path, the key's name, the row key) are not the
  same list. Only the built one can be stated as the mechanism.
- mlock and PR_SET_DUMPABLE appear in R8 as decided key hygiene but were
  removed from ytproxy as dependencies; no source claims the process is
  unswappable or undumpable by its own code, only that the service unit should
  set MemorySwapMax=0 and LimitCORE=0. The chapter cannot credit the proxy
  with memory protection it does not implement.
- No source states the behaviour of an error message or NOTICE that embeds an
  encrypted column's value on the way out (a unique-key DETAIL, a failed
  cast). The chapter cannot assert that such a path is closed, only that the
  database holds no plain value to leak.

## On the sources

PLAN.md §4 Part 3 names exactly one source for chapter 14: `secrets.md`
§Review: encryption in ytproxy. That section exists (yt-cluster/secrets.md,
lines 280-322, ~45 lines) but it is a design review dated 2026-11-26 whose
output path was superseded by what was built days later, so the plan's single
named source is, on its own, the wrong description of the shipped mechanism.
The real ground truth for this chapter is the ytproxy repository, which
PLAN.md's "Where the source material is" table does not list at all - it
routes "everything else" to yt-cluster/. Read and used: ytproxy/README.md
(34.8 K; §§Rewriting the SQL, [security], The lsr rewrite, Column encryption
(feature colenc), Session state, TLS, the admin endpoint),
ytproxy/release-notes/0.3.0.md, ytproxy/Cargo.toml (the feature graph labac /
skv / colenc / opa), and the module documentation of ytproxy/src/rewrite.rs,
src/rewrite_labac.rs and src/colenc/{mod,plan,wire,envelope,plain,access}.rs,
which carry the envelope and pack byte layouts, the type and key-type limits,
and the refusal list in the authors' own words. Recommend PLAN.md add a row
for ytproxy (ytproxy/) and amend the chapter-14 row to "ytproxy/README.md
§§Rewriting the SQL, Column encryption; ytproxy/src/colenc/; secrets.md
§Review: encryption in ytproxy (design, superseded)". Also read:
yt-cluster/secrets.md §§The rule, Roots, YT Cluster, Review: rls as a role
switch, Subproject: transparent DB column encryption, Review against security
best practice (R1-R19), Repos to modify, P7 decisions, Implementation plan
with P7 as-built, Reviews of P3b/P4/P5/P7 (G1-G34), the nightly of 2026-11-27
(N1-N7), Dependencies this work added; yt-cluster/arch1_22.md §6 Security
modes, persons and the schema map (the 2026-11-21 and 2026-11-22 review items
are the best record of the input filter's defects);
yt-cluster-lite/tests/labac/README.md (the public end-to-end environment - and the
confirmation, by a search of the whole directory, that it says nothing about
colenc). Licensing under R4: yt-cluster/secrets.md and arch1_22.md are
internal, so the chapter uses mechanisms and public identifiers only and
reproduces no decision log, owner attribution or dated deliberation;
secrets.md §Findings is mechanisms-only, and the two items still open there
(G23, K rows have no integrity, and W1, the app key's derivation) must not be
published as weaknesses - the chapter touches neither. yt-cluster-lite/tests is
PolyForm Noncommercial and public, so the labac environment can be quoted and
cited. ytproxy declares MIT in its LICENSE and Cargo.toml and secrets.md
§Dependencies states "ytproxy is open source: it takes nothing of the
cluster's own code", so quoting its README and module docs appears permitted -
but R4's table does not list it, and whether github.com/DBinvent/yt-proxy is
already public should be confirmed with the author before the chapter quotes
it in print. Scope boundaries honoured: chapter 11 owns the lsr-against-rls
choice, chapter 12 the schema declaration, chapter 13 the labac_groups JSON
and the 0-6 enc levels, chapter 15 rotation and recovery, chapter 18 reading
the audit, chapter 19 the labac environment; this skeleton cites them rather
than restating them (R7). The chapter's stub and status file already exist at
cap/p3/14-filtering-input-and-output.md and 14_status.md, both carrying the
plan's one-line contract. Projection: 28 K rather than the median 22 K because
the mechanism is documented down to byte layouts and because the
design-against-built gap on the output path is itself a section; it is not
padding, and if the ytproxy repo had to be dropped as a citable source this
would fall to a 10 K chapter built on 45 lines of design.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Почему открытое значение может существовать только в прокси
2. Переписывание идёт по дереву разбора, а не по тексту
3. Вход переписывали всегда, выход только пересылали
4. Фильтр достаёт только то, что названо в запросе
5. Отказ по умолчанию - это список отказов, и этот список и есть устройство
6. Запросы, на которые ytproxy отвечает сам и не передаёт дальше
7. Упаковка на входе: литерал, Bind и ключ, взятый заранее
8. Распаковка на выходе: пакет с метой самого запроса
9. AAD конверта и то, чего не доказывает CHECK
10. Чего колонка больше не умеет - ни в базе, ни в кластере
11. Отказ - это три текста: клиенту, в журнал и в аудит
12. Ключи живут в сессии, а не в пуле
13. Статус: собрано и покрыто юнит-тестами, но не входит в сквозную проверку
14. Где довод не работает
15. Что дальше
