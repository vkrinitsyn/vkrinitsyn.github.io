-- 04-budget/budget.sql - a target in, minutes out, and what a retry spends.
--
-- Illustrative: pure arithmetic, runs on any PostgreSQL. Not run for the book.
--
--   psql -f budget.sql
--   psql -v target=99.99 -v write_ms=18.257 -v rps=500 -f budget.sql
--
-- write_ms defaults to the most expensive configuration chapter 02 measured,
-- because that is the honest worst case to plan a retry against.

\set ON_ERROR_STOP on
\if :{?target}   \else \set target 99.99   \endif
\if :{?write_ms} \else \set write_ms 18.257 \endif
\if :{?rps}      \else \set rps 100         \endif

\echo '=== 1. the budget: a target, in minutes ==='
-- 43,200 minutes in a thirty-day month. The chapter's own arithmetic.

WITH t(target) AS (
  VALUES (99.0), (99.9), (99.95), (99.99), (99.999), (:'target'::numeric)
)
SELECT DISTINCT
       target AS target_pct,
       round(43200 * (100 - target) / 100, 2)        AS minutes_per_month,
       round(10080 * (100 - target) / 100, 2)        AS minutes_per_week,
       round(1440  * (100 - target) / 100, 2)        AS minutes_per_day,
       round(86400 * (100 - target) / 100, 1)        AS seconds_per_day
  FROM t
 ORDER BY target_pct;

\echo ''
\echo '=== 2. what one extra wait costs, at your rate ==='
-- A retry is not free; it is cheap. The user waited twice, the budget paid
-- once, and this is the size of that payment.

WITH p AS (SELECT :'write_ms'::numeric AS w, :'rps'::numeric AS r),
     f(label, failure_rate) AS (
        VALUES ('1 in 1,000,000', 0.000001),
               ('1 in 100,000',   0.00001),
               ('1 in 10,000',    0.0001),
               ('1 in 1,000',     0.001),
               ('1 in 100',       0.01))
SELECT f.label                                       AS failures,
       round(p.r * f.failure_rate, 4)                AS retries_per_second,
       round(p.r * f.failure_rate * p.w / 1000, 4)   AS extra_seconds_per_second,
       round(p.r * f.failure_rate * p.w * 2592000 / 1000 / 60, 2)
                                                     AS extra_minutes_per_month
  FROM p, f
 ORDER BY f.failure_rate;

\echo ''
\echo '=== 3. how many extra waits the budget absorbs ==='
-- At the target, with this write latency: the number of retries whose added
-- wait fits inside the month's allowance.

WITH p AS (SELECT :'target'::numeric AS t, :'write_ms'::numeric AS w)
SELECT t                                             AS target_pct,
       round(43200 * (100 - t) / 100, 2)             AS budget_minutes,
       w                                             AS write_ms,
       floor(43200 * (100 - t) / 100 * 60 * 1000 / w) AS retries_that_fit,
       round(43200 * (100 - t) / 100 * 60 * 1000 / w / 2592000, 2)
                                                     AS retries_per_second_that_fit
  FROM p;

\echo ''
\echo '=== 4. the failure this does not price ==='
SELECT 'A lost acknowledged write has no rate the business can measure, so it'
       ' appears in none of the columns above. Chapter 04 treats it as'
       ' disqualifying rather than tunable for exactly that reason.' AS note;
