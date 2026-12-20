---
published: false
---

# 3.19 Verified - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 26 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **What is verified here, and what the nightly does not run**
   The chapter's status frame, stated before any claim: `labac/run_all.sh` is
   a complete seven-step suite that a person runs by hand (or under
   `nightly/locked.sh`), it is absent from `nightly/nightly.sh` and from
   `nightly/results.yaml` (grep: zero hits), absent from the suite table in
   `yt-cluster-lite/tests/README.md` §Other tests and reports, and absent from
   `nightly/coverage.yaml` §suites - so unlike llm/, rmc/, mongodb/ and
   jepsen/ it has no committed run document; sources:
   yt-cluster-lite/tests/labac/run_all.sh, yt-cluster-lite/tests/nightly/nightly.sh,
   yt-cluster-lite/tests/nightly/results.yaml,
   yt-cluster-lite/tests/nightly/coverage.yaml, yt-cluster-lite/tests/README.md

2. **Six containers and one path**
   The environment as a path rather than a diagram: labac-pg (the databases
   `ferriskey`, `signon`, `app_lsr`, `app_rls`), labac-fk (FerrisKey 0.10.0,
   OIDC), labac-etcd (the schema map), labac-host, and ytproxy twice -
   `[security] mode = "lsr"` over `app_lsr`, `mode = "rls"` over `app_rls`,
   both with `enforce = true`, `refresh_sec = 2` and the run's
   `token_key_file`; sources: yt-cluster-lite/tests/labac/env.sh (header, image
   pins, ports), labac/README.md (the ASCII path), labac/10_up.sh,
   labac/30_setup.sh (the generated internal code)

3. **The smallest site signon can be mounted in**
   signon is a library, so a site must decide what a sign-in gives:
   `labac-host` is that site reduced to four steps - verify the id_token
   against the provider's JWKS, issuer and audience; find or create the signon
   account of the token's address; run `labac::remap` over the token's
   `groups`; answer signon's labac token - plus the four setup commands
   (`seed`, `deploy <db> <yaml> lsr|rls`, `key`, `schema-map`) that keep SQL
   out of the scripts; built on signon 1.1 and schema_guard_tokio 2.5 from
   crates.io; sources: yt-cluster-lite/tests/labac/host/src/main.rs (module doc),
   labac/README.md §Notes, §Run it

4. **The fixture is the specification**
   Everything the suite asserts is derivable from four committed files, so the
   chapter prints them rather than paraphrasing: the provider's group tree and
   six people (`env.sh` LX_GROUPS/LX_PEOPLE), the four mapping rules and four
   ACL entries (`signon.json`: `/dept/<d>` -> group `dept-<d>` + role
   `labac_staff`, `/clearance/<n>` -> level `sal`, `/review/<n>` -> level
   `review`; dept 4, hr 5, reviewers 1 on `*`), the four shapes of a table's
   `security` declaration (`schema.yaml`: a path and a level of its own,
   several named paths, the dml path alone, a level alone, plus `softDelete`),
   the rows (`data.sql`), and the schema map ytproxy reads from etcd - which
   ytserv keeps in the product and a script puts here; sources: labac/env.sh,
   labac/signon.json, labac/schema.yaml, labac/data.sql, labac/30_setup.sh

