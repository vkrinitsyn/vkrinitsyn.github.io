---
published: false
---

# 4.21 Measured model quality, and the guardrail - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **What 101 checks assert, and what they cannot**
   Settles the check taxonomy before any number is quoted: 4 checks on the
   model service, 10 on the cluster, 87 on the questions (29 per node x 3
   nodes); an answered question is three checks (the engine the node reports,
   a page of yt_llm_query rows, the rows of yt_llm()), a df answer a fourth
   (plan and script), a refusal exactly one (the refusal text and its reason).
   So 101/0 asserts that routing, checking and paging are right on every node
   - not that the model is good. Source: yt-cluster-lite/tests/llm/results.md
   §Results, yt-cluster-lite/tests/llm/README.md §The questions; the
   counter-statement is yt-cluster/llm/agent.md §Model quality, "one sample,
   not a benchmark".

2. **Grade values, not text**
   Rows are compared with a hand-written query as sets of values, because the
   model names columns as it likes: the same ClickHouse column came back as
   total_duration_ms, total_view_duration and total_view_duration_ms on
   different nodes and runs, with identical values. A suite that compared SQL
   text or column names would have failed on correct answers. Source:
   yt-cluster-lite/tests/llm/results.md §Results (the C2 note), report.md §Lessons.

3. **Ten questions chosen for four outcomes**
   The question set is not a coverage of engines but of outcomes: PostgreSQL
   (S1, S2), DataFusion over partitions (D1 one table/4 partitions, D2 two
   tables/5 partitions), ClickHouse over three shards (C1, C2), the ClickHouse
   fallback for a table not whole here with the "not whole on this node" note
   (R1), ClickHouse's own same-named table answering a ring-hash shard (R3),
   and two required refusals (R2, R4). Two of ten correct answers are
   refusals. Source: yt-cluster-lite/tests/llm/README.md §The questions, results.md
   question table, report.md §The questions.

4. **The suite's first two failures were the suite's own**
   The 13:51 run (0.16.6, ring-hash only, yt1) was 37 PASS / 2 FAIL and both
   failures were the test's: R1 expected a "not whole" note that ring-hash
   tables never produce, and R2 asked "clicks per page", which shop.web_events
   answers too, so the model took the other honest reading. The fix was to the
   questions and the fixtures, not the code - and the rule it yields is that
   an ambiguous question must have exactly one table that answers it. Source:
   yt-cluster-lite/tests/llm/results.md §The three runs of the day, report.md §What
   the test found.

