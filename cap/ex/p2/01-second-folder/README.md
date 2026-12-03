# 01-second-folder - prepare, the baseline row, and the folder that is not read

**Class: Verified** for the `prepare` half - the history table named by the
configuration and dumped to prove what it created is `sge/examples/baseline/`,
one of the sixteen directories case E1 of `sge/e2e/run.sh` starts on a fresh
`postgres:14`, and the dump below is that example's own expected file, which
E1's `diff` asserts: sge's `e2e` workflow, run `46928947673` of 2026-12-02, 51
assertions and none failed. The second-folder half is **Illustrative**:
`second-folder.sh` was **not run**, so no output is shown for it.
**Requires:** the `sge` binary, `psql` and a PostgreSQL to connect to - the
authoring machine has none of the three. Nothing cluster-specific, and no
container runtime.

**Chapter:** 2.01, *The industry standard, and what is kept*
**Supports:** §Taking over a database that already runs - `prepare` creating the
history table under the configured name, its first row being the baseline, and
the second folder as what makes a Flyway transition gradual. Also the chapter's
sharpest structural claim: nothing anywhere reads Flyway's own history table,
and that is a decision rather than an oversight.

## What it shows

Adoption in two moves, neither of which touches the other tool.

**Move one: `prepare` creates the history table and nothing else.** Not in the
default place, either - `sge.cfg` here names the table `sql_history` and puts it
in a schema called `sge`, which is the baseline example's own pair of lines. The
product's example dumps the result with `pg_dump` and diffs it against a file in
the repository, so what `prepare` creates is pinned: that table, its sequence,
its primary key, and nothing more.

**Move two: the new files go into a different folder.** The inherited folder is
never in `source_dir`, so nothing already applied can be run a second time -
by construction rather than by a check. From there the choice is to declare the
schema in YAML or to keep writing SQL as before; this example keeps writing SQL,
and the declarative file is chapter 04's.

The two moves together are what makes a Flyway transition gradual: Flyway keeps
running in parallel until every script it created is in production, and new
scripts go to the new tool. The cost is stated rather than hidden - the new
tool's history begins at the baseline row and knows nothing about what the other
tool applied, because nothing reads Flyway's history table.

Step 3 is the one a reader is most likely to disbelieve. `V2_5__add_index.sql`
is copied into the folder after `V3__add_phone.sql` has already run, so a file
with a lower version arrives after a higher one is applied - and it runs. A file
the history has not seen runs whatever its version: the history is read by
`source_type` and `version` as keys, not as a high-water mark. The article calls
out-of-order execution a setting on by default; there is no setting of that name
and nothing to turn off, which is **derived** from the code rather than stated.

## What `prepare` creates, as the product's example asserts it

`sge/examples/baseline/test_result.sql`, which `examples/baseline/test.sh`
diffs against a `pg_dump -s` of the prepared database. Comments, `SET` lines and
`COMMENT ON` are filtered out before the comparison, and the comparison itself
is `diff -B`, so the file's runs of blank lines carry nothing and are the only
thing collapsed here. Every other byte below is that file's:

```sql
ALTER SCHEMA public OWNER TO postgres;
CREATE SCHEMA sge;
ALTER SCHEMA sge OWNER TO postgres;
CREATE TABLE sge.sql_history (
    id integer NOT NULL,
    source character varying(250) NOT NULL,
    target character varying(250),
    source_type character(1) NOT NULL,
    version character varying(80) NOT NULL,
    created_on timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    checksum character varying(80),
    scheduled_on timestamp without time zone,
    script_tag character varying(80),
    catalog character varying(80),
    executed_on timestamp with time zone,
    executed_by character varying(80),
    ok boolean DEFAULT false NOT NULL,
    msg character varying(250),
    took_sec bigint DEFAULT 0 NOT NULL,
    times integer DEFAULT 1 NOT NULL,
    size bigint DEFAULT 0 NOT NULL
);
ALTER TABLE sge.sql_history OWNER TO postgres;
CREATE SEQUENCE sge.sql_history_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;
ALTER SEQUENCE sge.sql_history_id_seq OWNER TO postgres;
ALTER SEQUENCE sge.sql_history_id_seq OWNED BY sge.sql_history.id;
ALTER TABLE ONLY sge.sql_history
    ADD CONSTRAINT sql_history_pkey PRIMARY KEY (id);
REVOKE USAGE ON SCHEMA public FROM PUBLIC;
GRANT ALL ON SCHEMA public TO PUBLIC;
```

