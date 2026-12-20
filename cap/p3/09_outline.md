---
published: false
---

# 3.09 LABAC defined - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 28 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **LABAC ships in signon and is tested there; everything outside signon is
   dated separately**
   Status before model, as the part's warning requires: built and tested in
   signon (an internal note, "[done] ... 181 tests with every
   feature, 85 with the defaults", 2026-11-21), 27 test functions in
   signon/src/labac_test.rs, feature-gated (`labac`), and the release that
   adds the `enc` level is not published yet (signon/release-notes/1.2.0.md,
   "Not published yet"); the enforcement halves have their own dates and
   belong to chapters 11-14.

2. **Seven tables are the whole model**
   The model enumerated from its schema, not from prose: `labac_rules`,
   `labac_levels`, `labac_subjects`, `labac_resources`, `labac_entries`,
   `labac_actions`, `labac_groups`, each with the one sentence its own
   `description` gives it, applied by `signon::migrate()` after `schema.yaml`
   and only in a build with the feature (signon/schema_labac.yaml).

3. **An attribute says which rows; a level says how far up**
   The chapter's thesis, in the system's own words: the request was "like
   clearance ... users with higher level automatically having access to lower
   level resources" and the answer "not a list of groups as all departments,
   but compare with access level" - a second kind of access beside dml, ANDed
   with it (an internal note, §"[done] Levels - the security access
   level, sal").

4. **The subject is what labac knows of a person**
   `Subject`: groups, labels, `pg_roles` in rule order, `levels`,
   `rule_levels`, an optional ceiling and a version any access change bumps -
   with the detail most readers miss, that a label carries its own level and
   an entry matched through a label of level L gives at most L
   (`Subject::label_level`, `Acl::entry_level` in signon/src/labac.rs;
   `labac_subjects` and `labac_rules.level` in schema_labac.yaml; the module
   header of labac.rs states the label-condition rule). The rules that produce
   it are chapter 10's.

5. **The action scale is cumulative; the ceiling caps it and no named level**
   `ACTIONS` select 1, insert 2, update 3, soft_delete 4 (an UPDATE that sets
   the table's soft-delete column), delete 5, ddl 6, overridable per kind
   through `labac_actions`; a level does its action and every one below; the
   ceiling caps what entries give and explicitly never a named level - two
   scales, one of which is capped (signon/src/labac.rs `ACTIONS`,
   `default_action_level`, `Acl::action_level`, `Rule.ceiling` doc;
   schema_labac.yaml `labac_actions`, `labac_rules.ceiling`).

6. **Named levels: `sal`, and any other name a table declares**
   `SAL` is the name a declaration that names none gets; `level_name_ok`
   bounds a name to 63 chars of letters, digits and `_`; `effective_levels`
   puts a person's `labac_levels` row over what the rules gave, name by name;
   no rule and no row is 0, and 0 reaches no row of a table that declares the
   level, as does a row whose level is NULL (signon/src/labac.rs `SAL`,
   `level_name_ok`, `effective_levels`; schema_labac.yaml `labac_levels`;
   an internal note levels bullets). `enc`, chapter 13's, is the proof that the
   name is reusable.

7. **A level asked for is never above your own**
   Least privilege inside the model: `GET /labac/token?level=2` or
   `?level.review=1` mints a token whose top is the level asked, above your
   own is 403, and a session may lower it further with `SET
   labac.level[.name]`; the query parser decodes percent-encoding first and
   refuses a key that starts as a level's and is not one, rather than dropping
   it (signon/src/labac.rs `asked_levels`, `asked_from_query` with its [review
   2026-11-22] note; README §LABAC; an internal note "The level asked"; tests
   `the_levels_a_call_asks`, `tokens_and_levels`,
   `the_token_page_and_the_levels_asked` in src/labac_test.rs).

8. **The evaluator takes the highest matching entry, then caps it**
   The decision procedure spelled out: `Acl::level` walks the resource and its
   parents up to `MAX_DEPTH` 64, takes only `shared` entries above the
   resource itself, stops at a private resource, counts a person-scoped entry
   only while the person is in its group, returns 0 as a denial, applies the
   ceiling with `capped`, and reports `Why` - which entry and which label gave
   the level (signon/src/labac.rs `Acl::level`, `entry_level`, `Why`; test
   `levels_come_from_the_resource_and_its_shared_parents`,
   `a_shared_label_entry_is_judged_by_the_childs_label`).

9. **An entry on `*` crosses every department, and the level still holds**
   `ANY` = `*`: an entry on it gives the level on every resource of the kind,
   including ids `labac_resources` never lists and private ones, no resource
   may have the id `*`, and a label condition that reads the resource's own
   label gives nothing there; the attribute condition is then dropped from the
   statement and only the levels are compared - "a reviewer of every
   department, below the top secret rows" (signon/src/labac.rs `ANY`,
   `any_level`, `any`; README §LABAC; an internal note "All of a kind"; test
   `an_entry_on_every_resource`).

10. **What a level buys over plain ABAC: one comparison instead of a list of
    ids**
    The payoff, read off the generated SQL: an attribute condition is `column
    = ANY(labac.ids(kind, action))` built from `reach`/`predicate` over the
    resources that have rows, while a level is `labac.level('sal') >= 1 AND
    coalesce(t.sal, 0) <= labac.level('sal')` - a scalar compare that needs no
    enumeration and covers rows nobody registered
    (schema_guard/src/security.rs `SQL` with `labac.level`, `labac.ids`,
    `labac.any_id`; the asserted policy text in schema_guard/src/labac_test.rs
    around lines 642-667; `Acl::reach`, `Acl::predicate` in
    signon/src/labac.rs). Stated as shape, not speed: see "Where the argument
    fails".

11. **The same six numbers read as what people decide**
    `APPROVAL_ACTIONS` view 1, comment 2, recommend 3, approve 4, veto 5,
    override 6 on the same scale, so to approve is not yet to veto; a kind may
    set its own with `set_action`; what an approval is of, and what a veto
    does, is the caller's (signon/src/labac.rs `APPROVAL_ACTIONS` doc; README
    §LABAC; test `the_approval_scale`) - while an internal note's levels section
    still lists the approval scale's use in flows with etcd, rppd and signon
    as not built, which is chapter 16's subject.

12. **OPA answers a named level when clearance lives elsewhere**
    The escape hatch and its fail-closed rule: `Opa::new(url, kinds,
    cache_for)` is asked once per subject version and kind and may raise or
    lower signon's level for the resources it names, `Opa::with_named_levels`
    replaces a person's own named levels, the ceiling still caps whatever it
    returns, a resource it does not name keeps signon's level, and no answer
    grants nothing of that kind - "no level is given on a guess"
    (signon/src/labac.rs `Opa`, `own_levels`; README §LABAC; test
    `opa_gives_the_levels_of_its_kinds`).

13. **Six people, four tables: the model as a fixture**
    The model made concrete by the environment that exercises it: `/dept/<d>`
    to an ABAC group, `/clearance/<n>` to `sal`, `/review/<n>` to a second
    named level; alice sales/sal 2, bob eng/sal 4, carol a reviewer on `*`
    with sal 3, dave two departments and sal 1, erin mapped by no rule and so
    no token at all, frank a department and no level, therefore no row of a
    table that declares one; and the four shapes a table's `security` can take
    (yt-cluster-lite/tests/labac/README.md §The fixture, with signon.json and
    schema.yaml beside it). The end-to-end verification claim itself is
    chapter 19's.

14. **Where the argument fails**
    Real concessions from the sources: ordinal cumulative levels are no
    separation of duties - one person may decrypt, rotate and abolish
    (an internal note R3, accepted rather than fixed); label integrity
    lives outside the model, since a row's writer could lower its level, and
    the answer is admin-only label columns and column privileges, not LABAC
    itself (an internal note R1, Bell-LaPadula no-write-down named there); `reach`
    enumerates only resources that have rows, so an entry on an unregistered
    id reaches nothing ([review 2026-11-21] in signon/src/labac.rs); a token
    is stale the moment the version moves, but who notices depends on a hook
    the embedder writes, and an internal note's part-5 note has ytproxy re-reading
    on a timer instead of watching the key; nothing anywhere measures the
    level compare against an id list; and LABAC appears in none of the 30
    pillars (vkrinitsyn.github.io/yt/pillars.md has no mention), so it is a
    subsystem with no public promise attached to it yet.

15. **What follows**
    Hands off precisely: chapter 10 the mapping rules and the subject's
    version in the token, 11 the three places this model can be enforced, 12
    how a table declares a level through `security: {schemaPath: {dml, sal,
    ...}}` and Schema Guard's modes (schema_guard/src/security.rs; an internal note
    "[done] The mode"), 13 the `enc` level and the groups that encrypt
    columns, 16 the approval scale as a flow, 18 the `Why` answer as an audit
    record.

