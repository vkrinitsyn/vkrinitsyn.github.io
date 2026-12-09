---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "14"
order: 514
title: "Status and roadmap"
permalink: /cap/5/14-status-and-roadmap/
---

# 14. Status and roadmap

> Every chapter of this part tags its claims shipped, tested, in the tree,
> design or not built. This chapter puts the tags in one place: what `yui`
> 0.4.1 is, what 0.4.2 added a day later, what is built after it and not
> released, what the test suites showed,
> what is in the repository and not in the product, what is known to be wrong,
> and what waits on what. It is a snapshot, and says so. The reader should
> finish able to tell, for any feature of `yui` the part has described,
> whether they can use it today, how sure the evidence is, and what it waits
> for if they cannot.

## The date

This chapter describes `yui` 0.4.1 as published on 2026-12-07 - a deb, an
rpm, a static tarball and the image `dbinvent/yui:0.4.1` - built from the
repository's commit of that night, and the suite run made on that tree a few
hours before. Anything later is outside it. The release notes for 0.4.1 list
a dependency fix, two test changes and the banner; they do not list most of
what the published build contains, so the build, not the notes, is the
reference here. **Shipped**.

0.4.2, published on 2026-12-08 in the same four forms, is the next
section's. It moves the rows it names; the tables after it keep the 0.4.1
they were written for.

## What 0.4.2 added

| area | in 0.4.2 | chapter |
|---|---|---|
| the no-code forms: the server module compiled and mounted, its pages routed, the form editor | yes | 07, 08 |
| a cell drawn by another form: a JSON value shown and edited through the form it names, as one object or a table of rows | yes | 05, 08 |
| LABAC on screen: a person's level on a form, the fields above it read only or hidden, each save checked again on the server | yes | 12 |
| forms over etcd keys, and approvals on the etcd server's gate: votes by level, etcd checking each | yes | 11 |
| a person's rows through `ytproxy` (`[labac]` in the `--sso` file): the SQL rewritten by labels and levels | yes | 12 |

The release notes for 0.4.2 list these. Its suites, run on the lab's docker
host on 2026-12-08, on a tree with uncommitted changes that were committed as
0.4.2 less than an hour later:

| suite | covers | result |
|---|---|---|
| S7a | no-code forms through the API | 18 passed |
| S7e | no-code forms in a browser, a cell drawn by another form | 2 passed, 1 ignored (the recorded demo) |
| S7f | the forms' tables made at the first save | 1 passed |
| S17s | LABAC in the interface, with `signon`'s sessions | 1 passed |
| S17q | approvals over etcd, in the API and a browser | 1 passed |
| S17p | each person's rows through `ytproxy` | 1 passed |

With the 0.4.1 run of the suites 0.4.2 did not change, the runner's state
holds 30 suites passed and none failed, the recorded demos included; two of
those demos, the approvals and the rows through `ytproxy`, are on
dbinvent.com/yui. **Shipped**; **tested**, one run each.

## Built after 0.4.2, not released

0.5.0 is built and not published, so none of it is **shipped**.

| area | in 0.5.0 | chapter |
|---|---|---|
| encrypted columns: a form over a table whose column `ytproxy` encrypts reads and writes it plain, the node holding the envelope | built, text columns only | Part 3, 13 |
| column level: by `signon`'s tree, a column the person may not read hidden and never read, one they may not update read only, an insert per column | built | 12 |

It needs `signon` 1.3.0 and is checked against `ytproxy` 0.4.0, neither
published. Its unit tests, 309, passed on 2026-12-09 in a run on the machine
this book was written on; S17p, with the column level's case added, passed
once on 2026-12-08 (2 passed). The encrypted column has a recorded demo, a
form beside `psql` on a node, whose test asserts the envelope.

## What is shipped

| area | in 0.4.1 | chapter |
|---|---|---|
| one binary with the Vue application built in, HTTPS of its own, six languages | yes | 03 |
| first start, setup token, systemd unit, container entry point | yes | 03, 06 |
| own sign-in: Argon2id passwords, an hour's session in an encrypted cookie, a per-login proof key | yes | 09, 10 |
| sign-in through `signon` with `--sso`, by a strict rules file | yes | 09 |
| the cluster list, a cluster's nodes and their runtime state, in the browser | yes | 01, 04 |
| cluster discovery, nodes added over SSH with pinned host keys, provisioning, install, purge, pause | API only | 02, 06 |
| tables, their replication settings, triggers, compare | API only | 05 |
| jobs of SQL across nodes, data diff across nodes | API only, in memory | 01 |
| SQL and shell on a node | API only | 01 |
| node health, samples, activity | API only | 04 |

"API only" means the route is in the product and tested, and no page of the
application calls it. Of the ten pages the application routes, seven are
sign-in pages; the three others read. **Shipped**.