5. **What a sign-in makes of a person, and what is not an id_token**
   The 13 checks of the sign-in step, in two groups: what the rules made of
   each person as an exact line (alice `dept-sales labac_staff
   {"review":1,"sal":2} {}` and so on; erin, in no group, signs in at the
   provider and gets `403 no_subject`; frank gets a group and no level), a
   token minted with a lower ceiling (`?level=1`, `?level.review=1`, refused
   above the person's own and refused for a level name they have none of), and
   three rejections of what is not this realm's id_token - a text that is not
   a token, a good token of another realm, and alice's own with one signature
   character changed, all `401 id_token`; source:
   yt-cluster-lite/tests/labac/40_login.sh

6. **Department, action and level decide; no level decides nothing**
   The read expectations per person per table, worked from data.sql by hand
   and asserted as literal id lists (alice `projects` -> 1; bob -> 3 4; carol,
   a reviewer on `*` -> 1 2 3 5 6; dave, two departments -> 1 5 6; frank, no
   level -> nothing), plus the two rules they isolate: a level declared on a
   table is reached at that level or higher, a row whose level is NULL counts
   as 0 (`notices` 5, `projects` 6), and a person with no level reaches no row
   of such a table; sources: yt-cluster-lite/tests/labac/50_queries.sh (header
   comment and the `rows` lines), labac/data.sql

7. **A hidden parent denies**
   The result that justifies the whole suite: `tasks` declares no level of its
   own (`schemaPath` is the dml path alone), yet task 101 is hidden from alice
   and task 105 from carol because the path runs through `projects`, whose row
   is above their level - so a level reaches a table that never mentions one,
   by ytproxy's rewrite under lsr and by PostgreSQL's own policies under rls;
   sources: yt-cluster-lite/tests/labac/50_queries.sh (the `tasks` rows and the
   comment above carol's), labac/schema.yaml, labac/README.md §What the checks
   show

8. **Composition does not leak, and a write is checked at its action's level**
   Two groups of checks that attack the rewrite where a rewrite usually fails:
   a join of two covered tables, a subquery over a covered table, `count(*)`,
   and a `UNION` of two covered tables each return the same filtered set; and
   writes are judged by the action's level - alice inserts into sales at her
   level, is refused for another department (42501), is refused for a level
   above her own, cannot raise an existing row's level, reaches only her rows
   on `UPDATE`, soft-deletes with the soft-delete level, and cannot
   hard-delete where dave (hr, level 5) can; carol, level 1, reads everything
   and changes nothing; every permitted write is rolled back so both modes and
   every run see the same rows; source: yt-cluster-lite/tests/labac/50_queries.sh

9. **The level a session works at, and the ceiling it cannot raise**
   Least privilege as a session setting, with the two ceilings that bound it:
   `SET labac.level = 2` lowers, `SET labac.level.review = 1` lowers one named
   level, `RESET labac.level` returns to the person's own, a token minted at
   level 1 caps the session below the person's own, and asking above either
   ceiling is refused with the previous level still standing - shown through
   `notices` (a level alone) and through `tasks` (the hidden parent moving
   with the level); sources: yt-cluster-lite/tests/labac/50_queries.sh §the level a
   session works at, labac/40_login.sh §a token for a level

10. **Both modes give the same rows, and the one place they answer
    differently**
    Every read and write check runs twice, once per enforcement mode, and the
    suite's claim is equality of result, not equality of mechanism; the single
    documented divergence is a refusal inside an open transaction - under rls
    the database raises an ERROR and the session goes on, under lsr ytproxy's
    own refusal ends the session (FATAL) - with SQLSTATE 42501 in both; and
    with no token entered at all the application's login reads nothing
    (42501), while a text that is no token is refused and nothing is read
    after it; source: yt-cluster-lite/tests/labac/50_queries.sh (the `for mode`
    loop, the transaction comment, §no person, no row)

11. **Groups change at the provider, and the token from before dies**
    Revocation by re-mapping rather than by a revocation list: alice moved
    from `clearance/2` to `clearance/3` keeps her old access until she signs
    in again, the new token reaches the secret project, and some five seconds
    later (ytproxy re-reads signon every `refresh_sec`) the earlier token is
    refused as an older subject (28000) with nothing read; dave loses hr and
    loses hr's tasks; carol, removed from every group, cannot sign in at all
    (`403 no_subject`) and her earlier token is refused - all nine checks in
    both modes; source: yt-cluster-lite/tests/labac/60_regroup.sh

12. **An SBOM is a build artifact, and a crate without a license stops the
    run**
    The supply-chain half's first mechanism: CycloneDX 1.5 per binary,
    generated from `cargo metadata` by `tools/sbom.py` (and the extension's
    linked Debian libraries by `tools/sbom-ytpgc.py`), remade on a dependency
    change, kept on a `sbom` branch as one replaced commit, shipped in each
    deb under `/usr/share/doc/<package>/` with `lib-licenses.txt` and
    `THIRD-PARTY-LICENSES.txt`, and listed per deb and per binary at
    dbinvent.com/licenses - with the gate that a project or crate naming no
    license exits the run (a redistribution question, not a build error);
    sources: yt-cluster-lite/SBOM.md,
    yt-cluster-lite/.github/workflows/sbom.yml, yt-cluster-lite/tools/sbom.py
    (module doc), sge/.github/workflows/sbom.yml, sge/SECURITY.md
    §Dependencies, sge/lib-licenses.txt

13. **What a release must pass before it is published, and what is watched
    after**
    The gate as three independent checks run between the release build and the
    publish - Trivy on the tested source's `Cargo.lock` (HIGH and CRITICAL
    with a fix available, `.trivyignore` carrying a reason per accepted id),
    `safety_badge.py --gate` on ytserv's own tree (cargo audit graded by CVSS,
    plus `cargo check -p ytserv` with `-F unsafe_code` so the compiler rather
    than a source scan answers), and the image built from this run's deb,
    started, and scanned on the build host - plus what runs afterwards: `cargo
    audit` and `cargo geiger` on push, pull request and weekly, the daily
    Trivy workflow on the published image with its findings uploaded as SARIF
    to code scanning, and actions pinned to a commit digest because
    trivy-action's tags were force-pushed to malicious code in March 2026;
    sources: yt-cluster-lite/tests/nightly/security.sh (`security_gate`,
    `security_report`), nightly/safety_badge.py (module doc),
    yt-cluster-lite/tests/.github/workflows/trivy.yml,
    yt-cluster-lite/tests/.trivyignore, sge/.github/workflows/audit.yml,
    yt-cluster-lite/.github/workflows/audit.yml,
    sge/.github/workflows/scout.yml

