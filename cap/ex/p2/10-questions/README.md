# 10-questions - every question read only, every answer its own transaction

**Class: Verified** - what this directory exists to show is asserted twice in
sge's repository against a real PostgreSQL that the tests start themselves:
`plan_asks_the_database` in `sge/src/lib.rs`, which plans a script of thirty-odd
statements and then counts the rows, the columns and the sequence afterwards,
and `a_question_holds_no_lock` in `sge/src/dbm_digest.rs`, which asks four
questions directly and then inspects `pg_locks`, the sequence and the session.
Both are quoted below with their assertions. `src/`, `setup.sql`, `check.sql`
and `run.sh` here put the same questions through the `sge` binary instead of
through the library, and **were not run**: no output of theirs is shown.
**Requires:** for the cited half, `cargo test` and the PostgreSQL **server
binaries** installed - `Pg::start` finds `initdb` under `PG_BIN` or
`/usr/lib/postgresql/<ver>/bin`, and without one each test prints "no PostgreSQL
installed: skipped" and passes, so a green run is not by itself evidence.
`sge/.github/workflows/coverage.yml` installs the server and runs the whole
`cargo test` on every push and pull request, which is where these two do run.
For `run.sh`: the `sge` binary at **2.6.0 or later**, `psql`, a PostgreSQL
reachable by `sge.cfg`, and a user who may create a schema, a function, a type,
a policy and a sequence. Step 3 of `run.sh` additionally wants
`pg_stat_statements`, and says so and skips itself without it. No cluster, no
container runtime, no local PostgreSQL on the authoring machine.

**Chapter:** 2.10, *Dry run, plan, approval*
**Supports:** the section *What the digest reads, and what a question may ask* -
that the steps are taken against the database as it is now, that each is one
question in a read-only transaction with two `LOCAL` timeouts, and that a
question refused or locked out is unanswered and costs no other its answer.

## What it shows

Three things, in the order a reviewer would want them: what is asked, how it is
asked, and what is left behind.

**One: what is asked.** `questions()` walks the steps a script's reading left
and turns each into one of four kinds (**shipped**, `sge/src/dbm_digest.rs`):

| kind | from | the question |
|---|---|---|
| `Exists` | a DDL's `IF [NOT] EXISTS`, and the table of every counted statement | the catalog, by schema and name as Postgres has them |
| `Count` | an `UPDATE`'s or `DELETE`'s `WHERE`, a `TRUNCATE`'s table, a `DO`'s counted statement | `SELECT (<the count>)::bigint` |
| `Keyed` | a data file's rows, and the deletes a `clean` would make | one count per batch of keys |
| `Holds` | a `DO` block's `IF` condition | `SELECT (<cond>)::boolean` |

A `Count` is skipped outright where the matching `Exists` did not come back as
1: a count of a table the database has not is never asked (**shipped**, the
`continue` at the head of `Question::Count` in `ask`). Three shapes are
deliberately not read at all - `COPY`, `INSERT ... SELECT` and psql's own
backslash commands - and are counted into `statements not read: N` instead
(**shipped**, `Reader::statements` and `chunk`; `without_copy` is the pass that
keeps a `COPY ... FROM stdin`'s data rows from being read as SQL at all, and
`sge/release-notes/2.5.1.md` records the defect of exactly that shape: built
against sqlparser 0.64, the statements *after* a `COPY ... FROM STDIN` were
taken for its data and left out of the plan, fixed in 2.5.1).

**Two: how it is asked.** One function, nine lines, and the whole of the safety
is in them:

```rust
async fn one(db: &Client, path: &Option<String>, sql: &str, params: &[&Param]) -> Option<tokio_postgres::Row> {
    let mut begin = "BEGIN READ ONLY; SET LOCAL lock_timeout = '10s'; SET LOCAL statement_timeout = '60s'".to_string();
    if let Some(p) = path {
        begin.push_str(&format!("; SET LOCAL search_path TO {}", p));
    }
    let row = match db.batch_execute(&begin).await {
        Ok(()) => db.query_one(sql, params).await.ok(),
        Err(_) => None,
    };
    let _ = db.batch_execute("ROLLBACK").await;
    row
}
```

**Shipped**, `sge/src/dbm_digest.rs`. Read it as five separate guarantees:

- `READ ONLY`, so a condition that tries to write changes nothing;
- `SET LOCAL`, so a question that turns read only off again does not affect the
  next one, nor the session the plan's other work uses;
- the `ROLLBACK` runs whatever happened, and the locks the question took go
  with it;
- `.ok()` on the query, so one question refused - by the read-only transaction,
  by `lock_timeout`, by `statement_timeout`, by a permission - is simply
  unanswered, and the loop in `ask` goes on to the next;
- `SET LOCAL search_path`, so a name written without its schema is looked up as
  the script's own `search_path` would look it up, not as the plan's connection
  would.

An unanswered question is not a guessed one. Where the answer is missing the
digest reports the statement rather than a row count, which is the
`N statements` of the caveat line, and
`digest.counts` in `sge/locales/digest.yml` spells out why: "rows counted in
the database as it is now; N statements: their rows not counted - on a table the
plan creates, or a statement that cannot be counted" (**shipped**).

**Three: what is left behind - nothing, and that is asserted.**
`a_question_holds_no_lock` asks four questions of a one-row table, two of them
hostile, and then checks:

```rust
let a = ask(&db, qs).await;
assert_eq!(a.get(&count("public.t", "SELECT count(*) FROM public.t")), Some(&1));
assert!(!a.contains_key(&count("public.t", "SELECT count(*) FROM public.t WHERE nextval('public.s') > 0")), "{:?}", a);
let locks: i64 = db.query_one("SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND relation = 'public.t'::regclass",
    &[]).await.unwrap().get(0);
assert_eq!(locks, 0);
let called: bool = db.query_one("SELECT is_called FROM public.s", &[]).await.unwrap().get(0);
assert!(!called);
let ro: String = db.query_one("SHOW default_transaction_read_only", &[]).await.unwrap().get(0);
assert_eq!(ro, "off", "the session as it was");
```

**Tested.** Four assertions in four lines: the plain count answered, the
`nextval` one *absent from the answers* rather than answered wrongly, no lock
left on the table, the sequence never advanced, and the session read-write as it
was although one of the four questions called
`set_config('default_transaction_read_only', 'off', false)`. The question that
could not be answered cost the other three nothing.

`plan_asks_the_database` is the same guarantees from the far end: it plans a
real script against a real server and then asserts

```rust
for (t, rows) in [("public.t", 3), ("public.e", 2), ("public.k", 1)] {
    let n: i64 = c.query_one(format!("select count(*) from {}", t).as_str(), &[]).await.unwrap().get(0);
    assert_eq!(n, rows, "{}", t);
}
let cols: i64 = c.query_one("select count(*) from information_schema.columns where table_name = 't'", &[]).await.unwrap().get(0);
assert_eq!(cols, 2);
let called: bool = c.query_one("select is_called from public.s", &[]).await.unwrap().get(0);
assert!(!called, "a plan takes no value from a sequence");
```

**Tested**, `sge/src/lib.rs`. It asserts one more thing worth having: with
PostgreSQL 14 or newer it creates a role holding `pg_read_all_data` and nothing
else, plans again as that role, and asserts the two plans are the *same string*.
A plan needs read rights and no others.

**And the counts themselves are asserted, line by line.** The same test holds
the whole body of the page it expects, which is why `src/V1_1__ask.sql` here is
a near-copy of its fixture:

```text
- **public.a**
  - `V1_1__smart.sql`: dml update 1
- **public.e**
  - `V1_1__smart.sql`: dml update 1 statement
- **public.k**
  - `V1_1__smart.sql`: dml delete 1, truncate 1
- **public.n**
  - `V1_1__smart.sql`: ddl create (id) | dml update 1 statement, truncate 1 statement
- **public.o**
  - `V1_1__smart.sql`: ddl alter: drop constraint o_chk; drop trigger trg; drop policy pol; index o_id (id); alter: add z
- **public.t**
  - `V1_1__smart.sql`: ddl alter: add email | dml insert 1, update 4, delete 1
- **other**
  - `V1_1__smart.sql`: ddl sequence public.s2; drop function f; drop type ty
```

