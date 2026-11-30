-- 09-duplicate-account/find-them.sql - how many are there already?
--
-- Illustrative. The question that comes before the merge, and the one the
-- chapter's §Who tells you is about: nobody reports this, so somebody has to
-- ask.
--
-- Point it at a real schema. It is read-only.
--
-- Run: psql -v tbl=account -v col=email -f find-them.sql

\set ON_ERROR_STOP on
\if :{?tbl} \else \set tbl account \endif
\if :{?col} \else \set col email  \endif

\echo '=== duplicates, and the history attached to each ==='

-- The count is the headline. The DISTRIBUTION is what decides whether this is
-- a morning's work or a project: fifty addresses with two accounts each is a
-- script, and one address with nine is an incident.
select
    lower(:col)                as value,
    count(*)                   as accounts,
    min(id)                    as lowest_id,
    max(id)                    as highest_id,
    max(created) - min(created) as created_apart
  from :tbl
 group by lower(:col)
having count(*) > 1
 order by count(*) desc, lower(:col);

\echo ''
\echo '=== the shape of the problem, in one row ==='

with dup as (
    select lower(:col) as value, count(*) as n
      from :tbl group by lower(:col) having count(*) > 1
)
select
    count(*)                              as duplicated_values,
    coalesce(sum(n), 0)                   as accounts_involved,
    coalesce(sum(n) - count(*), 0)        as accounts_to_remove,
    coalesce(max(n), 0)                   as worst_case
  from dup;

\echo ''
\echo '=== and the one that says how it happened ==='

-- Duplicates created within seconds of each other are the check-then-act
-- race of ../07-the-window/. Duplicates created months apart are a different
-- problem: a sign-up flow that does not look, or an import.
with dup as (
    select lower(:col) as value,
           max(created) - min(created) as apart
      from :tbl group by lower(:col) having count(*) > 1
)
select
    case
      when apart < interval '10 seconds' then '1 within 10 seconds - a race'
      when apart < interval '1 day'      then '2 same day'
      when apart < interval '90 days'    then '3 same quarter'
      else                                    '4 months apart - an import or'
                                           || ' a flow that does not look'
    end                      as how,
    count(*)                 as values_affected
  from dup group by 1 order by 1;

\echo ''
\echo 'Two numbers to take away. accounts_to_remove is the size of the merge'
\echo 'queue - and each one of those is the seven decisions in merge.sql.'
\echo 'The "how" breakdown decides what to fix: a race needs the constraint,'
\echo 'and months apart needs the constraint AND a flow that looks first.'
\echo ''
\echo 'Run this before declaring the rule, because the rule cannot be added'
\echo 'while any of these exist - which is the trap in decision 7.'