<figure>
<img src="/cap/img/p5-14-state-map.svg" alt="five lanes - on a page, API only, in the tree, design, in no plan - with each part of yui as a chip in its lane and the suites that test it">
<figcaption><b>Figure 5.14.1.</b>
Each part of `yui` this part describes, placed in the lane of its state on
2026-12-07, with the suites of the lab run that cover it; below, the evidence
each word stands on.
</figcaption>
</figure>

## What the suites showed

`yui`'s end-to-end suites each start from nothing - their own database, their
own `yui`, for group 2 three `dbinvent/yt` node containers - and clean up
after themselves. The run this part relies on, on the lab's docker host:

| suite | covers | result |
|---|---|---|
| login | the login page, the root redirect | 4 passed |
| S1 | first run and the setup token | 14 passed |
| S2 | sessions, cookies, passwords | 15 passed |
| S3 | users and groups | 8 passed |
| S4 | clusters and nodes, secrets screened, restart | 10 passed |
| S5 | testing a PostgreSQL URL | 9 passed |
| S6 | `/api/v1` against a stub | 9 passed |
| S7a | no-code forms | 2 passed, 11 failed: the module is not mounted |
| S8 | jobs and diffs, empty and by role | 8 passed |
| S9 | the pages in a browser | 5 passed |
| S10 | `--sso` | 8 passed, and three bad files refused at start |
| S11 | nodes over SSH, install, provision, set-up | 9 passed |
| S12 | SQL and shell on nodes, by group | 4 passed |
| S13 | discovery, health, samples, the runtime tab on three nodes | 7 passed |
| S14 | tables, settings, triggers, wipe, compare | 10 passed |
| S15 | jobs and diffs on three nodes | 5 passed |
| S16 | pause, resume, purge | 5 passed, 1 ignored |

16 suites pass and one fails, as its own notes expect. S16's ignored test is
the one that would see a paused node report itself paused: `ytserv` 1.21.11
does not act on the pause row `yui` writes, so `yui` answers 409 with the
node's state, and a pause through `yui` has no effect on that version.
**Tested**, in the sense defined for the whole part: one run, on one day, at
one tree.

*Example: `ex/p5/14-the-suite-run/`.*

## What CI gates

| workflow | runs on | gates |
|---|---|---|
| `test.yml` (`TestYUI`) | every push and pull request to `main`, on a self-hosted runner | the four login tests, against a `yui` built from the push and a PostgreSQL service |
| `audit.yml` | every push and pull request, and weekly | `cargo audit`, with two advisories ignored by configuration, each with its reason |
| `trivy.yml` | every push and pull request, and weekly | a scan failing on high and critical findings |
| `publish.yml` | after `TestYUI` passes on `main` | builds and publishes the four packages |

The suites are not in CI: they run by hand on the lab's docker host, and the
suite plan says group 1 is meant to run in GitHub as a matrix. `yui`'s unit
tests - the DPoP refusals, the shared-row format, the access module - run in
no workflow, and no recorded run of them was read for this part. So the
evidence under a "tested" tag in Part 5 is the lab run, and the evidence
under a "shipped" tag that a unit test covers is the test's source, not its
result. **Shipped** for the workflows.

*Example: `ex/p5/14-what-ci-runs/`.*

## In the tree, not in the product

| what | state | chapter |
|---|---|---|
| a Monitor page over samples and activity | written, no route | 04 |
| Jobs and Diff pages | written, no route | 01 |
| the no-code forms: server module and pages | written, not compiled, not routed; the `signon` LABAC caller not wired - all shipped in 0.4.2 (above) | 07, 08, 12 |
| a data diff on the cluster's own diff module | written, not compiled | - |
| an OpenFlow sample | a document in a comment | 07, 11 |

**In the tree.**

## Known to be wrong, now

The open list, from `yui`'s own suite notes and from reading the code for
this part:

| finding | where it shows | chapter |
|---|---|---|
| a pause has no effect on `ytserv` 1.21.11 | S16; `yui` answers 409 with the node's state | above |
| the trigger route writes its own DDL rather than calling the cluster's set-up | `tabl.rs` | 01 |
| a table's settings saved through `yui` replace every field it does not show with a default; last writer wins | `tabl.rs` | 05 |
| the all-nodes settings and wipe routes answer success for a partial write | `tabl.rs` | 01, 05 |
| jobs and diffs are lost at a restart | `job.rs`, `diff.rs` | 01 |
| the runtime cards' statistics are never fed; the reconnect pass sleeps 1000 s | `node.rs`, `node_api.rs` | 04 |
| the generated certificate lasts 100 days and nothing renews it | `config.rs`; `/auth/cert` is 501 | 03 |
| one proof key per login: a second sign-in of the same login breaks the first session | suite notes | 10 |
| the page's proof drops the query that the server binds | `dpop.ts`, `auth.rs` | 10 |
| no operation is recorded with the person who asked for it | `src/ytc/` | 13 |
| the cluster page has no rename | suite notes | - |
| an unknown job or diff answers 500 rather than 404; a job's error text loses the server's message | suite notes | - |

