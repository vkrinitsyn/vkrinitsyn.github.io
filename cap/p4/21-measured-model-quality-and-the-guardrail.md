---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "21"
order: 421
title: "Measured model quality, and the guardrail"
permalink: /cap/4/21-measured-model-quality-and-the-guardrail/
---

# 21. Measured model quality, and the guardrail

> One public suite of ten questions measures the language-model path of
> chapter 20, and it is green: 101 checks, 101 passed, on three nodes, in
> the nightly. This chapter says what those checks assert and what they cannot:
> they show that each question reaches the right engine, returns the rows a
> hand-written query returns and is refused with the right reason where no
> engine here answers it exactly. They do not show that the models are good
> at SQL in general. The chapter then separates three things that are easy
> to run together: the statement checks and refusals, which ship and are
> exercised; the capabilities the refusals stand in for, which are not
> built; and the subject-level guardrail in the title, which is design. The
> reader should finish able to read a green run for what it proves, and to
> say which protection on this path exists today.

## What 101 checks assert, and what they cannot

The suite `llm` in `yt-cluster-lite/tests` is the only measurement of
`yt_llm()` that has a run log behind it. Its 101 checks split three ways.

| part | checks | what each one asserts |
|---|---|---|
| the model service | 4 | `/health` of the three models answers through the mutual-TLS proxy; a connection without a client certificate is refused |
| the cluster | 10 | all three nodes name one leader; each has the cluster id and has written its ClickHouse cluster file; each ClickHouse node sees three shards |
| the questions | 87 | ten questions on each of three nodes, 29 checks per node |

An answered question is three checks: the engine the node reports, the
rows of one page of `yt_llm_query`, and the rows of `yt_llm()`. A
DataFusion answer has a fourth, its plan and script, and so does the
ClickHouse fallback, its note. A refused question is one check. Eight
answered questions, three of them with a fourth check, and two refusals make
the 29.

A green 101 therefore says this: on every node, every question went to the
engine it should, came back with the rows of a query written by hand, and
every refusal carried its reason. That is a claim about routing, checking
and paging over one fixed question set. It is not a claim about model
quality in general, and the project's own notes on the model service call
their sample answer exactly that: a sample, not a benchmark. **Tested**:
nightly run
`20261204-133615`, suite `llm`, 101 passed, 0 failed; run
`20261204-050027`, the same.

## Grade values, not text

The suite grades an answer by its values. Each row becomes the sorted list
of its values, the answer becomes the sorted list of those rows, and the
result is compared with the same form of a hand-written query, PostgreSQL's
or ClickHouse's. Column names, column order and row order do not count.

The reason is in the logs. Across the two runs, C2 - total view duration per
device - was asked six times, once per node per run. The statement was the
same each time except for the alias of the sum: `total_view_duration` three
times, `total_view_duration_ms` twice and `total_duration_ms` once. The
values were identical and all six passed. A suite that compared SQL text or
column names would have failed at least three of the six correct answers,
whichever alias it expected. **Tested** -
the six `C2.type` and `C2.data` lines of the two runs.

The same rule has a limit worth stating. Because the values inside a row are
sorted before they are compared, the grader does not check which column a
value sits in. For the suite's answers, a text key and a count or a sum, that
costs little; for answers with several numeric columns it would hide a swap.
**Derived** from `data/grade.sql`.

## Ten questions chosen for four outcomes

The questions cover outcomes, not engines one by one.

| outcome | questions | what it exercises |
|---|---|---|
| answered by this node's PostgreSQL | S1, S2 (a join) | the `sql` list, the planning check as the caller |
| answered by DataFusion | D1 (one table), D2 (a join of two) | the `df` list, the partition plan, the copy |
| answered by ClickHouse | C1, C2, R1, R3 | `Distributed` tables over three shards; the fallback for a pinned shard (R1); ClickHouse's own table where a ring-hash shard is off every list (R3) |
| refused | R2, R4 | a pinned shard and a ring-hash shard that ClickHouse does not have |