Read the three most instructive lines. `public.a` is `update 1` because the
read-only escape attempt *was* answered - a count is a read, and
`set_config(...) = 'off'` is true in a read-only transaction too - so the row is
counted and the write still never happens. `public.e` is `update 1 statement`,
not `update 1`: that question called `nextval`, which a read-only transaction
refuses, so the statement is reported with no count attached. And `public.n` is
`update 1 statement, truncate 1 statement` because the plan creates that table
itself: there is nothing in the database to count. One script, three different
outcomes for three `UPDATE`s, each of them honest about what it knows.

The same test also asserts fourteen strings that must *not* be on the page -
`gone`, `t_pkey`, `never`, `add name`, `copy`, `no_chk`, `notrg`, `nopol`,
`plpgsql`, `schema shop`, `nof`, `noty`, `add id`, `shop.o` - every one of them
a condition that did not hold, or a shape that was not read. A plan that said
`DROP TABLE IF EXISTS public.gone` would be noise, and the absence is tested.

## How to run it

The cited half needs sge's tree and the PostgreSQL server binaries:

```sh
cd sge
cargo test --lib plan_asks_the_database
cargo test --lib a_question_holds_no_lock
```

Watch for "no PostgreSQL installed (PG_BIN, /usr/lib/postgresql): skipped" on
stderr: without a server both tests pass by returning, and prove nothing.
`PG_BIN=/path/to/bin` points `Pg::start` at one.

The wider half, through the binary, which was not run for the book:

```sh
$EDITOR sge.cfg                 # the four connection lines
sh run.sh
psql -f teardown.sql
rm -rf out
```

`run.sh` loads `setup.sql`, plans with `--jira_prefix=PROJ` into `out/plan.md`
and `out/plan.sql`, offers the questions themselves out of
`pg_stat_statements` where that is installed, and then runs `check.sql`, whose
twelve rows each name what was checked, what it should be and what it is. To see
the questions whether or not `pg_stat_statements` is there, set
`log_statement = 'all'` on the server for the one run and read its log: every
one of them is a `BEGIN READ ONLY` followed by one `SELECT` and a `ROLLBACK`.

## What to look for when it is run

- **`check.sql`: twelve rows whose `want` and `got` columns agree.** That is the
  whole assertion. Any disagreement is more interesting than anything else in
  this directory.
- **`default_transaction_read_only` still `off` in the session.** One question's
  `WHERE` turned it off inside its own transaction. `SET LOCAL` and the
  `ROLLBACK` are what make that harmless, and this is the row that shows it.
- **`ask.s` with `is_called` false.** The sequence a question tried to take a
  value from. A plan that advanced it would have changed the database while
  claiming to describe it.
- **`ask.a` still holding exactly its one row, `x = 1`.** The read-only escape
  attempt's target table.
- **`ask.t` with two columns, no `email`, no `name`.** Conditional DDL was asked
  about, not performed.
- **On the page: `update 1`, `update 1 statement` and
  `update 1 statement, truncate 1 statement` on three different tables.** The
  three outcomes above, in the artifact a reviewer reads. If `ask.e` comes back
  as `update 1` rather than `update 1 statement`, the `nextval` question was
  answered - which would mean the read-only transaction is no longer there, and
  would be the most valuable thing anybody could find here.
- **`statements not read: 3` in the `other` bucket.** The `INSERT ... SELECT`,
  the `COPY ... FROM stdin` and the `\echo`. The exact number is what to read:
  an honest unread count is the claim, and a number that drifts as sqlparser is
  upgraded is the defect 2.5.1 fixed once already.
- **No `shop.o` anywhere, and `alter: add z` on `ask.o`.** The same two
  statements under one `search_path`: the first names a table that schema has
  not, the second is found on the path. Both conditions were asked under
  `SET LOCAL search_path`, not under the plan's own.
- **The queries in `pg_stat_statements`, if it is there.** Each count is a
  `SELECT (SELECT count(*) ...)::bigint`, each `IF` a
  `SELECT (...)::boolean`, and each appears once however many statements led to
  it: the questions are a `BTreeSet`, so two identical conditions are one
  question (**shipped**, `finish` collects into `BTreeSet<Question>`).

## What it cannot show

- **Nothing in this directory was run here.** The two tests, their assertions
  and the expected page lines are sge's own, quoted with their paths and names.
  `src/`, `setup.sql`, `check.sql` and `run.sh` are **shipped** and **derived**
  from the lines named above, and no transcript of them exists.
