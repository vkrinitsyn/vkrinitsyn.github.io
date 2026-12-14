# 09-the-fixture - six people, four tables, and what each person reaches

**Class: Illustrative** - no run of this environment is recorded anywhere, so
no output is shown. It is the public suite for the leveled access path in
`yt-cluster-lite/tests` (PolyForm Noncommercial), run by hand and not by the
nightly; chapter 19 sets out that no run of it is committed. What each person
reaches is described below from its committed files - the rules and entries,
the test schema and its rows - and from its README's own account of what the
checks show. That account is **asserted** here: it is what the scripts
expect, not a result read.
**Requires:** to run: the suite's own list - `cargo`, `curl`, `python3`, `ssh`
to a docker host, a `ytproxy` checkout beside the test repository - and its
`run_all.sh`, which builds, brings up PostgreSQL, etcd, FerrisKey, the host
program and `ytproxy` twice, runs every check and takes it all down.

**Chapter:** 3.09, *LABAC defined*
**Supports:** the section *Six people, four tables: the model as a fixture* -
each person shows one clause of the chapter.

## What it shows

The rules, from the suite's `signon.json`, read a group's path at the
identity provider:

| group path | gives |
|---|---|
| `/dept/<d>` | the ABAC group `dept-<d>`, and the PostgreSQL role the staff work as |
| `/reviewers` | the ABAC group `reviewers`, and the role |
| `/clearance/<n>` | `sal`, the security access level, n |
| `/review/<n>` | the review level, n |

The entries: `dept-sales` and `dept-eng` at 4 on their own department -
select, insert, update and soft delete; `dept-hr` at 5 on its own, delete
too; `reviewers` at 1, select, on `*`.

The test schema's four tables: `projects`, a department and the security
access level of its own; `docs`, both through the row's project, a review
level of its own and a soft-delete column; `tasks`, the department through
the project and no level; `notices`, the security access level alone.

| person | the model makes | so, by the chapter's rules |
|---|---|---|
| alice | sales, security level 2, review 1 | sales projects at level 2 or below; may update them, never another department's |
| bob | engineering, security level 4, review 2 | every engineering project, up to the top level of 4 |
| carol | the reviewers, security level 3, review 3 | every department at level 3 or below, through the entry on `*`; changes nothing |
| dave | sales and HR, security level 1, no review level | level 1 rows only; deletes in HR, soft deletes and below in sales; no `docs` row, which declares a review level he lacks |
| erin | nothing: no rule maps her | signs in at the provider, gets no token |
| frank | sales, no level | no row of `projects`, `docs` or `notices`, each of which declares a level |

Each line is one clause of the chapter: carol is the entry on `*` with the
level still holding; frank is level 0 as a denial; erin is the model refusing
to make a subject; dave is the cumulative scale. A row with no level, such as
the HR project the rows leave unlabelled, counts as 0 and is reached by
anyone with a level of 1 or more in its department.

## What to look for

- **Two halves, one row.** Carol and alice both hold a level; only the
  attribute half differs - every department for carol, sales for alice.
- **One table with no level.** `tasks` declares only a department; whether a
  person reaches a task of a project above their level is the hidden-parent
  case, chapter 12's.
- **Both modes.** The checks run every person against every table under
  `ytproxy`'s rewrite and under row-level security, and expect the same rows;
  that is chapter 11's.

## What it cannot show

- **A result.** No run is recorded, so nothing here says the checks passed.
  What the environment verifies, and on what evidence, is chapter 19's.
- **The crate's decisions.** The suite builds the published `signon` 1.1 and
  drives it from outside; it is not the crate's own tests
  (`ex/p3/09-the-crates-labac-tests/`).

## Source

`yt-cluster-lite/tests/labac/README.md` (PolyForm Noncommercial), sections *The
fixture* and *What the checks show*; the suite's `signon.json`,
`schema.yaml` and `data.sql`. The per-person consequences in the last column
are worked out from those files by the chapter's rules, not read from a run.