Two of the ten correct answers are refusals. Every question is an aggregate
with `GROUP BY` over one table or two. The data is deterministic, so every
node computes the same rows, and it is small: 50 customers, 400 orders, 20
products, 997 order lines on every node; 900 web events, 600 clicks, 600
sessions and 300 refunds split a third per node; 30 000 page views in
ClickHouse. **Tested** - the setup lines and the questions of run
`20261204-133615`.

## One table per question

A question in this suite is worded so that exactly one table answers it.
The public report puts the reason plainly: an ambiguous question gets a
reasonable, different answer. R2 shows the wording. The shop records clicks
in two places: `shop.web_events` has click events per page, and
`shop.clicks` has one row per click with the button. A question about clicks
per page has two honest readings, and a model that takes the other one has
answered correctly by any fair standard while the test fails it. R2 asks how
many times each button was clicked, which only `shop.clicks` can answer, so
its refusal is the refusal it is meant to test.

The rule is a property of a test set, not of the node: it makes a failure
mean something. It also means the suite never asks the questions real users
ask most, the vague ones. **Derived** - `data/pg.sql` (the two tables and
their comments), `test.sh` (the wording), the lessons of `report.md`.

R4 is the one question that breaks the rule on purpose. The refunds table is
a ring-hash shard, so it is on no list the model sees, and the name the
model writes is its own guess. In all six asks of the two runs the refusal
named `shop.refunds`, so the guess was the same each time. **Tested**, same
runs.

## Every path needs a case

The report's lessons include a rule the chapter can test the suite against:
every path needs a case. A path that is designed, reviewed and documented is
not covered until a question takes it.

R1 is the case for the fallback with the most moving parts. The table is a
pinned shard, on the `df` list as sharded; ClickHouse has all of it. The
node has the ClickHouse model write the statement again, and then looks the
written statement's tables up among ClickHouse's own tables, including the
one the PostgreSQL shard shadows, so that it runs on ClickHouse rather than
being read as the slice. The suite checks the engine, the rows and the note
on every node; two unit tests check the lookup itself, and they passed in
the unit suite of run `20261204-133615`. **Tested**.

Held to its own rule, the suite has paths without a case:

| path | covered by |
|---|---|
| refusal of a ClickHouse table joined with a PostgreSQL table ClickHouse does not have (`YT-E1405`) | no question |
| the one-engine path, with no `df` and no `ch` list | no question: the suite always configures both |
| the single retry after a failed check | not visible: the log shows the final statement only |
| the copy limit `llm_df_max_bytes` | no question |
| a cancel at any stage | no question; lab scripts outside the nightly |
| a caller other than the bootstrap role | no question: the suite asks as `postgres` |

**Derived** from `test.sh`, `lib.sh` and `up.sh`.

## Model quality: what is measured per model, and the seconds per target

No run log the book can cite compares the models. The design note of the
multi-engine path records single calls to each of the three models on one
day, without a log, and the book prints none of its figures. What the
evidence supports about a model is only what the suite shows: with the
three models of chapter 20, the eight answered questions came back right on
every node in both runs, 48 asks out of 48, and the two refused questions
were refused, 12 out of 12. That is a pass rate on ten questions this suite
was built around, and nothing beyond them.

What the suite does measure is time. The figure for a question is the time
of `yt_llm_query` asked for the statement, until the statement or the
refusal comes back: the calls to the models and the node's checks. By
target, over both runs:

| target | questions | seconds, six asks each |
|---|---|---|
| PostgreSQL | S1, S2 | 9.2 to 15.8 |
| DataFusion | D1, D2 | 10.4 to 17.8 |
| ClickHouse | C1, C2, R1, R3 | 12.1 to 17.0 |
| refused | R2, R4 | 8.1 to 11.8 |

