---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "19"
order: 319
title: "Verified"
permalink: /cap/3/19-verified/
---

# 19. Verified

> Part 3 has made claims about keys, admission, identity, levels, sealed
> columns, approvals, alerts and records. This chapter says which of them a run
> has checked, which run, and on what date. The answer comes in four estates.
> The nightly's topology suite runs the join, privilege, session-lock and
> column-encryption scripts, and passed them on 2026-12-04. The store's own
> scripts and the crates' unit tests each have a record of their own. The public
> suite for the leveled access path - a person signs in at an identity provider
> and reads rows through `ytproxy` in both modes - is complete and public, is
> run by hand, and has no recorded run, so what it shows is stated as what its
> scripts assert. The second half is the supply chain: a bill of materials per
> binary, made at the build and shipped in the package, and the gate a release
> passes before it is published. Nothing in this chapter is a measurement of
> cost, and nothing records an external review. Of the part's aim, the rewrite
> is exercised here by plain statements sent through the proxy, as any client
> sends them; the guardrail for a statement a language model writes is
> **design**, and nothing checks it.

## What is verified here, and what the nightly does not run

The verb needs a rule before any claim. A check is **tested** in this chapter
only where a run's result was read, and the run is named with its date.
Otherwise a check is listed, run by hand, or not in the nightly, as the
chapters before this one say. Part 3's evidence sits in four estates.

| estate | what it covers | the run read |
|---|---|---|
| the nightly's topology suite, third part | admission of a runtime joiner, the privilege gate on `yt_info`, the session lock, the audit table and the job approval | `topology-3`, 473 passed, 0 failed, run of 2026-12-04 08:04 UTC on build 1.21.11; the same count in the run of 2026-11-30 that published 1.21.9 |
| two more nightly suites | an alert filed for a row that cannot be repaired; the link TLS between an upper and a lower cluster | `topology-1`, 308 passed, run of 2026-12-04 05:00 UTC; `hier`, 111 passed, run of 2026-12-04 08:04 UTC |
| the store's own scripts, outside the nightly | genesis, wraps, rotation, retirement, recovery, mutual TLS, a function's secret, the broker bridge | none here; chapters 02 to 05 and 15 report a green record of 2026-10-13 |
| the crates' unit tests | `signon`, `ytproxy`, `etcds`, Schema Guard, `sge` | the nightly's `deps` suite, run of 2026-12-04 05:00 UTC |
| the public leveled-access suite | the identity provider, `signon`'s rules, both of `ytproxy`'s modes | none: run by hand, no committed result |

The per-script lines of the run of 2026-12-04 08:04 say what each script of
this part contributed: the public join test 41 checks, the public privilege
test 6, the session-lock script 20, and the public column-encryption job
script 9, each with none failed. The alert script passed 16 checks in the
run of 05:00 the same day, and the hierarchy's link TLS script 15 in the run
of 08:04. None of those runs published: other suites failed in them. The run
of 2026-11-30 passed every suite, passed the release gate and published
1.21.9; its third topology part has the same 473 checks.

`topology/34_skv_store.sh`, the public mutual-TLS script, the public
function-secret script and the public bridge script are not in the nightly's
groups. Chapters 02 to 05 and 15 report the store's own record for the first
two, green on a four-node fixture on 2026-10-13; this chapter did not re-read
that record, and no later run of them was read.

The crate tests ran inside the nightly because the run of 2026-12-04 05:00
was forced, and a forced run tests every watched project: `signon` 87 tests,
`ytproxy` 483 and 1, `etcds` 198 and 1, Schema Guard's crate 208, `sge` 150
and 10, all passed. These are library and binary tests with each crate's
default features. Integration tests, and the features a crate leaves off by
default, are not in that count. The release notes state the fuller figures:
`signon` 1.1.0, 197 tests with every feature; `ytproxy` 0.2.0, 492 unit tests
with its `labac` feature; Schema Guard 2.5.0, 219 tests, 15 of them on a real
PostgreSQL server and 9 of those on the row-level security policies.