5. **The bug it found: a fallback that had never run**
   At 14:23 (0.16.6, both shard kinds, three nodes) 89 PASS / 3 FAIL: R1
   failed on every node with "asked again for ch, the model's statement still
   reads tables ch does not have", although ClickHouse had shop.web_events and
   the statement was right. Cause in ytserv/src/llm.rs route(): the node
   re-checked a statement it had itself written for ClickHouse with
   route::decide(), which looks names up in the PostgreSQL lists first, where
   the pinned shard shadows ClickHouse's table of the same name. Fix
   route::decide_written, a unit test in route.rs, ytserv's 232 tests pass,
   shipped as yt-cluster 0.16.7. Source: yt-cluster-lite/tests/llm/results.md §The
   bug this test found, yt-cluster/llm/llm2.md §9.1 ("That fallback never ran
   until ytserv 0.19.7"). The general lesson - designed, reviewed and
   documented is not covered - is report.md §Lessons, "Every path needs a
   case".

6. **Model quality, measured model by model - and the seconds each one costs**
   The only per-model measurement that exists: on the model host, 2026-09-29,
   one call each over mutual TLS, all three models on the CPU at -ngl 0 (4-6
   tokens/s writing, 80-170 reading) - Qwen3-4B route named the right tables
   3/3 but the right target only 2/3 (it put shop.customers on ch);
   XiYanSQL-QwenCoder-7B wrote v1's statement correctly in 12.5 s;
   Qwen2.5-Coder-7B wrote the right ClickHouse statement but as 180 tokens of
   prose in 68.0 s, against 14.1 s when forced into {"sql": ...}. Repeatable
   as lab/test-models.py: 10 PASS, 0 FAIL. End to end a question costs 9-19 s
   and a further page of its rows 0.1-0.4 s, because the statement is kept and
   the model is not asked again. Without a ch model XiYanSQL named a
   ClickHouse table wrong twice and the node refused both statements. Source:
   yt-cluster/llm/llm2.md §2.5 and §2.4, yt-cluster-lite/tests/llm/results.md
   (timings), agent.md §Configuration notes (LLM_NGL).

7. **The same question does not give the same statement**
   Nondeterminism is priced rather than denied: asked the same question three
   times, the model wrote a different statement the third time (sandbox,
   2026-09-29); the 4B router's pick between default.etcd_events and
   public.bench_analytics flipped between identical calls in 2 of 6 test runs
   and never in 20 direct probes; before the prompt's last line asked for the
   JSON outright, 3 of about 40 route answers were whitespace to max_tokens.
   The countermeasures are a llama-server-enforced JSON schema (enum of the
   lists' names, at most 8, max_tokens 128) and a kept answer for
   llm_cache_sec keyed on (db, role, search_path, question, cache version),
   invalidated when a table joins or leaves a list. Source:
   yt-cluster/llm/llm2.md §9.1, §2.4, §2.3.

8. **The guardrail that ships is a statement check, engine by engine**
   What is built and exercised by the suite, before a row is read: PostgreSQL
   plans the statement as the caller, read-only, reading nothing (plus
   llm_check_select in ytpgc: exactly one SELECT, no FOR UPDATE, no writing
   WITH); ClickHouse gets EXPLAIN AST whose root must be one
   SelectWithUnionQuery, then runs with readonly=1 as a user with SELECT
   grants only; DataFusion plans over empty tables before a byte is copied,
   the model's SQL goes into a fixed script template so the model never writes
   code that runs, and the COPY runs as the caller in one REPEATABLE READ
   snapshot. One retry with the engine's error, then a refusal naming both
   statements. Cancel reaches the model, the ClickHouse read and the python
   subprocess. Source: yt-cluster-lite/tests/llm/report.md §How a node answers a
   question step 5, yt-cluster/llm/llm2.md §3.4, §3.5, §9.1, agent.md §"Checks
   on the generated statement".

9. **No row leaves the database in a prompt - and nothing checks that**
   The prompt is catalog only: the tables on the caller's search_path that its
   role may read, their columns with types, primary keys and comments, the
   foreign keys, table comments as [Reference information] - no sample values,
   and never an extension table (yt_config holds module K). The prompt
   measures ~330 tokens without sample values against ~630 with. This is the
   strongest privacy claim the subsystem makes and it is asserted, not tested:
   the suite's 4 model-service checks are three /health calls and one
   connection refused without a client certificate. Source:
   yt-cluster/llm/agent.md §In the database: yt_llm() step 1 and §Test status;
   yt-cluster-lite/tests/llm/results.md §Results (the model-service row).

10. **A refusal is the contract: never a partial number**
    Decision 4 of 2026-09-28: when the chosen target cannot answer exactly the
    node falls back to one that can and says so in notes; when none can it
    refuses, naming the tables and the reason. The two refusal texts are
    quoted in full - R2 names llm/llm2.md P4 and P5 as not built, R4 names
    df-todo.md §0.3 - so the refusal is both the tested behaviour and the
    published reason for it. A refused question is checked exactly as strictly
    as an answered one, and a partial number would have been the real failure.
    Source: yt-cluster/llm/llm2.md §2.2 and §6 decision 4,
    yt-cluster-lite/tests/llm/results.md R2/R4, report.md §Lessons ("A refusal is a
    correct answer").

11. **Two kinds of shard, two different refusals**
    The suite's finding about placement, not about models: a pinned shard
    (shard=owner; outer=pin) is on the df list marked "sharded", answered from
    ClickHouse when ClickHouse has the whole table with the reason in the
    answer (R1), refused naming P4/P5 when it does not (R2); a ring-hash shard
    (shard=id; outer=reject) is on no list at all because its owners follow
    the live ring and no stable slice predicate exists, so ClickHouse's
    same-named table answers as a table of its own (R3) and a question needing
    the PostgreSQL one is refused (R4). R4 leans on the model more than any
    other question, because the table is on no list the model sees and the
    name it writes is a guess the node then refuses. Source:
    yt-cluster-lite/tests/llm/results.md §What the runs showed about shards,
    README.md §What up.sh configures, yt-cluster/df-todo.md §0.3, llm2.md
    §4.6.

12. **The guardrail in the title is Design**
    The access-control guardrail for the LLM paths is one paragraph of design
    and nothing else: the model's statement should run as the asking subject,
    with the same labac predicate added to what it reads and its tables
    limited to the ones that subject reaches. signon's README states it and
    says "Described here, built later"; arch1_22.md - a document whose own
    second line is "Design only, nothing implemented yet" - carries it as a
    decision line and as "[done, described] The LLM guardrail (point 4) ...
    built later". There is no schema, no test and no date. What ships today
    instead is the caller's own role and search_path on the PostgreSQL and
    DataFusion paths and a single read-only ClickHouse user shared by every
    asker. Source: signon/README.md §Architecture point 4,
    yt-cluster/arch1_22.md (header; decisions list; §point 4 answer), agent.md
    (ClickHouse llm_ro grant).

13. **In the nightly: 101 of 101, 8.6 % of the lines, and the night it was
    red**
    The suite is not a one-off report: it is a named nightly suite that has
    recorded 101 passed / 0 failed in 8-11 minutes across 85 logged runs, and
    it alone ran 8.6 % of the Rust workspace's 102 233 measured lines.
    probe.sh asks each model for a one-token completion first and exits 77 so
    that an unreachable model service is reported as skipped rather than
    failed - and on 2026-11-29 the suite was nonetheless logged as 0 passed /
    1 failed in 34 minutes, then rerun green at 101/0 the same day, which is
    the honest limit of that rule. Source:
    yt-cluster-lite/tests/nightly/results.yaml (85 llm rows, run 20261129-062042
    and its rerun 20261129-124450), nightly/coverage.yaml (suites list, by.llm
    8.6, lines 102233/89.5), llm/README.md §Run it (probe, exit 77).

14. **Where the argument fails**
    Concedes, in order: ten hand-chosen aggregate questions over deterministic
    fixtures are not an accuracy benchmark, and agent.md's own sample shows
    both a GPU and a CPU answer wrong on the same question (a reserved word as
    an alias, a column that does not exist, order lines counted instead of
    orders); the suite measures no false-refusal rate and no case of a check
    wrongly accepting a statement; the "no row in the prompt" claim is
    asserted and unchecked; no adversarial input is tested at all, so a
    crafted table comment or question is outside the evidence; the kept-answer
    cache is keyed on role but no test asks whether one role can be served
    another's kept answer; and the title's guardrail is a sentence. Source:
    yt-cluster/llm/agent.md §Model quality, and the absence of the
    corresponding cases in yt-cluster-lite/tests/llm/README.md and results.md.

15. **What follows**
    Closes Part 4 and hands over: the model path is the first subsystem in
    this part whose correctness depends on something the cluster does not
    control, and the access control it is waiting for is Part 3's subject -
    the subject, the labac predicate and ytproxy's rewrite of chapters 3.09 to
    3.11, which is where this chapter's one unbuilt guardrail is actually
    specified; P4 and P5, the refusals' stated causes, wait on the placement
    and ring-epoch work of chapter 4.12 and df-todo.md §0.7. Source: PLAN.md
    §4 Part 3 (ch. 09-11, 14), yt-cluster/df-todo.md §0.7, llm2.md §5.

## What no source provides

- No accuracy benchmark exists. Ten hand-written questions, all single-table
  or two-table GROUP BY aggregates over deterministic fixtures, measured on a
  question set the fixtures were built for. No error rate, no held-out
  questions, no standard text-to-SQL score, nothing on joins of three or more
  tables, window functions, dates, NULL handling or subqueries.
- No false-refusal measurement. Every refusal in the suite is a refusal the
  test wanted. There is no case of a question that should have been answered
  and was refused, and no measurement of how often a correct statement is
  rejected by an engine's check and retried into a refusal.
- No negative test of the statement checks. The checks (one SELECT, EXPLAIN
  AST root, plan over empty tables, readonly=1) are never exercised with a
  statement that should fail them: no DDL, no INSERT, no SYSTEM, no table
  function, no FOR UPDATE, no writing CTE appears in any run.
- No test of the privacy claim. agent.md states no row and no extension table
  ever reaches a prompt; nothing inspects a prompt to confirm it. The 4
  model-service checks are three /health calls and one certificate refusal.
- No adversarial testing of any kind. Nothing on a question or a table comment
  crafted to steer the model toward tables the asker should not read, and no
  threat model for a path where untrusted text becomes SQL.
- No multi-tenant test of the kept answer. llm2.md says the cache key includes
  db, role and search_path, but no run asks whether a second role gets the
  first role's kept statement or rows.
- No measurement of cross-node statement agreement in the docker suite.
  agent.md records that all three lab nodes built the same prompt and got the
  same statement; the docker suite compares values per node, not statements,
  so the claim is not re-established on the configuration the book cites.
- No cost accounting per question beyond latency and tokens/s: nothing on
  prompt and completion token counts per target, on RAM per loaded instance
  across three models (only ~5.5 GB for one 7B Q5), or on what the model box
  costs to keep answering.
- The guardrail has no design artifact to document: one paragraph in
  signon/README.md, no schema, no interface, no test, no date, and nothing on
  how a labac predicate would compose with a ClickHouse statement a different
  engine parses or with a generated DataFusion script.
- No figures or illustrations exist for any of this in the sources; the
  routing diagram in report.md is ASCII art of the docker topology, not of the
  decision path.

## In the contract, in no source read

- The thesis's phrase "the refusals that are still Design" is not what the
  sources show, and the chapter cannot deliver it as written. The refusals
  (R2, R4) are shipped, exercised and nightly-green; what is not built are the
  capabilities they stand in for (llm2.md P4 df on another holder, P5 sharded
  tables via Ballista, the RING_HASH ring epoch), and what is Design is the
  access-control guardrail in signon/README.md. Three different statuses are
  being collapsed into one word. Recommend the contract be corrected to
  something like "what the suite actually asserts, which refusals are shipped
  behaviour standing in for unbuilt capability, and the one guardrail that is
  a paragraph of design".
- arch1_22.md, named as one of the chapter's two main sources, contains two
  lines about the LLM: a decision line and "[done, described] The LLM
  guardrail (point 4): described in signon's README architecture section now,
  built later." The guardrail's substance is in signon/README.md §Architecture
  point 4, which the plan does not name for this chapter. The plan's source
  list needs that file added, or the chapter has no source for half its title.
- Nothing supports a claim about model quality in general. agent.md's §Model
  quality says in as many words that its sample is not a benchmark, and the
  only per-model figures are single calls made on one day (llm2.md §2.5). Any
  sentence of the form "the models are good enough for X" would be invented.
- Nothing supports a schedule, an owner or a priority for building the
  guardrail; "built later" is all there is.
- Nothing supports a claim that the suite tests security, authorization or
  data isolation. It tests routing, grading, refusal reasons, cancels, and the
  model service's mutual TLS.

## On the sources

Read in full: yt-cluster-lite/tests/llm/results.md (9.7 K, the plan's named
source), yt-cluster-lite/tests/llm/report.md (13.4 K),
yt-cluster-lite/tests/llm/README.md (10.2 K). Read the LLM-relevant parts of
yt-cluster/arch1_22.md (37.4 K, the plan's second named source) - it yields
exactly two lines on this subject, quoted in the unsupported list. Read
yt-cluster/llm/llm2.md (40.9 K: §0, §2.2-2.5, §3.4-3.5, §4.6, §5, §6, §7, §8,
§9-9.3) and yt-cluster/llm/agent.md (35.1 K: §In the database: yt_llm(),
§Configuration notes, §Pitfalls, §Test status, §Model quality) - these are
chapter 20's named sources, used here because the measurements, the status
marks P1-P5 and the statement checks live there and nowhere else. Read
signon/README.md §Architecture (the guardrail paragraph; the file is 42 K, the
rest is Part 3's) and yt-cluster/df-todo.md §0.3, §0.7. Read
yt-cluster-lite/tests/nightly/results.yaml (all 85 llm rows; the single fail is run
20261129-062042 and its green rerun 20261129-124450) and nightly/coverage.yaml
(run 20261128-040032, suites list, by.llm 8.6, lines 102 233 / 89.5 %). Not
read, not needed: the raw run logs under yt-cluster-lite/tests/llm/results/ (three
logs, 5.5-16.2 K; results.md says the committed record is itself the detailed
one and the raw output \"is not committed\" - three files are in fact
present), lab/test-yt-llm.sh (54 K of shell) and lab/test-models.py (15 K).
Orientation: read cap/p1/16-consistency-as-configuration.md (29.9 K) for
section shape and the concessive register of \"Where the argument fails\",
cap/p4/01-the-glue-moved-into-the-database.md (15.8 K) for the
published-contract pattern this part uses, cap/p4/00-part.md, cap/p4/21-*.md
and 21_status.md, and yt/pillars.md (pillar 15 is the LLM pillar; it claims
natural language to SQL \"available today\" and one model box on the side,
both of which the sources support, and claims no more than that). No named
source was missing.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Что утверждают 101 проверка - и чего они не утверждают
2. Сверять значения, а не текст
3. Десять вопросов на четыре исхода
4. Первые два провала были провалами самого теста
5. Найденная ошибка: запасной путь, который ни разу не выполнялся
6. Качество моделей, измеренное по каждой, и секунды, которых она стоит
7. Один и тот же вопрос даёт разные запросы
8. Готовый предохранитель - это проверка запроса, своя у каждого движка
9. Ни одна строка не уходит в промпт - и это никем не проверяется
10. Отказ - это и есть контракт: никогда частичного числа
11. Два вида шардирования - два разных отказа
12. Предохранитель из заголовка - пока только проект
13. В ночной сборке: 101 из 101, 8,6 % строк и ночь, когда тест был красным
14. Где аргумент не работает
15. Что дальше