Three of those statements are the database's own rather than `prepare`'s: the
`public` schema's owner and the two grants on it are what `pg_dump -s` says
about a fresh PostgreSQL whatever has been migrated into it. What `prepare`
added is the `sge` schema, the table, its sequence and its primary key, and the
expected file holds nothing else.

Three columns there are worth naming now and are chapter 03's to explain.
`target` is why one directory applied to staging and then to production is the
same files twice rather than a script regenerated for each: a run reads only the
rows naming its own target. `checksum` is nullable, which is what makes the
baseline row - and the practice in `ex/p2/01-checksum-clear/` - possible.
`times` counts re-runs of one row rather than adding a second.

## How to run it

```sh
# fill the four connection lines in sge.cfg, and export PGHOST, PGDATABASE,
# PGUSER and PGPASSWORD for the psql of step 0, at the same database
./second-folder.sh
```

The script prints every command before running it, and does four things after
step 0's stand-in for the other tool: `prepare`, a `migrate` of the new folder,
a second `migrate` after a lower-numbered file is dropped into it, and an `info`.
`new/after.sql` reads the history table back at the end of each `migrate` - an
A-type script lives in the scripts folder with the rest, is not tracked in the
history itself, and a failure in it does not fail the migration.

To run the product's own baseline example instead, from a clone of `sge` with
Docker available: `e2e/run.sh`, which starts a fresh PostgreSQL per example.

## What to look for

- **The first row of the history, after `prepare`.** Source `baseline`, type
  `S`, and no checksum - a baseline carries none, by the code's own branch. The
  row is also the lock the whole run takes: every `migrate` selects it `for
  update` before it reads anything else. Chapter 03 owns the row.
- **`sge.sql_history`, not `public.sge_history`.** The configuration names both
  the table and its schema, which matters on a database somebody else's tool
  already has opinions about.
- **Nothing in `inherited/` acquires a history row.** Not skipped, not recorded
  as skipped: never seen. That is the whole mechanism of the second folder.
- **Step 3's lower version runs.** After it, `info` lists both 2.5 and 3 as
  applied - which is all this example claims about `info`: the history is keyed
  by type and version, not kept as a high-water mark.
- **The other tool's history table is untouched.** Deliberately. Whether not
  importing it is permanent or merely not built is one of the chapter's open
  questions.

## What it cannot show

- **`second-folder.sh` was not run.** No transcript, no row counts, no timings:
  the authoring machine has no PostgreSQL and no container runtime. The dump
  quoted above is the repository's own expected file, not something produced
  here.
- **There is no Flyway in this example.** `inherited/` is applied with `psql` by
  hand as a stand-in. What a real Flyway project does with its own history table
  while this runs in parallel is not exercised anywhere in the estate.
- **The gradual transition is a claim about a process, not about code.** Nothing
  in the repository exercises an environment chain or a parallel run of two
  tools, so the two-folders path is **asserted** by the author's article.
- **The baseline row's contents are read back by the script, not printed here.**
  `new/after.sql` is the thing that reads them; what the row holds is chapter
  03's, with its conditions.

## Source

`prepare` creating the history table under a configured name and schema, and
what the result dumps to, are `sge/examples/baseline/` - its `README.md`,
`test.cfg`, `test.sh`, `after.sql` and `test_result.sql`. That example runs on a
fresh `postgres:14` in `sge/e2e/run.sh` case E1, which
`.github/workflows/e2e.yml` runs on every push, on every pull request and on a
daily cron - **tested**, in run `46928947673` of 2026-12-02. The
history table's columns are the same example's expected dump and
`sge/src/hl_table.yaml` - **shipped**. The baseline row's type and its empty
checksum are `sge/src/lib.rs` (`BASELINE`) and `StatementLog::instance` in
`sge/src/dbm_log.rs`; the `for update` lock on that row and the
`where target = $1 and ok` read are `StatementLog::load_all` in the same file -
**shipped**. `times` counting re-runs in place is `persist_into`, same file -
**shipped**. The second folder, the parallel Flyway run until its scripts are in
production, and out-of-order execution are the author's article *Migrating from
Flyway and Liquibase* - **asserted**; that there is no setting of that name is
**derived**. A-type scripts being untracked and not failing a migration is
`sge/examples/baseline/after.sql` and the product page - **shipped**.