The fifth row is the one this chapter owns, and its status has to stand at
the top. The suite runs seven scripts in order, from the build to the last
check. It is absent from the nightly's suite list, from its results file and
from its coverage file, and no run of it is committed anywhere in the test
repository. Everything sections 2 to 11 say it shows is what its scripts
assert, read from their text.

*Examples: `ex/p3/01-admission/`, `ex/p3/01-doors/`,
`ex/p3/11-the-session-lock/`, `ex/p3/13-the-audit-and-the-approval/`,
`ex/p3/17-the-sink-in-the-nightly/`, `ex/p3/02-linked-clusters/`,
`ex/p3/12-against-a-real-server/`, `ex/p3/19-the-hand-run-environment/`.*

<figure>
<img src="/cap/img/p3-19-four-estates.svg" alt="four estates side by side - the nightly's topology and hierarchy suites, tested on 2026-12-04 with topology-3 at 473 passed and none failed; the crates' unit tests, tested in the nightly's deps suite with default features; the store's own scripts outside the nightly, with a record of 2026-10-13 not re-read; and the leveled-access suite, run by hand with no run committed, so asserted - with the session lock and the two modes in two different runs">
<figcaption><b>Figure 3.19.1.</b>
Four estates, four kinds of record. Two were read as runs on 2026-12-04; one is
carried from the chapters before this one; the leveled access path is what its
scripts assert.
</figcaption>
</figure>

## Six containers and one path

The suite's environment is a path a person's access takes, and six containers
carry it.

- **PostgreSQL**, with four databases: the provider's, `signon`'s, and the
  same test schema twice, once deployed for `security=lsr` and once for
  `security=rls`.
- **FerrisKey**, an open-source OIDC provider, which holds a tree of groups
  and puts a person's groups into the `id_token` by their paths. The suite's
  README records it as tested with FerrisKey 0.10.0.
- **etcd**, holding the schema map `ytproxy` reads its covered tables and
  their join keys from.
- **A host program**, the site `signon` is mounted in, section 3's.
- **`ytproxy` twice**: one in the rewrite mode over the first test database,
  one in the row-level security mode over the second, each enforcing, each
  re-reading `signon` every two seconds, each checking the person's token
  with the key the host program signs it with.

The path runs left to right. A person gives a name and a password to
FerrisKey and gets an `id_token` naming their groups. The host program turns
that into `signon`'s token. An application's login opens a session through
`ytproxy`, enters the token, and runs its statement; the proxy rewrites it or
enters the person for PostgreSQL's policies, and the rows that come back are
the rows the person may reach. The keys are made for one run and go with it.

*Example: `ex/p3/19-the-hand-run-environment/`.*

<figure>
<img src="/cap/img/p3-19-six-containers.svg" alt="six containers along one path - a person signs in at FerrisKey, the host program turns the id_token into signon's token, and a session through ytproxy in the rewrite mode or in the row-level security mode reads PostgreSQL's two test databases, with etcd holding the schema map both proxies read - and no ytserv in it">
<figcaption><b>Figure 3.19.2.</b>
Six containers and one path. The provider says the groups, the host program
makes the subject and its token, and either proxy returns the rows that subject
may reach. No cluster runs here.
</figcaption>
</figure>

## The smallest site signon can be mounted in

`signon` is a library, so a site decides what a sign-in gives. The suite's
host program is that site reduced to four steps, as its own module comment
lists them:

1. verify the `id_token` against the provider's keys, its issuer and this
   client as its audience;
2. find the `signon` account of the token's address, or make one;
3. run `signon`'s mapping rules over the token's groups, which gives the
   account's subject: its ABAC groups, its PostgreSQL role, its named levels;
4. answer `signon`'s token for that subject, which is what a person enters
   `ytproxy` with.