The conditions: three docker nodes with PostgreSQL 18, ClickHouse 26.9 over
three shards, the three models on one separate host, all on the CPU, one
question at a time, on the data sizes of the section above. D1 ran over 8
partitions and D2 over 9, `shop.order_items` read as one because it has no
single integer key.
**Tested** - the `type` and `refused` lines of runs `20261204-133615` and
`20261204-050027`. A page of rows afterwards costs a fraction of a second,
as chapter 20 gave, because the kept statement asks no model.

So the cost of a question is the model's, and it is the same order on every
target. No source measures concurrent questions, a larger catalog, or a
model box with a GPU in this configuration.

## The same question does not always give the same statement

The model is sampled, and the logs show what that does here. In the two
runs, each of the eight answered questions was asked six times. Seven of
them produced exactly the same statement text in all six asks; C2 produced
three aliases for one sum. Every value matched every time. **Tested**, same
runs. In this suite, then, the variation was in a name and never in a
value, and that is all the logs establish: six asks per question do not
bound how often a different statement would appear.

Chapter 20 gave the countermeasures, and they are shipped: the route answer
is held to a JSON schema whose items are the lists' table names, and every
answer of the multi-engine path is kept for `llm_cache_sec`, so the rows a
caller pages through come from the statement the caller was shown. The key
of a kept answer holds the question, the database, the role, the schemas of
`search_path` and the configuration generation, and a unit test checks that
another role, database, schema list or question makes another key.
**Tested** at unit level, run `20261204-133615`.

The design note also records the route model choosing differently between
two similar tables on identical calls, on a lab question set outside the
suite. **Asserted**: no run log the book can cite carries it.

## The guardrail that ships is a statement check, engine by engine

Chapter 20 listed the checks: PostgreSQL plans the statement as the caller,
read-only; ClickHouse's `EXPLAIN AST` must have one `SelectWithUnionQuery`
at the root and no table function; DataFusion plans over empty tables before
a byte is copied; the extension parses a `sql` or `df` statement as exactly
one `SELECT`. One retry with the engine's error, then a refusal. This
section is about what the evidence covers.

| check | evidence |
|---|---|
| a correct statement passes each engine's check | **tested** end to end: every answered question in both runs |
| planning runs in a read-only transaction under the caller's role and schemas | **tested** at unit level, against a fake server |
| ClickHouse's AST is read: a read, a table function, an insert | **tested** at unit level: the parse; the refusal on top of it is code |
| a statement that is not a read is refused, and shown | **tested** at unit level: a `DELETE` is refused with itself in the message |
| a statement that should fail a check, end to end | no case in the suite |

The positive path is covered on every night. The negative path is covered
only below the database: no question in the suite makes a model write
something an engine's check must refuse, and the suite's caller is the
bootstrap role, so the caller's-role check is exercised end to end only
where it changes nothing. **Tested** and **derived** as marked; the unit
results are run `20261204-133615`.

## No row leaves the database in a prompt - and the suite does not check it

The claim is structural. The table description the node builds for a prompt
carries a name, its list, its placement, a comment, an engine note and, per
column, a name, a type, a key flag and a comment. It has no field for a
value, so a prompt built from it cannot carry a row. The PostgreSQL side is
read from the catalog and the ClickHouse side from `system.tables` and
`system.columns`.
**Shipped**, and **derived** from the code: no test inspects a prompt.

The suite's four model-service checks are three `/health` calls and one
refused connection. The prompt unit tests build their prompts from table
descriptions handed to them, so they show the shape of a prompt, not what
the catalog query reads. The claim stands on the code alone.

What does travel is metadata, and it travels as written: table names, column
names and types, and comments. A comment is free text that whoever owns the
table wrote. Chapter 20 placed the model host on the operator's own box for
that reason.

## A refusal is the contract: never a partial number