**Derived** for the rows read from the code; **shipped** as recorded for the
rows from the suite notes.

## What waits, and on what

`yui`'s task list orders the rest of the work. What is ready, with its parts
written as first drafts and to be finished by hand, is the no-code
milestone: compile and mount the module, route its pages, wire the `signon`
caller, translate the texts, then write the suites S7b to S7e - in 0.4.2 all
done but S7b to S7d. What waits:

| work | waits for |
|---|---|
| cluster and node administration pages | a decision on how `yui`'s and `ytctl`'s configuration models relate |
| tables and triggers pages | a decision on what putting a table under replication and wiping it mean |
| features, schema, environments and topology pages | a port of `ytctl` code, since `yui` no longer builds `ytctl` |
| a configuration-table editor | replaced by the no-code form over a configuration module |
| flows and BPMN (approvals themselves run in 0.4.2) | an executor in `rppd`; the cluster's own etcd with the authentication and the gate (chapters 08, 11) |
| applications: pages of widgets on the form rows | the forms first |
| dropping an ignored dependency advisory | an upstream release |

**Design**; `tasks.md`, `TODO.md`.

The two decisions in the first two rows are the gates the part kept meeting:
the trigger route of chapter 01 and the table settings of chapter 05 are what
the second decision would settle, and the shared row of chapter 02 is what
the first one would.

## Estimates

The no-code plan and the task list give each phase and task a range of lines
of code; the plan adds days. One comparison is possible, of size only: the
no-code code in the tree is within the plan's range for its first two phases
(chapter 08). No source records time spent against time estimated.

## Where the argument fails

**A snapshot.** Every row here is true of one published build and one suite
run. The repository moves daily; 0.5.0's rows are of a build that is not
published at all.

**"Tested" means one run.** On a lab host, at a tree with uncommitted changes
that were committed minutes later; repeatable by the suite runner, and not
repeated for this part.

**The release notes under-describe the release.** A reader who goes by them
would not know that 0.4.1 includes purge, pause, the table routes or the
suites.

**The roadmap is the repository's own.** Its order and its gates are the
project's plan as written, not commitments with dates.

## What follows

This is the last chapter of the book's body. Part 1 argued that a cluster can
be operated through SQL; this part has shown the face over that SQL as it is
today - a binary that reads the cluster faithfully, writes it mostly through
the cluster's own functions, signs people in carefully, and keeps too little
record of what it was asked to do. The appendices follow.

## Examples

Both are **verified**: the runner's record of the lab run, and GitHub's log
of the workflow that ran on the published commit. `ex/README.md` defines the
classes.

- `ex/p5/14-the-suite-run/` - the runner's state file for the run, a line
  per suite with its result, its time, the commit and the dirty mark, and
  which chapter quotes each suite's own log. It marks that nothing was run
  again and that no unit test is in it.
- `ex/p5/14-what-ci-runs/` - the test step of `TestYUI` on `f1f521f`: the
  four login tests that gate a publish. It marks that nothing past the
  sign-in page is checked there.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `release-notes/0.4.0.md`, `release-notes/0.4.1.md`,
  `release-notes/0.4.2.md`, `version.md`, `Cargo.toml`; the tags `v0.4.0`,
  `v0.4.1`, `v0.4.2`; `release-notes/0.5.0.md` (not released).
- `.github/workflows/test.yml`, `audit.yml`, `trivy.yml`, `publish.yml`;
  `.cargo/audit.toml`.
- `tests/SUITES.md` (the suites, the defects found and fixed, the open list,
  the runner), `tests/run.sh`; `target/suites/state` and
  `target/suites/<suite>.log` of the lab run, 2026-12-06 23:50 to
  2026-12-07 00:03 UTC, and of the 0.4.2 suites, 2026-12-08 16:17 to 17:37
  UTC.
- `tasks.md`, `TODO.md`, `arch.md` §3, `nocode.md` §6.
- `web/src/router.ts`, `web/src/views/`, `src/main.rs`, `src/ytc/mod.rs`
  (what is routed, compiled and mounted).
- Runs: `TestYUI` 47723229542; `Publish yui` 47723665764.

External: none.

<!-- nav -->
*[&larr; 5.13 Audit in the interface](13-audit-in-the-interface.md) &middot; [up: Part 5](00-part.md)*
<!-- /nav -->