The same program has four setup commands, so that the scripts hold no SQL of
`signon`'s own: one loads the rules, the resources and the entries from a
file, one deploys a schema with its `security` declarations under a named
mode, one prepares the row-level security database, and one prints the
schema map's keys for a database. It builds on `signon` 1.1 and Schema
Guard's crate 2.5, both from crates.io. The address rule of chapter 08 is
applied in step 2: an address the provider has not verified is refused.

*Example: `ex/p3/06-labac-accounts/`.*

## The fixture is the specification

Every expectation the suite asserts is worked out by hand from four committed
files, and the scripts say so in their headers: change the rows and the
expectations together.

**The provider's side.** A group tree and six people, chapter 09's table.
Four rules read the paths: a department path gives that department's ABAC
group and the staff role; the reviewers' group gives the reviewers' group and
the role; a clearance of n gives the security level n; a review path of n
gives the review level n.

**The entries.** Sales and engineering have level 4 on their own department,
HR 5 on its own, and the reviewers 1 on `*`, every department.

**The schema.** Four tables, one for each shape of a declaration: `projects`
with a department and a security level of its own; `docs` with its project's
department and level reached through a path, a review level of its own, and a
soft-delete column; `tasks` with its project's department alone; `notices`
with a security level alone.

**The rows.** The projects carry the decisions; every other table follows
from them.

| project | department | security level |
|---|---|---|
| 1 | sales | 1 |
| 2 | sales | 3 |
| 3 | eng | 2 |
| 4 | eng | 4 |
| 5 | hr | 1 |
| 6 | hr | none |

Tasks 100 to 105 belong to projects 1, 2, 3, 5, 6 and 4; notices 1 to 5 sit
at levels 1 to 4 and none.

**The schema map.** In YT Cluster `ytserv` keeps each table's structure,
primary key, grants and declaration in etcd. No node runs here, so the host
program prints the keys and a script puts them. The setup asserts what it
built: four tables registered with no policy in the rewrite database, four
registered with row-level security forced in the other, `docs`'s three named
paths in the registry and in the map, eight tables in the map, and each
proxy answering the application's login.

*Example: `ex/p3/09-the-fixture/`.*

## What a sign-in makes of a person, and what is not an id_token

The sign-in script has thirteen checks, in three groups. The first states,
as one exact line per person, what the rules made of them.

| person | the subject the host answers |
|---|---|
| alice | sales, the staff role, security 2, review 1 |
| bob | engineering, the staff role, security 4, review 2 |
| carol | reviewers, the staff role, security 3, review 3 |
| dave | sales and HR, the staff role, security 1 |
| frank | sales, the staff role, no level |
| erin | refused with `403`: in no group, so no rule made a subject |

Erin signs in at FerrisKey without trouble. The refusal is `signon`'s: no
rule fired, so there is no subject and no token.

The second group asks for a lower ceiling. Bob asks for level 1 and gets a
token whose top is 1, and asks by name for review level 1 and gets that.
Alice asking above her own is refused, and Frank asking for a level of a name
he holds none of is refused.

The third group is what is not this realm's `id_token`: a text that is no
token, a good token of another realm of the same provider, and Alice's own
token with one character of its signature changed. All three get `401` with
one error. Chapter 08 has the verifier these exercise.

*Examples: `ex/p3/06-labac-accounts/`, `ex/p3/10-the-regroup/`.*

## Department, action and level decide; no level decides nothing

The query script's first group reads every table as every person, and
asserts the ids as literal lists. Two of them carry the rules.

| person | `projects` | `notices` |
|---|---|---|
| alice | 1 | 1 2 5 |
| bob | 3 4 | 1 2 3 4 5 |
| carol | 1 2 3 5 6 | 1 2 3 5 |
| dave | 1 5 6 | 1 5 |
| frank | none | none |