14. **Where the argument fails**
    The real concessions, each from a source that says it: no YT Cluster node
    runs in the labac environment - ytserv's schema map is put by hand, so the
    check proves the signon-to-ytproxy-to-PostgreSQL path and not LABAC on a
    cluster (labac/README.md §Notes, labac/30_setup.sh); the sign-in is the
    OIDC password grant with no browser, so no authorization-code flow, no
    SAML and no DPoP is exercised; no service account is used although the
    host migrates signon with that feature (labac/README.md §Notes); the suite
    checks no audit record, no column encryption, no key rotation and no
    approval flow, so chapters 13 to 18 of this part end at their own
    evidence; the suite is not in the nightly and has no committed results
    file, so this chapter's verb is weaker than the part's other evidence
    chapters; Docker Scout is off for YT Cluster's image for want of account
    access (yt-cluster-lite/tests/.github/workflows/scout.yml), and the scanner
    reports themselves are withheld by R4 - the chapter publishes the gate's
    rule, not its findings; and no SBOM is published for ytproxy or signon,
    the two components this chapter's own test depends on
    (yt-cluster-lite/SBOM.md lists neither)

15. **What follows**
    The handover into Part 2: the declaration this suite deploys (`labac-host
    deploy <db> <yaml> lsr|rls`) is a Schema Guard schema with a `security`
    block, which is where chapter 3.12 left the subject and where Part 2 picks
    it up - schema as the artifact that carries a security level across a
    cluster, rolled out node by node; and the gate described above is the same
    nightly that Part 2 chapter 17 cites for the migration check; sources:
    yt-cluster-lite/tests/labac/schema.yaml, labac/host/src/main.rs (`deploy`),
    cap/PLAN.md §4 Part 2

## What no source provides

- No run record. Every other evidence chapter in the book cites a dated run
  with a result (llm/results.md, rmc/results.yaml, mongodb/results.yaml,
  jepsen/results.yaml). labac/ has none: no results file, no run id, no
  version, no pass count, and nothing in nightly/results.yaml. The chapter can
  print what the scripts assert and cannot print that they passed on a given
  date against a given build.
- No cost measured. Neither enforcement mode has a latency, throughput or
  plan-overhead number, so the chapter cannot say what the lsr rewrite or the
  rls policies cost - and R3 forbids inventing one. The trade between the two
  modes stays qualitative.
- No browser-based sign-in, so the SSO surface Part 3 ch. 08 describes
  (authorization code, SAML, the broker) and the token question of Part 5 ch.
  10 (DPoP) are untested by anything in the sources.
- No cluster in the test. ytserv never runs, the etcd schema map is written by
  a script, and both databases are single PostgreSQL instances - nothing
  covers LABAC under replication, a leader change, a partition or a node
  joining.
- Service accounts (ch. 07) appear only as a migration the host performs for
  the table's sake; no machine identity is exercised.
- No coverage for ch. 13 to 18: column encryption, input/output filtering, key
  rotation and revocation, the approval flow, notifications, and the audit
  record. The suite's only revocation evidence is token staleness after a
  re-group.
- No artifact provenance in any named source: no signing of the deb or the
  image, no SLSA attestation, no reproducible-build claim, no key-rotation
  story for the apt repository signing key.
- No SBOM or dependency scan for signon, ytproxy or the labac host program -
  the three Part 3 components a reader would most want a bill of materials
  for.
- No vulnerability-report policy for YT Cluster itself. sge/SECURITY.md is
  sge's; no equivalent file was found for yt-cluster, yt-cluster-lite or
  signon, so the chapter can describe a disclosure process for one project
  only.
- No external review. Nothing in the sources records a third-party security
  audit, penetration test or certification, so 'audit-ready' (pillar 24)
  remains an offer of source access rather than a completed review.

## In the contract, in no source read

- The chapter title's verb in the book's own strongest sense. 'Verified' in
  Part 1 means a check that runs in CI or the nightly with its output cited.
  The labac suite is written, complete and hand-run; the sources support
  'Tested by a public check that exists and is run by hand', not 'running in
  the nightly'. Either the chapter states that distinction in its first
  paragraph or the plan row is wrong.
- 'Sign in at an identity provider' read as the production SSO path. The
  sources support exactly one flow: the OIDC resource-owner password grant
  against a public client with direct access grants enabled, scripted with
  curl. Keycloak-compatible as FerrisKey is, no source covers the redirect
  flow a real deployment uses.