- **How long a plan takes, or how often a question is locked out.** The two
  settings are `lock_timeout = '10s'` and `statement_timeout = '60s'`, and they
  are limits, not timings. No source read for the chapter records a plan's
  duration or a locked-out question, and nothing here measures either. Against a
  busy production database that is the figure that decides what planning costs,
  and the chapter lists it to verify.
- **What a question costs the database it asks.** Each count is a real
  `count(*)` over a real table with the statement's own filter, so a plan of a
  `DELETE FROM big_table WHERE ...` reads that table. There is no sampling, no
  estimate and no `reltuples` shortcut anywhere in `ask`, and no source says
  what that is like at size.
- **A question refused for want of rights.** `plan_asks_the_database` shows
  that a read-only role makes the *same* plan, which is the opposite case. What
  a plan looks like when a role cannot read one table of many - some counts
  answered and some not - is not asserted anywhere, and `check.sql` does not
  reach it.
- **The script's SQL in the plan's own SQL file.** It is not there: a `V` script
  lands as its include line. `ex/p2/10-plan-text/` is that half, and this
  directory's whole page is the other artifact of the same run.
- **A verdict.** Nothing on the page says any of these statements is backward
  compatible or is not. Neither `dbm_digest.rs` nor `sge/locales/digest.yml`
  contains the word, chapter 12 is the rule the reviewer holds instead, and
  `ex/p2/08-diff-verdict/` is where a verdict does exist - outside the artifact
  a reviewer approves.
- **A cluster.** The row counts these questions produce are deliberately left
  out of what nodes are compared on, because under writes no two nodes count the
  same. `ex/p2/10-cluster-plan/` is that decision and the two it replaced.

## Source

`sge/src/dbm_digest.rs`, the plan's own half of it: `finish` for the
`BTreeSet<Question>` collected from every entry's steps; `questions` for the
four kinds and for a renamed table asked about under both names; `ask` for the
loop, for the `continue` that skips a count whose table is not there, for
`Question::Holds` taking NULL as plpgsql's `IF` does, and for `.ok()` leaving an
unanswered question out of the map; `one` for the read-only transaction and its
two `LOCAL` timeouts, quoted above entire; `exists_sql` and `schemas` for the
catalog questions and for the `search_path` a name without a schema is found
under; `take_steps` for the answers turned into changes or into statements;
`without_copy`, `Reader::statements` and `Reader::chunk` for the three shapes
counted rather than read. The tests in the same file:
`a_question_holds_no_lock`, quoted entire; `conditions_hold_and_rows_are_counted`
for every count's exact SQL and for the offline case where every condition holds
and no row is counted; `a_do_blocks_if_takes_its_branch`;
`a_case_in_an_if_is_the_cases`; `a_do_not_read_is_said`;
`unreadable_text_and_do_forms` for the unread count;
`a_search_path_in_any_letters`; `a_truncate_is_its_tables_rows`.

`sge/src/lib.rs`: `plan_md` for the connection opened after the run and handed
to `finish`; the test `plan_asks_the_database`, whose fixture `src/` here
follows and whose assertions are quoted above, including the fourteen strings
that must not appear and the `pg_read_all_data` role that makes the same plan;
`tests::Pg` for the throwaway server, its `initdb` search and its silent skip.

`sge/locales/digest.yml`, `digest.counts`, for the caveat line's wording in the
tool's own words, in all six languages. `sge/release-notes/2.5.1.md` for the
`COPY ... FROM STDIN` defect. `sge/.github/workflows/coverage.yml` for the
`cargo llvm-cov` run with the PostgreSQL server installed, on every push and
pull request, which is the run that makes these two tests **tested** rather than
skipped; `sge/tests/README.md` is cited by it for how the integration tests
start their own server.

Chapter 2.10 for the argument. `ex/p2/10-plan-text/` for the other artifact of
the same run, `ex/p2/10-plan-page/` for the page these answers are rendered
into, `ex/p2/07-five-rules/` for the `clean` gate `sge.cfg` here writes out in
full, and `ex/p2/10-cluster-plan/` for why the counts are left out of a
node-by-node comparison.
