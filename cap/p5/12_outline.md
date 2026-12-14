---
published: false
---

# 5.12 LABAC in the interface - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 21 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **Two access systems, and neither one is the other**
   yui authorizes the console with five cluster-scoped groups - Root,
   Admin(list), Oper(list), User(list), Guest - defined in
   ytcluster_ui/src/ytc/config.rs (enum UserClusterGroup, with check_acc: an
   empty list means every cluster, a route naming no cluster is refused to a
   user with a list); signon authorizes data with levels and ABAC groups
   (signon/README.md §LABAC). The two share an account and nothing else;
   settled here so the rest of the chapter is not read as one system.

2. **What the interface is allowed to know about a person**
   Under --sso the accounts and sessions are signon's, and the yui group comes
   from the first matching rule of sso.sample.toml, asked of signon on every
   request - a suspended account or an ended session is out at once; no
   session is 401, a session with no group is 403 (ytcluster_ui/README.md
   §Sign-in through signon). Settles that the console holds no cached verdict,
   which is the weakest useful form of the chapter's thesis.

3. **The decision lives at the connection, not on the screen**
   Row access is decided at ytproxy in one of two modes - lsr, where ytproxy
   adds signon's predicates on the parse tree, or rls, where PostgreSQL's own
   policies filter after yt_session_enter(role, claims) (ytproxy/README.md
   §[security], §Rewriting the SQL). Under enforce a session with no subject
   is refused 42501. The screen is downstream of that; this is the chapter's
   thesis stated mechanically.

4. **A level is a number compared with the row's number**
   Named levels (sal, or any name) come from a mapping rule or the person's
   own labac_levels row, highest match wins, the row overrides the rules and
   takes effect at once (signon/README.md §LABAC); ytproxy adds
   coalesce(level,0) <= n per covered table, a NULL level counts as 0 and a
   person with no level reaches no row of such a table (ytproxy/README.md
   §Levels; yt-cluster-lite/tests/labac/README.md, frank).

5. **The action scale and the approval scale are the same six numbers**
   labac::ACTIONS: select 1, insert 2, update 3, soft_delete 4, delete 5, ddl
   6; labac::APPROVAL_ACTIONS reads the same levels as decisions: view 1,
   comment 2, recommend 3, approve 4, veto 5, override 6, a level granting its
   action and every one below (signon/README.md §LABAC). Settles what a button
   in the interface actually maps to, and that to approve is not yet to veto.

6. **A hidden parent denies, so the browser cannot compute what it may show**
   A row reached through a path is reached only through rows the subject may
   read: each covered table on the path adds its own conditions and levels
   inside the EXISTS, so a task of a project above the subject's level is
   hidden although tasks declares no level - by the rewrite under lsr, by
   PostgreSQL under rls (ytproxy/README.md §The lsr rewrite;
   yt-cluster-lite/tests/labac/README.md §What the checks show). Reachability is
   not a per-table property a client can evaluate.

7. **What the interface may do: hide, grey out, and re-check at submit**
   The planned contract in ytcluster_ui/nocode.md R4: a form's actions by
   Acl::allowed on the table's kind, its rows by reach/predicate - the same
   rows ytproxy gives - and a per-field level under which the field is hidden
   or read only, "checked on the server at submit too". Plus R8/§5.1: an
   encrypted cell shows **** and is revealed only to a person whose level
   reaches the field's reveal action, decrypted on yui's server, the key never
   reaching the browser.