## What no source provides

- No measurement of the claim the chapter's payoff section rests on: nothing
  times or sizes a level comparison against an id-list predicate, and nothing
  bounds how large an in-memory `Acl` may grow (resources and entries are
  HashMaps loaded by `load_acl`). The chapter can argue shape, not cost.
- No standards framing inside any source. NIST SP 800-162 (ABAC), RBAC and
  Bell-LaPadula/MLS are nowhere in signon's docs; the only standards cited
  near this material are in an internal note's review table (OWASP ASVS V4, NIST SP
  800-53 AC-5/AC-6) and they are about label integrity, not about the level
  model. The 'why a level' half must import that background and mark it as
  background.
- No written rationale for the numbering itself: why select 1 ... ddl 6, why
  DDL sits on the same scale as DML, why six and not more. The constants are
  stated everywhere and justified nowhere.
- Nothing on renumbering: no source says what an organisation does when its
  clearance scheme changes (levels are smallint with no migration story, and
  `labac_levels` rows are per person and per name).
- Dated status is inconsistent across sources and no source restates it at one
  date: an internal note's 2026-11-21 part-5 note lists 'a person's subject through
  ytproxy (a JWT login)' as not built, while the 2026-11-22 fixture in
  yt-cluster-lite/tests/labac runs a person's token through ytproxy in both modes;
  signon 1.2.0 is 'not published yet'. The chapter must date each claim to the
  file it came from and say which it could not resolve.