Chapter 20 stated the rule and quoted the two refusals. The suite holds the
node to it in both directions. A refused question passes only when the error
carries the expected reason; if the node answers instead, the check fails as
answered, so a number computed from one node's slice would be a failure even
if it looked plausible. An answered question that the node refused fails at
its engine check, and its rows are not read.

In the two runs none of the 48 answered asks was refused and none of the 12
refused asks was answered. **Tested**. The report states the consequence
for grading: a refusal is a correct answer, and a partial number would have
been the real failure. Beyond the ten questions there is no rate of wrong
refusals, because the suite has no question that should be answered but
might be refused.

## Two kinds of shard, two different refusals

The four shard questions are the suite's finding about placement rather
than about models. The suite configures `shop.web_events` and `shop.clicks`
as pinned shards (`shard=owner; outer=pin`) and `shop.sessions` and
`shop.refunds` as ring-hash shards (`shard=id; outer=reject`), each node
holding a third, and gives ClickHouse all of `shop.web_events` and
`shop.sessions` and nothing of the other two.

A pinned shard has a computable split, so it is on the `df` list, and the
node answers from ClickHouse when ClickHouse has the whole table (R1) and
refuses when it does not (R2). A ring-hash shard has no stable split while
owners follow the live ring, so it is on no list; ClickHouse's table of the
same name answers as a table of its own (R3), and a question that needs the
PostgreSQL one is refused (R4). **Tested** on each node, both runs.

The refusals are shipped behaviour. What they stand in for is **not built**:
DataFusion on another holder, DataFusion over the shards of one table, and a
ring version that would give a ring-hash shard a stable split. The refusal
texts name the first two and point to their design reference.

## The guardrail in the title is design

What is built on this path, and protects it today:

- the statement checks above, one per engine, before anything is read;
- a read-only path: every read in a read-only transaction or with
  `readonly=1`, and no write anywhere in the code path;
- refusals by name instead of partial answers;
- the caller's own role and `search_path` on the PostgreSQL and DataFusion
  reads, and `EXECUTE` on `yt_llm_query` granted per role;
- one read-only ClickHouse user, with `SELECT` grants only, shared by every
  caller.

What is not built is the guardrail the title names. The model's statement
running as the asking subject, with the same LABAC predicate added to what
it reads and its tables limited to the ones that subject reaches, is
**design**. It is one point of `signon`'s architecture, described there and
not built; chapter 3.01 states it as part of Part 3's aim and chapter 3.14
places it on the proxy's rewrite. The sources read carry no schema, no
interface and no test for it, and none says how a LABAC predicate would be
added to a statement ClickHouse parses or to a generated DataFusion script.

Until it exists, what a model's statement can read on PostgreSQL is what the
caller's role can read, and on ClickHouse what the shared read-only user can
read. Nothing on the path adds a row filter of its own.

## In the nightly: 101 of 101, 8.5 % of the lines, and what a red entry means

The suite is a named suite of the nightly, not a one-off report. Its record
in `nightly/results.yaml` holds 96 entries, the first on 2026-10-11 and the
latest on 2026-12-05. 95 of them are 101 passed, 0 failed, in 7 to 22
minutes. One is 0 passed, 1 failed, after 34 minutes; the nightly counts a
suite that exits non-zero without a `FAIL` line as one failure, which is
what that entry is, and the rerun of the failed suites the same day recorded
101 passed, 0 failed. A failed suite holds back the publish of that night's
build. **Tested** - the record's entries.

Before anything is built the nightly asks each of the three models for a
one-token completion, for up to 300 s, because a `/health` that answers
does not show that completions are served. A model that never answers makes
the suite exit 77: recorded as skipped, neither passed nor failed, and not
holding back the publish. After a failed run the models are asked again for
up to 60 s, and if they stopped answering the run is skipped too. That rule
keeps an absent model box from reading as a cluster failure; it cannot tell
every outside failure from a failure of the node, and a red entry still
needs its log read. **Shipped** in the test repository - `probe.sh`,
`nightly.sh`.