Each line is a rule. Alice reads her department at her level: project 1 and
not 2. Bob reads all of engineering, levels 2 and 4. Carol's entry on every
department gives her every project but the one above level 3. Dave reads two
departments, sales and HR, at level 1. Project 6 and notice 5 have no level,
which counts as 0: notice 5 is read by everyone with a level, and project 6
by everyone with a level who reaches HR. Frank has a
department and no level, and a table that declares a level gives him nothing,
not even its unlevelled rows. The same group checks `docs`, where the review
level adds its own condition: Dave, with no review level, reads no document.
Chapter 09 owns the rules; this is where they are asserted against rows.

*Examples: `ex/p3/09-the-fixture/`, `ex/p3/11-both-modes/`.*

## A hidden parent denies

`tasks` declares no level. Its declaration is the path to its project's
department and nothing else. Yet Alice reads task 100 and not 101, because
101 belongs to project 2, at level 3, above hers. Carol, who may select in
every department, reads tasks 100 to 104 and not 105, because 105 belongs to
project 4, at level 4. Dave reads 100, 103 and 104 for the same reason he
does not read project 2.

So a level reaches a table that never mentions one, through the path. Under
`security=lsr` the proxy's rewrite does it; under `security=rls`
PostgreSQL's own policies do. Chapter 12 owns the mechanism. This suite
asserts the outcome, in both modes, with Carol's line as the sharpest case:
her entry on every department leaves the department comparison out, not the
path.

*Examples: `ex/p3/11-both-modes/`, `ex/p3/12-against-a-real-server/`.*

## Composition does not leak, and a write is checked at its action's level

A rewrite usually fails where a statement is not a plain select. The suite's
second group writes four such statements over covered tables: a join of
`docs` and `projects`, a subquery over `projects` inside a select of
`tasks`, a `count(*)` over `docs`, and a `UNION` of `tasks` and `projects`.
Each returns the filtered set the plain reads predict and nothing more.

The third group writes, and each write is judged by its action's level.

- Alice inserts into sales at her level; inserting into engineering, or into
  sales above her level, is refused with SQLSTATE 42501.
- Her update of projects 1, 2 and 3 touches 1 only, and raising project 1
  above her level is refused.
- Carol reads everything and updates nothing: her update returns no row.
- Alice soft-deletes a document of hers, which is an update at the
  soft-delete level; Carol's same statement changes nothing.
- Alice cannot hard-delete a task: sales gives no delete level. Dave can,
  through HR, and only HR's task goes.

Every permitted write runs inside a transaction that is rolled back, so both
modes and every run see the same rows.

*Example: `ex/p3/11-both-modes/`.*

## The level a session works at, and the ceiling it cannot raise

The fourth group asserts least privilege as a session setting. Chapter 09
owns the rule and chapter 10 where the asked level is carried; here are the
assertions, through `notices` and through `tasks`.

- Bob's token minted at level 1 reads notices 1 and 5 only.
- Bob lowers his session to level 2 and reads notices 1, 2 and 5; resetting
  the setting returns all five.
- Lowering the review level alone to 1 leaves him document 30 only.
- At level 2 his tasks shrink to 102: the hidden parent moves with the level.
- Asking for level 5, above his own, is refused, and his own level stands
  for the next statement.
- On the token minted at 1, asking for 3 is refused and level 1 stands.

*Examples: `ex/p3/10-the-regroup/`, `ex/p3/10-the-proxys-levels/`.*

## Both modes give the same rows, and the one place they answer differently

Every check of the query script runs twice, in a loop over the two modes, so
its 45 call sites fire 44 times per mode, 88 in all. The suite's claim is
equality of result, not of mechanism: the rewrite and the policies get there
differently and must return the same ids.

They answer differently in one place, and the suite asserts that too. A
statement refused inside an open transaction is, under `security=rls`, an
error of the database: the transaction is aborted and the session goes on.
Under `security=lsr` it is the proxy's own refusal, and a refusal of the
proxy's inside a transaction ends the session. The code is 42501 in both. An
application that retries inside a transaction sees that difference.

The last group is a session with no person. The application's login alone,
with no token entered, reads nothing and is refused with 42501. A text that
is no token is refused, and nothing is read after it.