8. **Asking for less than you hold**
   The one access control a console may legitimately offer: signon mints a
   token for a level (GET /labac/token?level=2, or ?level.review=1; above the
   person's own is 403) and a session may lower it further with SET
   labac.level = 2 or SET labac.level.review = 1, answered by ytproxy and
   never sent to a node, refused 42501 above the subject's own or the token's
   top; RESET ALL and a new token go back (signon/README.md §LABAC;
   ytproxy/README.md §Levels; the labac fixture's "The level asked").

9. **The subject is a row with a version, and a stale token is refused**
   remap writes the subject - groups, labels, ceiling, pg_roles - into
   labac_subjects(user_id, version, body, updated_at)
   (signon/schema_labac.yaml), and current(pool, key, token) answers only
   while the token's version is the current one; ytproxy refuses the next
   statement with 28000 once the person is remapped or the token expires
   (signon/README.md §The token; ytproxy/README.md §Subjects). Revocation is
   therefore a version comparison, not a UI logout.

10. **The key the interface was supposed to watch is not built**
    signon's README says a version bump is told to the embedder's SubjectHook
    and that YT Cluster writes an etcd key "ytproxy and yui watch";
    yt-cluster/arch1_22.md §4 states (2026-11-21) "Not built: ... the etcd key
    of a subject's version bump that ytproxy and yui would watch - ytproxy
    re-reads signon on its timer instead" (refresh_sec, default 30; ids
    dropped after three missed reads). Status: design on the UI side,
    timer-polled in fact.

11. **`Why` is the interface's real job: explaining a refusal it did not
    make**
    The evaluator's Why answer names the rule and the entry that gave a level
    (signon/README.md §The evaluator; yt-cluster/arch1_22.md §4 "A 'why'
    answer"). Settles the division of labour the chapter argues for: the
    console's contribution is explanation and the lower-level request, never
    the verdict - and a refusal arriving as SQLSTATE 42501 or 28000 is exactly
    what an interface has to turn into a sentence.

12. **What is built, and what the second phase would cost**
    Nothing of LABAC is in yui's code - no occurrence in ytcluster_ui/src, and
    vue-plan.md plans no such screen; yui is phase 1 (clusters, runtime stats,
    signon sign-in, DPoP, 6 views, ~1,400 lines) per nocode.md §1. nocode.md
    §6.2 P2 puts LABAC on a form's actions, rows and fields inside a
    4,700-7,300-line phase, with D2 (yui's own predicates against the person's
    token through ytproxy) and D8 (field access in the form against a
    column-level rule in signon) still open in §6.4.

13. **Where the argument fails**
    Concedes: the whole path is tested without a browser
    (yt-cluster-lite/tests/labac uses the OIDC password grant and psql, the
    fixture's own note); signon has no column-level rule (nocode.md R4), so
    field hiding has no enforcement behind it yet; yui's five groups guard
    console actions - install a node, edit yt_config - and no source maps
    those to labac actions or levels; the revocation window under the timer
    path is a configured number, never measured; and the two access systems
    can disagree with nothing reconciling them.

14. **What follows**
    Points to chapter 13 for the audit record of what was shown and refused,
    to chapter 11 and nocode.md R5/P6-P8 for the approval scale used as a
    process, and back to Part 3 chapters 09-14 for the enforcement sites this
    chapter only cites - the LABAC definition, the role-to-attribute mapping,
    RLS against LABAC, and ytproxy's input and output filtering.

## What no source provides

- No screen exists, and none is described: no screenshot, wireframe or mock-up
  of a LABAC-aware yui view in any source, and vue-plan.md contains no LABAC
  item at all. The chapter cannot show the reader an interface.
- No source reconciles yui's five console groups (Root/Admin/Oper/User/Guest,
  ytcluster_ui/src/ytc/config.rs) with signon's levels and ABAC groups.
  Whether an Oper of one cluster may hold sal 5 on its rows, or who is
  supposed to keep the two configurations in step (sso.sample.toml against
  labac_rules), is written nowhere.
- No measured revocation latency. refresh_sec = 30 and "not read for three
  rounds (a minute at least)" are configuration and documented behaviour; no
  test or run measures how long a revoked person keeps reading through a
  console session.
- No column-level enforcement exists for the per-field hiding nocode.md R4
  describes ("no column-level rule" in signon), so the chapter has a planned
  UI behaviour with no server-side primitive under it - D8 is the open
  question, not the answer.
- Nothing specifies what the interface records when it hides a field or greys
  out an action. The audit side (chapter 13) has signon's auth_events and the
  cluster's audit story, but no source ties a UI-side suppression to a record.
- No browser-level test of any kind: the labac end-to-end suite is scripted
  psql, and the nocode/ suite that would test "a field hidden by level" is
  item T of a plan (nocode.md §6.2), not built.
- What a Guest sees of data is undefined. yui's config grid is read-only and
  does not go through ytproxy; no source says whether a Guest reaches rows at
  all, or by which path.

## In the contract, in no source read

- "What a user may see" at the level of a concrete interface: no source
  supports describing a LABAC-filtered yui screen, because none is built and
  none is drawn. The chapter can publish the contract a screen would have to
  honour, not the screen.
- "Part 3" as a source is a forward reference to unwritten text - every
  p3/*.md is a ~1 KB stub. This chapter must work from the same primaries
  (signon/README.md, ytproxy/README.md, arch1_22.md, the labac fixture) and
  cite Part 3 only as a pointer, not lean on its prose.
- LABAC governing the console's own operator actions (approve a node, edit a
  yt_config cell, run an install). Those are guarded by
  UserClusterGroup::expect in yui; no source maps them to labac kinds, actions
  or levels, so the chapter cannot claim LABAC covers the operator surface.
- A UI that watches the subject-version etcd key. signon's README states yui
  watches it; yt-cluster/arch1_22.md states it is not built on either side.
  The chapter must report the contradiction and the later, narrower fact
  (ytproxy's timer), not assert the watch.
- Any claim that the interface is the enforcement point for field-level or
  value-level rules. nocode.md R4 says the server re-checks at submit, and D8
  leaves where the rule lives open; there is no source for an enforced field
  rule anywhere today.

## On the sources

Read in full or in the relevant part: cap/PLAN.md §4 Part 5 (row 12, and Part
3's rows 09-14 that this chapter defers to) and §"Where the source material
is"; cap/p5/00-part.md, p5/12-labac-in-the-interface.md, p5/12_status.md;
signon/README.md §§"Without a browser ... key-range permissions", "LABAC"
(lines 206-290), "Groups that encrypt columns", "Service accounts", "Keys and
what the tables keep"; signon/DESIGN.md §4 security invariants and §7
"Deliberately not built"; signon/schema_labac.yaml (labac_rules, labac_levels,
labac_subjects, labac_resources, labac_entries, labac_actions);
ytproxy/README.md §§"Rewriting the SQL", "[security]", "Subjects", "Levels",
"The schema map", "The lsr rewrite"; yt-cluster/arch1_22.md §4 "signon labac
feature" (the dated status lines); yt-cluster-lite/tests/labac/README.md (the whole
fixture: FerrisKey, the six people, the four table shapes, what the checks
show); ytcluster_ui/README.md, TODO.txt, nocode.md §§1, 5 (R4, R8/5.1),
6.2-6.4, 8; ytcluster_ui/src/ytc/config.rs (UserClusterGroup, check_acc,
expect, may_read) and src/ytc/auth.rs (the group guards, the first-Root rule);
vkrinitsyn.github.io/yt/pillars.md (22-25). House style from
cap/p1/16-consistency-as-configuration.md and
cap/p4/01-the-glue-moved-into-the-database.md; Russian section-title
conventions from cap/ru/p1/16-*.md ("Где довод не работает", "Что дальше").
Two source conflicts the chapter has to state rather than resolve silently.
(1) signon/README.md says the subject hook's etcd key is one "ytproxy and yui
watch"; yt-cluster/arch1_22.md §4, dated 2026-11-21, says that key is not
built on either side and ytproxy re-reads signon on its timer. (2) The same
arch1_22.md line says "Not built: a person's subject through ytproxy (a JWT
login)", but ytproxy/README.md (0.3.0) documents the person's labac token as a
login password or SET labac.token, and yt-cluster-lite/tests/labac exercises
exactly that against both modes - so that half is superseded by the later
sources and should be reported as built and tested, with the earlier line's
date given.  Not read, deliberately: etcd/approval.md (chapter 11's),
yt-cluster/secrets.md (Part 3's chain-of-protection chapters),
ytcluster_ui/vue-plan.md beyond a LABAC grep (it has none - that absence is
itself the finding), ytcluster_ui/sso.sample.toml beyond the copy quoted in
the README (chapter 09's source). grep for "labac" over ytcluster_ui returned
hits only in nocode.md and TODO.txt, never in src/ or web/ - the basis for the
"nothing is built in yui" claim. Note also ytcluster_ui/README.md's opening
"basic data concept" block, which lists as a known con: "no group access, no
admin - user access"; that is the pre-SSO state of the console and is worth
quoting in section 1.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Две системы доступа, и ни одна не заменяет другую
2. Что интерфейсу позволено знать о человеке
3. Решение живёт в соединении, а не на экране
4. Уровень - это число, которое сравнивают с числом строки
5. Шкала действий и шкала согласования - это одни и те же шесть чисел
6. Скрытый родитель запрещает, поэтому браузер не может сам вычислить, что
   показывать
7. Что интерфейс может делать: скрывать, блокировать и перепроверять при
   отправке
8. Просить меньше, чем имеешь
9. Субъект - это строка с версией, и устаревший токен отвергается
10. Ключ, который интерфейс должен был слушать, не сделан
11. `Why` - настоящая работа интерфейса: объяснить отказ, которого он не
    выносил
12. Что сделано и во что обошлась бы вторая фаза
13. Где довод не работает
14. Что дальше