- No audit evidence for the level path. signon 1.2.0 adds audit of label and
  grant changes only; nothing records that a person read at level N, which is
  what an auditor would ask for (chapter 18's problem, but it bears on this
  model's defensibility).

## In the contract, in no source read

- 'What it buys over plain ABAC' as a quantified claim. The sources support
  the structural argument (one scalar compare, no enumeration, reaches
  unregistered rows, the attribute condition dropped under an entry on `*`)
  and give the owner's stated motive, but no source compares LABAC with ABAC
  as defined by anyone, and none measures the difference. Any efficiency
  sentence beyond 'this is the shape of the generated condition' is derived at
  best.
- A threat-model justification for levels. an internal note touches no-write-down
  and separation of duties only as review findings about labels and encryption
  levels; no source argues that levels close a threat that attributes leave
  open.
- LABAC as a pillar-level promise. pillars.md (30 pillars) does not mention
  LABAC, levels or access control beyond secret management (23) and audit
  readiness (24), so the chapter cannot present the model as part of the
  published pillar set.
- Any claim that the approval scale is in use. The constant, its per-kind
  override and a test exist in signon; an internal note's levels section still
  lists the flows that would consume it as not built.

## On the sources

"Read in full or in the relevant part: signon/README.md §§'Without a browser
... key-range permissions', 'LABAC: Leveled Attribute-Based Access Control
(feature labac)', 'Groups that encrypt columns', 'Service accounts', 'Keys and
what the tables keep (1.2.0)' (README is 42.0 K; the LABAC section itself is
~7 K and dense); signon/schema_labac.yaml (10.1 K, all seven tables);
signon/src/labac.rs (61.8 K - module header, Rule, Subject, the level
functions, Acl, Opa, LabacConfig); signon/src/labac_test.rs (48.5 K, 27 test
functions, names listed); signon/release-notes/1.2.0.md and version.md;
an internal note 'signon labac feature' and '[done] Levels - the
security access level, sal' plus '[done] The mode'; an internal note
(greps for labac/level: the encryption level table, R1/R3/R5/R7, P3a/P7 status
rows, V1); schema_guard/src/security.rs header and its `SQL` constant, and the
asserted policy text in schema_guard/src/labac_test.rs;
yt-cluster-lite/tests/labac/README.md (8.1 K, the fixture and what the checks
show); vkrinitsyn.github.io/yt/pillars.md (9.0 K, no LABAC mention). House
style absorbed from cap/p1/16-consistency-as-configuration.md (29.9 K, 13 H2)
and cap/p4/01-the-glue-moved-into-the-database.md (15.8 K, 10 H2);
cap/p3/00-part.md and cap/p3/09-labac-defined.md stub read. Notes on the
plan's named sources: both exist and are substantial. signon/DESIGN.md (17.7
K) contains no LABAC, level or ABAC material at all - greps return nothing -
so it is useful to chapters 06 and 08 and not to this one; the plan does not
name it here, correctly. The plan does not name signon/src/labac.rs,
src/labac_test.rs, schema_guard/src/security.rs or yt-cluster-lite/tests/labac/,
which are where status is actually settled; I treated them as evidence for
shipped/tested wording, and left the end-to-end verification claim to chapter
19 and the enforcement detail to 11-14. One source I did not read: ytproxy's
own tree (ytproxy exists; a recursive grep over it timed out twice on this
network drive), so nothing in this skeleton asserts ytproxy internals - the
version-bump watch question is listed as a gap instead."

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. LABAC собран и протестирован в signon; всё, что вне signon, датируется
   отдельно
2. Семь таблиц - это вся модель
3. Атрибут отвечает, какие строки; уровень - насколько высоко
4. Субъект - это всё, что labac знает о человеке
5. Шкала действий накопительная: потолок ограничивает её, но не именованные
   уровни
6. Именованные уровни: `sal` и любое другое имя, объявленное таблицей
7. Запрошенный уровень никогда не выше собственного
8. Вычислитель берёт наибольшую подходящую запись и урезает её потолком
9. Запись на `*` открывает все подразделения, но уровень остаётся в силе
10. Что уровень даёт сверх обычного ABAC: одно сравнение вместо списка
    идентификаторов
11. Те же шесть чисел, прочитанные как решения людей
12. OPA отвечает за именованный уровень, когда допуск живёт в другой системе
13. Шесть человек и четыре таблицы: модель на стенде
14. Где рассуждение не выдерживает
15. Что дальше