So the honest form of the claim is narrow: equal results over one four-table
fixture with expectations worked by hand, in 44 checks per mode. The suite
does not assert equivalence over arbitrary SQL, and the one divergence it
finds shows the modes are not interchangeable to every application.

*Example: `ex/p3/11-both-modes/`.*

## Groups change at the provider, and the token from before dies

The regroup script changes groups at FerrisKey through its API, and checks
what `signon` and the proxy make of it, in both modes where rows are read: 9
call sites, 15 checks.

- **Alice is cleared higher**, from clearance 2 to 3. Until she signs in
  again her token is the access she signed in with: project 1. Her next
  sign-in gives security 3, and the new token reaches project 2. Five
  seconds later the token from before is refused as of an older subject,
  SQLSTATE 28000, with nothing read.
- **Dave leaves HR.** His next sign-in gives sales alone; HR's tasks are his
  no more, and his earlier token is refused.
- **Carol leaves every group.** She cannot sign in at all, for the reason
  Erin cannot, and her earlier token is refused.

Revocation here is re-mapping, not a revocation list: a change reaches
`signon` at the person's next sign-in, the subject's version moves, and a
token of the older version is refused once the proxy has re-read `signon`.
The wait of five seconds covers the fixture's two-second re-read. Chapter 10
has the three staleness windows this exercises one of.

*Example: `ex/p3/10-the-regroup/`.*

## An SBOM is a build artifact, and a crate without a license stops the run

The supply chain's first mechanism is a bill of materials made where the
binary is made. Every binary of the YT Cluster package gets a CycloneDX 1.5
SBOM at the build: each crate it links, with its version, package URL and
license. A crate or project that names no license stops the build. That is a
redistribution question, for a person to answer, not a build error to work
around.

The package the nightly built in the run of 2026-12-04 08:04, 1.21.11, was
read for this chapter. Under `/usr/share/doc/yt-cluster/` it carries eight
SBOMs, one per binary it ships - `ytctl`, `ytserv`, `ytserv-all`,
`ytproxy`, `yui`, `yt-lite`, `diff_data` and the PostgreSQL extension - every
component of each naming a license; beside them `lib-licenses.txt`,
`THIRD-PARTY-LICENSES.txt` with each library's license, copyright and notice
texts, and the license of the CPython library the package ships. That build
was not published by its run: other suites failed.

The public repositories make the same files their own way. YT Cluster lite
makes an SBOM per project from `cargo metadata` with a script in its own
tree, and one for the extension's linked Debian libraries; it remakes them
when the dependencies change and keeps them as one replaced commit on a
branch of their own. `sge` does the same with the same script. Its policy
lists its dependencies in its `lib-licenses.txt`, pinned in `Cargo.lock`.
The project's index of SBOMs also says each binary is listed by package at
dbinvent.com/licenses, which this book treats as the project's statement and
did not visit.

*Example: `ex/p3/19-a-gate-that-fails-closed/`.*

## What a release must pass before it is published, and what is watched after

The nightly publishes only after every suite passes, the release build
succeeds, and a gate between that build and the publish passes. The gate is
three checks, each run whatever the others found:

1. **the crates of the tested source**: Trivy over the lock file, failing on
   a HIGH or CRITICAL finding that has a fix;
2. **`ytserv`'s own tree**: `cargo audit` over its dependencies, each advisory
   graded by its CVSS score, red for high or critical; and `cargo check` of
   `ytserv` with unsafe code forbidden, so that the compiler, not a scan of
   the source, says whether the project's own crates compile unsafe code;
3. **the image**: built from this run's package, started, checked and
   scanned on the build host by the same rule.

A check that cannot run fails the gate rather than passing it. The results
file records the gate passing before each of the last three publishes: the
runs of 2026-11-27, 2026-11-29 and 2026-11-30, which published 1.21.7, 1.21.8
and 1.21.9. This chapter prints the rule and those step results, and no
result of a scan.