Coverage puts the suite in proportion. Measured in run `20261205-042014`
over the 103 969 lines of the Rust workspace, `ytserv` and `ytctl`
instrumented, the `llm` suite alone ran 8.5 % of them; the unit tests ran
80.2 % and all end-to-end suites together 35.8 %. **Tested** -
`nightly/coverage.yaml`. The C side in the extension is not in that figure.

## Where the argument fails

**Ten questions are not a benchmark.** Hand-worded aggregates of one or two
tables over deterministic fixtures. Nothing on three-table joins, window
functions, dates, `NULL` handling or subqueries, and no held-out questions.
The project's own sample of a harder question, kept in its notes on the
model service, records wrong answers on both a GPU and a CPU run: a reserved
word as an alias, a column that does not exist, order lines counted instead
of orders. **Asserted**.

**No measured rate of wrong refusals or wrong acceptances.** Every refusal
in the suite is one it wanted, and no statement that should fail a check
reaches an engine end to end.

**The privacy claim is structural, not tested.** The code has no place for a
value in a prompt; no test reads a prompt.

**No adversarial input.** Nothing in the suite or the sources tests a
question or a table comment written to steer the model, and no source holds
a threat model for a path where text becomes SQL. The checks limit what a
statement can do - one read, read-only, the caller's role or the shared
read-only user - and that limit is the only claim the chapter makes for
them.

**The suite asks as the bootstrap role.** The caller's-role checks are
exercised by unit tests, not by a restricted caller end to end.

**Six asks do not price nondeterminism.** The logs show one varying alias in
48 statements; they cannot show how often a different statement, or a
different table, would appear.

**The title's guardrail is design.** The subject-level guardrail is a point
of architecture with no interface and no test. ClickHouse is read by one
shared user.

**One configuration.** One model box, CPU only, one question at a time,
three nodes. Every number in this chapter holds for that and no other.

## What follows

This chapter closes Part 4. The language-model path is the one subsystem of
the part whose correctness depends on something the cluster does not
control, and the chapter has kept its claims to what the cluster does
control: where a statement runs, what it may read and when it refuses. The
access control the path waits for is Part 3's subject - LABAC defined in
chapter 3.09, roles mapped to attributes in 3.10, row-level security in
3.11, and the proxy's rewrite in 3.14, where the model is designed to be one
more client. DataFusion against a declared topology, which the refusals
stand in for where a table is not whole, is chapter 12's subject. Part 5
turns to the cluster's face.

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Public, quotable with attribution:

- `yt-cluster-lite/tests` (PolyForm Noncommercial): nightly run
  `20261204-133615`, `llm.log` (101 passed, 0 failed; the questions S1 to
  R4 on three nodes, the timings, the plans) and `unit.log` (the `llm::`
  tests); nightly run `20261204-050027`, `llm.log` (101 passed, 0 failed);
  `nightly/results.yaml` (the 96 `llm` entries);
  `nightly/coverage.yaml` (run `20261205-042014`); `nightly/nightly.sh`
  (skip, rerun probe, publish gate).
- `yt-cluster-lite/tests/llm`: `README.md`, `report.md` (its lessons),
  `results.md`, `test.sh`, `probe.sh`, `lib.sh`, `up.sh`,
  `data/grade.sql`, `data/pg.sql`, `data/ch.sql`.

Internal, read for mechanism and not reproduced: the node's language-model
module and its unit tests (the table description, the ClickHouse check, the
kept-answer key); the model service's notes and the design note of the
multi-engine path; `signon`'s architecture section, point 4.

Earlier chapters this one refers to: 3.01, 3.09, 3.10, 3.11, 3.14, 4.12,
4.20.

<!-- nav -->
*[&larr; 4.20 LLM as glue](20-llm-as-glue.md) &middot; [up: Part 4](00-part.md) &middot; [Part 5 &rarr;](../p5/00-part.md)*
<!-- /nav -->
