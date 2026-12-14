# 11-both-modes - every person against every table, under the rewrite and under row-level security

**Class: Illustrative** - no run of this environment is recorded anywhere, so
no output is shown. It is the public suite for the leveled access path in
`yt-cluster-lite/tests` (PolyForm Noncommercial), run by hand and not by the
nightly; chapter 19 sets out that no run of it is committed. What follows is
described from its committed files - the query script, the rules, the schema
and the rows - and from its README's own account of what the checks show.
That account is **asserted** here: it is what the script expects, not a
result read.
**Requires:** to run: the suite's own list - `cargo`, `curl`, `python3`, `ssh`
to a docker host, a `ytproxy` checkout beside the test repository - and its
`run_all.sh`, which builds, brings up PostgreSQL with one database per mode,
etcd, FerrisKey, the host program and `ytproxy` twice, runs every check and
takes it all down. The query script needs the sign-in script's tokens.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the section *A hidden parent denies in both modes, and both
return the same rows* - the same rows in both modes, the hidden parent, and
the one place the two answer differently.

## What it shows

The schema is deployed twice, once per mode, with the same rows, and a
`ytproxy` stands in front of each. The query script sends every statement
through both, as each person, and expects the same answer from each. The
people and tables are chapter 09's fixture (`ex/p3/09-the-fixture/`).

| person | `projects` | `docs` | `tasks` | `notices` |
|---|---|---|---|---|
| alice - sales, level 2, review 1 | 1 | 10 | 100 | 1 2 5 |
| bob - engineering, level 4, review 2 | 3 4 | 30 40 | 102 105 | 1 2 3 4 5 |
| carol - every department to read, level 3, review 3 | 1 2 3 5 6 | 10 11 20 30 50 60 | 100 101 102 103 104 | 1 2 3 5 |
| dave - sales and HR, level 1, no review level | 1 5 6 | none | 100 103 104 | 1 5 |
| frank - sales, no level | none | none | none | none |

Read against the chapter:

- **A hidden parent denies.** `tasks` declares a department and no level.
  Alice does not get task 101, which belongs to a sales project above her
  level, and frank, who reads no project, gets no task. Under the rewrite the
  proxy writes the project's conditions into the path; under row-level
  security PostgreSQL applies the project's policy to the task's.
- **Every department, and the path still read.** Carol holds select on every
  department, and still does not get task 105, of the top-level project she
  may not read: the department is not asked, the path is.
- **The same statements, the same answers.** Beyond plain reads, a join of
  two covered tables, a subquery, a count and a union; inserts in and out of
  a person's department and level, an update kept to a person's rows and one
  that would raise a row's level, a soft delete, and deletes by the delete
  level; a session that lowers its level, a token minted for a lower one;
  and a connection with no token, or with text that is no token, refused.
  Each is expected to give the same in both modes.
- **The one divergence.** Alice's insert into another department inside an
  open transaction is expected to be refused in both, with the same
  insufficient-privilege code: under row-level security as the database's
  error, under the rewrite as the proxy's own refusal, which ends the
  session.

## What to look for

- **Two different mechanisms, one table of answers.** The script does not
  branch on the mode except at the transaction check.
- **Writes leave nothing.** Every write the script lets through is rolled
  back, so both modes and every run see the same rows.

## What it cannot show

- **A result.** No run is recorded, so nothing here says the checks passed.
  What the environment verifies, and on what evidence, is chapter 19's.
- **The session lock.** The suite builds the published `signon` 1.1 and
  Schema Guard 2.5; the lock of the chapter's section 6 is tested by the
  cluster's integration suite (`ex/p3/11-the-session-lock/`), not here.
- **A login that does not come through the proxy.** Every statement in the
  script goes through a `ytproxy`; the direct-login cells of the chapter's
  table stay **derived**.

## Source

`yt-cluster-lite/tests/labac/README.md` (PolyForm Noncommercial), sections *The
fixture* and *What the checks show*; the suite's `50_queries.sh`,
`signon.json`, `schema.yaml` and `data.sql`. The rows in the table are the
script's expected values, not output.