What runs after a release is in public workflows, listed here, with no run of
them read for this chapter.

- **YT Cluster lite and `sge`**: `cargo audit` and `cargo geiger` on every
  push and pull request and weekly; Trivy over the repository on the same
  schedule, failing on a HIGH or CRITICAL finding with a fix, its findings to
  code scanning where the repository has it; the SBOM workflow on a
  dependency change. In YT Cluster lite the scanner's action is pinned to a
  commit, not a tag.
- **The published image**: a daily Trivy workflow in the public test
  repository scans the image as Docker Hub serves it, by the same rule, and
  keeps a CycloneDX SBOM of the image as its artifact. YT Cluster's own
  source is private: its crates are scanned in its own repository and by the
  nightly's gate, not by a public workflow.

YT Cluster lite and `sge` each publish a policy for reporting a
vulnerability by email, with a supported-version table; chapter 18 named
them.

*Example: `ex/p3/19-a-gate-that-fails-closed/`.*

<figure>
<img src="/cap/img/p3-19-before-the-publish.svg" alt="a release left to right - every suite passes, the release build makes an SBOM per binary and stops at a crate with no license, a gate of three checks each run whatever the others found, and only then the publish - and below it the public workflows that watch YT Cluster lite, sge and the published image after a release, listed with no run of them read">
<figcaption><b>Figure 3.19.3.</b>
Before the publish, and after it. The suites, the build and the gate must all
pass; what watches a release afterwards is public workflows, listed here and not
read as runs.
</figcaption>
</figure>

## Where the argument fails

**The end-to-end suite has no recorded run.** It is complete, public and run
by hand. Nothing in the test repository records a date, a version or a pass
count for it, so its 125 checks are assertions in scripts, not results. The
chapters that call the LABAC path tested end to end rest on those scripts.

**No cluster in it.** No `ytserv` runs in the environment, the schema map is
put by a script, and one PostgreSQL server holds every database. Nothing
covers LABAC under replication, a leader change, a partition or a node
joining.

**One provider, one grant.** The sign-in is FerrisKey's password grant,
scripted with no browser. The authorization-code flow, SAML at a real
provider and a second provider's groups are not exercised by it; chapter 08
says what the crate's own tests cover.

**Earlier versions only.** The host builds on `signon` 1.1 and Schema
Guard 2.5. The encryption level, the groups that encrypt columns and the
ES256 token are in `signon` 1.2.0, which the suite does not build on, and no
script of the suite seals a column, writes an audit row, uses a service
account or runs an approval. Chapters 07 and 13 to 18 end at their own evidence.

**Two halves, two runs.** The session lock passed in the nightly on a node;
the two modes are asserted in the hand-run suite. No single run drives a
person from the provider through the lock to the rows.

**Counts are not coverage.** The `deps` figures are default-feature library
tests, and a test that needs a scratch PostgreSQL returns early where none is
set and is counted as passed. The store's own scripts have a record of
2026-10-13 and none read since.

**Nothing is measured.** No source gives the cost of the rewrite, the
policies, the lock, a sealed read or an approval. The trade between the two
modes stays qualitative.

**Design stays design.** The approvals inside YT, the delivery of alerts,
the sign-off record of an approval and the source review under agreement are
described and not built, as chapters 16 to 18 tag them.

**No external review.** No source records a third-party security audit, a
penetration test or a certification of any component in this part.

**A stale table.** `sge`'s security policy lists 2.3.x as the supported
release; the published release is 2.6.1.

## What follows

Part 3 ends where its evidence ends: a secret store and an admission gate
that pass in the nightly, a leveled access path asserted by a suite run by
hand, crate tests counted in the nightly and in release notes, and a release
gate that has passed before each recent publish.

Part 4 puts the cluster to work as a runtime: Python functions next to the
data, reading their secrets through `SECRET.get` by the list chapter 05
describes, queues and a key-value store behind the etcd API. The declaration
this suite deploys is a Schema Guard schema with a `security` block, and
Part 2 already rolls such a schema across a cluster node by node.