- 'Scanning in CI' for YT Cluster's own source. trivy.yml states that YT
  Cluster's source is private and its crates are scanned in its own
  repository; the crate scan and the unsafe gate live in the nightly on the
  owner's hosts, not in a GitHub workflow. CI scanning in the ordinary sense
  is supported for sge and yt-cluster-lite (audit.yml, trivy.yml, sbom.yml,
  scout.yml) and for the published image.
- Two independent image scanners on YT Cluster's image. scout.yml is disabled
  for want of Scout access to dbinvent/yt; only Trivy runs daily.
- Any figure from the scanner reports. R4 classes
  yt-cluster-lite/tests/security/trivy-*.md as mechanisms only, so the counts and
  CVE ids in that file - and the unfixed findings carried by the base image -
  cannot appear. The chapter can state the gate's rule (HIGH or CRITICAL with
  a fix available, --ignore-unfixed, accepted ids with a reason) and not its
  results.
- An SBOM for everything the book describes. SBOM.md covers yt-lite, the
  PostgreSQL extension, yt-core-proto, yt-sqlite, yt-turso-load and sge.
  ytserv, ytctl, ytproxy, signon and rppd are not in it, although the deb's
  binaries are said to be listed at dbinvent.com/licenses - an external page
  the book should not treat as a source.
- That both enforcement modes are equivalent in general. The suite asserts
  equal result sets over one 4-table fixture with hand-computed expectations;
  it does not assert equivalence over arbitrary SQL, and the one divergence it
  does find (ERROR against FATAL inside a transaction) shows the modes are not
  interchangeable to an application.

## On the sources

Read in full: yt-cluster-lite/tests/labac/README.md, run_all.sh, 00_build.sh,
30_setup.sh, 40_login.sh, 50_queries.sh, 60_regroup.sh, signon.json, data.sql,
env.sh (header and helpers), host/src/main.rs (module doc), 20_ferriskey.sh
(head); sge/SECURITY.md; yt-cluster-lite/SBOM.md. Also read, because the two
named supply-chain files point at them: yt-cluster-lite/tests/nightly/security.sh,
nightly/safety_badge.py (module doc), .trivyignore,
.github/workflows/trivy.yml and scout.yml;
sge/.github/workflows/{audit,sbom,scout}.yml, sge/lib-licenses.txt;
yt-cluster-lite/.github/workflows/{audit,sbom}.yml and tools/sbom.py. Checked
for a run record: nightly/results.yaml and nightly/coverage.yaml contain no
'labac' string, nightly/nightly.sh does not mention labac, and
yt-cluster-lite/tests/README.md §Other tests and reports omits it - so the suite is
complete but unrecorded and outside the nightly. git history was not consulted
(the M: drive needs the per-command safe.directory flag and yt-cluster-lite/tests
is not the site repo the memory note covers); nothing in the skeleton depends
on it. Check counts, from the scripts: 6 in 30_setup.sh, 13 in 40_login.sh, 9
in 60_regroup.sh (several inside a two-mode loop), 2 in 20_ferriskey.sh, and
45 assertions in 50_queries.sh that each run twice, once per mode - the
chapter should recount these against the scripts at writing time rather than
quote this note. Disclosure: all labac and nightly material is in
yt-cluster-lite/tests (public, PolyForm Noncommercial) and may be quoted;
yt-cluster-lite/tests/security/trivy-yt-cluster.md was read only to confirm what
the gate produces and is withheld under R4, as is anything from signon's
internal tree. Two source files in the plan row resolve to small documents -
sge/SECURITY.md is 1.0 K and yt-cluster-lite/SBOM.md is 2.9 K - which is why
the supply-chain half leans on the workflows those two files name; a reader
who wants the supply chain treated at the same depth as the labac half needs
that reading to be sanctioned, or the chapter's second half shrinks to about 6
K.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Что здесь проверено и что ночной прогон не запускает
2. Шесть контейнеров и один путь
3. Минимальный сайт, в который можно встроить signon
4. Фикстура и есть спецификация
5. Что вход делает из человека и что не является id_token
6. Решают отдел, действие и уровень; отсутствие уровня не решает ничего
7. Скрытый родитель запрещает
8. Композиция не протекает, а запись проверяется по уровню своего действия
9. Уровень, на котором работает сессия, и потолок, который она не поднимет
10. Оба режима дают одни и те же строки - и одно место, где они отвечают
    по-разному
11. Группы меняются у провайдера, и прежний токен умирает
12. SBOM - артефакт сборки, а крейт без лицензии останавливает прогон
13. Что релиз обязан пройти до публикации и что проверяется после
14. Где довод не работает
15. Что дальше
