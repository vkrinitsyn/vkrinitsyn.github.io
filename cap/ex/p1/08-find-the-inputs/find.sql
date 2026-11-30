-- 08-find-the-inputs/find.sql - the mechanical version of trigger one's test.
--
-- Illustrative. The chapter says trigger one "can be applied by reading code
-- rather than by estimating risk". On a system with more code than anyone will
-- read, the next question is whether a machine can narrow the reading down.
--
-- It can, partly, and the partly is the point of this file. What follows finds
-- the SHAPE of a read-as-input write from what the database already records,
-- and then says plainly which of the chapter's forms it cannot see.
--
-- Requires: the pg_stat_statements extension, loaded via
--   shared_preload_libraries = 'pg_stat_statements'      (needs a restart)
--   CREATE EXTENSION pg_stat_statements;
--
-- Run: psql -f find.sql

\set ON_ERROR_STOP on

select case when exists (select 1 from pg_extension
                          where extname = 'pg_stat_statements')
            then 'ok'
            else 'STOP: CREATE EXTENSION pg_stat_statements first' end
       as state;

----------------------------------------------------------------------
-- The classifier.
--
-- An UPDATE is on the near side when every column it sets is set from an
-- expression mentioning that same column - SET balance = balance - 30 - or
-- from a CASE over the row's own columns. It is a SUSPECT when it sets a
-- column to a parameter or a literal, because that value was computed
-- somewhere else, and "somewhere else" is where a read may have been.
--
-- This is a text test over the normalised query. It is a filter, not a
-- verdict, and the verdict is a human reading the call site.
----------------------------------------------------------------------
-- Note on case: PostgreSQL accepts the (?i) embedded option only at the very
-- start of a regular expression, so the query is lower-cased once here and
-- every pattern below is written in lower case. The ~* operator does not have
-- that restriction, but substring(... from ...) takes no flags at all.
create or replace view read_input_suspects as
with stmt as (
    select
        queryid,
        calls,
        total_exec_time,
        rows,
        lower(regexp_replace(query, '\s+', ' ', 'g'))       as q
      from pg_stat_statements
),
upd as (
    select
        queryid, calls, total_exec_time, rows, q,
        -- everything between SET and the WHERE (or the end)
        substring(q from '\mset\M(.*?)(?:\mwhere\M|$)')     as set_clause,
        substring(q from '\mupdate\M\s+([^\s]+)')           as target
      from stmt
     where q ~ '^\s*update\m'
)
-- Each assignment is classified on its own and the worst one wins. Doing
-- this per statement instead lets a single `version = version + 1` clear a
-- statement that also writes a parameter into a balance - which is exactly
-- the shape of optimistic locking, and the shape of the dangerous form too.
assignment as (
    select
        u.queryid, u.target, u.calls, u.total_exec_time, u.set_clause,
        btrim(a) as asgn
      from upd u,
           lateral regexp_split_to_table(u.set_clause, ',') as a
),
judged as (
    select
        queryid, target, calls, total_exec_time, set_clause, asgn,
        case
          -- col = col <op> ... : the database re-reads and re-decides.
          when asgn ~ '=\s*\w+\s*[-+*/|]'               then 'near side'
          -- col = CASE ... : likewise, if the CASE reads the row.
          when asgn ~ '=\s*case\m'                      then 'near side'
          -- col = now() and friends: the server's own clock, no read.
          when asgn ~ '=\s*(now|current_timestamp|clock_timestamp)\s*\('
                                                        then 'near side'
          -- col = default / null: nothing carried.
          when asgn ~ '=\s*(default|null)\M'            then 'near side'
          -- col = $n or a literal: the value came from outside.
          when asgn ~ '=\s*(\$\d+|''|[0-9])'            then 'SUSPECT'
          else 'unclassified'
        end                                             as asgn_verdict
      from assignment
)
select
    queryid,
    target,
    calls,
    round(max(total_exec_time)::numeric, 1)  as total_ms,
    case when bool_or(asgn_verdict = 'SUSPECT')      then 'SUSPECT'
         when bool_or(asgn_verdict = 'unclassified') then 'unclassified'
         else 'near side' end                as verdict,
    btrim(max(set_clause))                   as set_clause,
    count(*)                                 as assignments,
    count(*) filter (where asgn_verdict = 'SUSPECT') as suspect_assignments
  from judged
 group by queryid, target, calls;

\echo ''
\echo '=== every UPDATE this database has seen, classified ==='

select verdict, target, calls, total_ms,
       assignments, suspect_assignments, set_clause
  from read_input_suspects
 order by verdict, calls desc;

\echo ''
\echo '=== and the number to take to a review ==='

select
    verdict,
    count(*)        as statements,
    sum(calls)      as calls
  from read_input_suspects
 group by verdict
 order by calls desc;

----------------------------------------------------------------------
-- Narrowing it further: a suspect matters more when the SAME session also
-- read the row it writes. pg_stat_statements does not keep sessions, so
-- this part needs the statement log instead, and the query below is the
-- shape of the join rather than something that runs against a catalogue.
--
--   log_statement = 'all'
--   log_line_prefix = '%m [%p] %u@%d '      -- the %p is the session
--
-- Then, over the log loaded into a table (one row per logged statement,
-- with pid and log_time):
--
--   select w.pid, r.log_time as read_at, w.log_time as wrote_at,
--          r.message as the_read, w.message as the_write
--     from pg_log w
--     join pg_log r
--       on r.pid = w.pid
--      and r.log_time between w.log_time - interval '2 seconds' and w.log_time
--    where w.message ~* '^statement: update'
--      and r.message ~* '^statement: select'
--      -- the read and the write name the same table
--      and substring(r.message from '(?i)from\s+([^\s]+)')
--        = substring(w.message from '(?i)update\s+([^\s]+)')
--    order by w.log_time;
--
-- That produces the pairs a reviewer should look at first: a SELECT and an
-- UPDATE on one table, in one session, seconds apart. It is still not a
-- verdict - a reporting job does exactly this and decides nothing - but it
-- is a list with a hundred entries instead of a codebase.
----------------------------------------------------------------------

\echo ''
\echo 'What this CANNOT find, stated as plainly as the chapter states it:'
\echo ''
\echo '  form 7 - a read, then an IF that chooses whether to write. The read'
\echo '           value appears in no statement. No query over statements'
\echo '           will ever see it. This is the form that gets missed in'
\echo '           review, and a tool cannot rescue it.'
\echo '  form 5 - a balance read from one table and written into another.'
\echo '           The join above matches on table name and finds nothing.'
\echo '  form 3 - optimistic locking looks identical to the dangerous form'
\echo '           and is safe. A tool cannot tell them apart; a reader can'
\echo '           in two seconds.'
\echo ''
\echo 'And two limits of this particular query, as opposed to the method:'
\echo ''
\echo '  INSERTs are excluded. Almost every INSERT assigns parameters, so'
\echo '  including them would mark the whole workload a suspect and the'
\echo '  filter would stop being a filter. An INSERT carrying a read value'
\echo '  is real - form 5 - and this query does not look for it.'
\echo '  The SET clause is split on commas, which is wrong inside a function'
\echo '  call: SET a = greatest(x, 1), b = $1 splits into three pieces. The'
\echo '  effect is extra unclassified rows, never a missed suspect, which is'
\echo '  the direction a filter should fail in.'
\echo ''
\echo 'So the mechanical test narrows the reading and does not replace it.'
\echo 'The chapter claims the rule "can be applied by reading code rather'
\echo 'than by estimating risk", and that is still the claim. This file makes'
\echo 'the reading finite.'

drop view read_input_suspects;