## Examples

This chapter's evidence is the evidence the part has already shown, so its
examples are mostly the ones built for the chapters before it, listed here
by the estate whose record each quotes. The **verified** ones quote a run's
own log, trimmed where marked; the **illustrative** ones describe scripts
and tests that no run read for this book has checked, and show no output.
Two are new: one **illustrative**, the hand-run environment itself, and one
**simulated**, a program run on the machine this book was written on, with
its real output. `ex/README.md` defines the classes.

**The nightly's topology suites, the runs of 2026-12-04.** Verified.

- From the third part, in the run of 08:04: the join test in
  `ex/p3/01-admission/`, `ex/p3/03-readmitted-by-proof/` and
  `ex/p3/04-signed-approval/`; the privilege test in `ex/p3/01-doors/`; the
  session-lock script in `ex/p3/11-the-session-lock/`; the
  column-encryption job script in `ex/p3/13-the-audit-and-the-approval/`;
  and, from the same suite's run, `ex/p3/05-etcd-kv-surface/`.
- From the first part, in the run of 05:00: the alert script and the sink's
  own tests in `ex/p3/17-the-sink-in-the-nightly/`.

**The hierarchy suite, the run of 08:04.** Verified.
`ex/p3/02-linked-clusters/` - the link TLS script between an upper and a
lower cluster; `ex/p3/02-app-key-per-node/` and
`ex/p3/03-enrolled-in-the-nightly/` - the store on the hierarchy's fixture.

**The store's own scripts, outside the nightly.** Illustrative: the record
of 2026-10-13 is the earlier chapters', and no run of these was read here.
The store script in `ex/p3/02-genesis-and-canary/`,
`ex/p3/02-versions-overlap/`, `ex/p3/02-lost-links/`,
`ex/p3/01-retired-node/` and `ex/p3/01-backup-is-ciphertext/`; the mutual
TLS script in `ex/p3/04-mutual-tls-script/`; a function's secret in
`ex/p3/01-function-secrets/` and `ex/p3/05-value-rotation/`; the broker
bridge in `ex/p3/05-bridge-password/`.

**The crates' unit tests, in the nightly's `deps` suite of 05:00.**
Verified, each with the crate's default features:
`ex/p3/06-keyed-code/`, `ex/p3/06-one-code-six-languages/`,
`ex/p3/06-password-policy/`, `ex/p3/07-proxy-login/`,
`ex/p3/08-id-token-verifier/`, `ex/p3/08-provider-table/`,
`ex/p3/09-levels-in-the-policies/`, `ex/p3/10-etcds-ranges/`,
`ex/p3/10-the-proxys-levels/`, `ex/p3/11-the-policies-text/`,
`ex/p3/11-the-proxys-entry/`, `ex/p3/11-the-proxys-rewrite/`,
`ex/p3/12-the-declaration-read/`, `ex/p3/12-the-registry-read-back/`,
`ex/p3/13-the-column-in-the-schema/`, `ex/p3/14-a-role-the-session-keeps/`
and `ex/p3/14-the-pool-and-the-admin-rows/`. The tests that count leaves
out are illustrative, each saying why: behind a feature that is off by
default, or returning early with no database - `ex/p3/07-the-crates-own-tests/`,
`ex/p3/08-flow-suite/`, `ex/p3/08-saml-and-oidc-tests/`,
`ex/p3/09-the-crates-labac-tests/`, `ex/p3/10-the-crates-mapping-tests/` and
`ex/p3/13-the-proxys-own-tests/`.

**The crates' public CI.** Verified, from each crate's own workflow on
GitHub: Schema Guard's declarations deployed into a real PostgreSQL
server, the tests the `deps` count does not run, in
`ex/p3/12-against-a-real-server/`; `sge`'s deploy in `ex/p3/12-sges-deploy/`;
the approval gate of `etcds` in `ex/p3/16-the-gates-own-tests/`; and
`signon`'s notifier in `ex/p3/17-the-notifiers-own-tests/`.

**The leveled-access suite, run by hand.** Illustrative: what each shows is
what the suite's scripts assert.

- `ex/p3/19-the-hand-run-environment/` - new: the six containers and what
  each holds, the seven scripts in order with the checks each asserts, 125
  in a full run, and how to run it by hand from its public files.
- `ex/p3/06-labac-accounts/` - the host program and the sign-in;
  `ex/p3/09-the-fixture/` - the six people, the four tables and what each
  person reaches; `ex/p3/11-both-modes/` - every person against every table
  in both modes, the composed statements, the writes and the one divergence;
  `ex/p3/10-the-regroup/` - the level asked and the three changes of groups.

**The supply chain.** `ex/p3/19-a-gate-that-fails-closed/` - new, simulated:
a model with its own binaries, crates and findings of a release built,
gated and published. A bill of materials per binary, a component with no
license that stops the build, three checks that each run whatever the
others found, a check that cannot run failing the gate, and a package built
and gated but held because a suite failed. It models the rules; the record
that the gate passed before three publishes is the nightly's.

The sections on what the argument does not reach have no example: what they
describe is an absence.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial): its README (the path, the fixture, what the
  checks show, the notes), the run-all script, the environment's settings,
  the provider, setup, sign-in, query and regroup scripts, the rules file,
  the schema and the rows, and the host program's module comment. Run by
  hand; no run recorded.
- `yt-cluster-lite/tests/nightly/results.yaml`: the runs of 2026-11-27, 2026-11-29
  and 2026-11-30 (the gate passed, 1.21.7 to 1.21.9 published; on 2026-11-30
  `topology-3` 473 passed, 0 failed), and of 2026-12-04 05:00 and 08:04 UTC
  (`topology-1` 308, `hier` 111, `topology-3` 473, `deps` 1677, none failed).
- the logs of those two runs of 2026-12-04: the per-script lines of the
  public join test, the public privilege test, the session-lock script, the
  public column-encryption job script, the alert script and the hierarchy's
  link TLS script; the `deps` log with each crate's test counts; and the
  file list and SBOMs of the package the run of 08:04 built.
- `yt-cluster-lite/tests/nightly/nightly.sh` (the suites, the `deps` suite, the
  SBOM step of the build, the order of release, gate and publish),
  `nightly/security.sh` (the gate's three checks) and `nightly/safety_badge.py`
  (its module comment); `topology/run_a.sh` for the four parts of the
  topology suite.
- `yt-cluster-lite/tests/.github/workflows/trivy.yml` (the daily scan of the
  published image).
- `yt-cluster-lite/SBOM.md`, `yt-cluster-lite/SECURITY.md`, its
  `.github/workflows/sbom.yml`, `audit.yml` and `trivy.yml`, and the module
  comment of `tools/sbom.py`.
- `sge/SECURITY.md`, `sge/lib-licenses.txt`, `sge/version.md`, and its
  `.github/workflows/sbom.yml`, `audit.yml` and `trivy.yml`.

Release notes: `signon/release-notes/1.1.0.md` (197 tests with every
feature) and `1.2.0.md` (published on crates.io 2026-11-29, though the note
says it is not); `ytproxy/release-notes/0.2.0.md` (492 unit tests with its
`labac` feature, the two modes);
`schema_guard/release-notes/2.5.0.md` (219 tests, 15 on a real PostgreSQL
server, 9 on the row-level security policies).

Chapters 01 to 18 of this part, for the store's record of 2026-10-13 and for
every tag this chapter summarises.

<!-- nav -->
*[&larr; 3.18 Audit, and being audit-ready](18-audit-and-being-audit-ready.md) &middot; [up: Part 3](00-part.md) &middot; [Part 4 &rarr;](../p4/00-part.md)*
<!-- /nav -->
