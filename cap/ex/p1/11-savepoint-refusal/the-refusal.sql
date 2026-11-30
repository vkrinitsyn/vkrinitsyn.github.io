-- 11-savepoint-refusal/the-refusal.sql - 0A000, and the three cases that are
-- not it.
--
-- Illustrative: needs a cluster. The chapter's first refusal, and the one it
-- says to read twice:
--
--   a transaction that rolls a savepoint back OVER A WRITE IT HAS ALREADY
--   SENT TO THE CLUSTER cannot commit: the commit fails with SQLSTATE 0A000
--   and the transaction is on no node.
--
-- The refusal has three exceptions and one trap, and getting them the wrong
-- way round is how existing code is wrongly condemned - or wrongly cleared.
--
-- Run:
--   psql -v two="$CFG_TWO" -f the-refusal.sql

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool'
  \quit
\endif

create table if not exists replicated (id int primary key, note text);
create table if not exists ignored    (id int primary key, note text);

-- replicated is synchronized; ignored is not mentioned, so the
-- configuration ignores it.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.replicated', :'two')
on conflict (module, name) do update set value = excluded.value;

select 'replicated' as tbl, x.name, x.value, x.module as source
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.replicated'))
       as x(name text, module text, value text)
 order by 2;

truncate replicated, ignored;

\set ON_ERROR_STOP off

----------------------------------------------------------------------
-- CASE 1. The refusal. A savepoint rolled back over a write that was
--         already sent.
----------------------------------------------------------------------
\echo ''
\echo '=== 1. rollback over a REPLICATED write -> 0A000 at COMMIT ==='

begin;
  insert into replicated values (1, 'sent to the cluster');
  savepoint s;
  insert into replicated values (2, 'also sent');
rollback to savepoint s;
commit;

\echo '  ERROR 0A000 at COMMIT. Note WHERE the error is: not at the'
\echo '  rollback, which succeeded, but at the commit. A party member holds'
\echo '  the rows of a transaction and commits or rolls back ALL of them;'
\echo '  nothing undoes one write there.'

select count(*) as rows_in_replicated from replicated;
\echo '  zero. The transaction is on no node, including this one.'

----------------------------------------------------------------------
-- CASE 2. No replicated write was sent. Commits as before.
----------------------------------------------------------------------
\echo ''
\echo '=== 2. rollback over NO replicated write -> commits ==='

begin;
  savepoint s;
  insert into replicated values (1, 'this will fail on the key');
  insert into replicated values (1, 'duplicate');          -- 23505
rollback to savepoint s;
  insert into replicated values (9, 'written after, cleanly');
commit;

select id, note from replicated order by id;
\echo '  one row. A duplicate key caught before anything was sent is the'
\echo '  ordinary PostgreSQL case and still works.'

----------------------------------------------------------------------
-- CASE 3. A write to an ignored table. Reached no node, does not count.
----------------------------------------------------------------------
\echo ''
\echo '=== 3. rollback over a write to an IGNORED table -> commits ==='

begin;
  insert into ignored values (1, 'local only');
  savepoint s;
  insert into ignored values (2, 'also local only');
rollback to savepoint s;
commit;

select id, note from ignored order by id;
\echo '  one row, committed. The configuration ignores this table, so'
\echo '  nothing was sent and there is nothing for the party to disagree'
\echo '  about.'

----------------------------------------------------------------------
-- CASE 4. THE TRAP. A write the cluster REFUSED still counts.
----------------------------------------------------------------------
\echo ''
\echo '=== 4. the trap: a write the cluster REFUSED -> still 0A000 ==='
\echo ''
\echo '  A write that the cluster refused may have reached some members, so'
\echo '  it counts as sent. The intuition that "it failed, so it does not'
\echo '  count" is exactly backwards, and this is the case that catches'
\echo '  retry-and-handle code: the handler runs, the savepoint rolls back'
\echo '  over a refused replicated write, and the commit is refused.'
\echo ''
\echo '  To see it you need a conflicting row - another node writing the'
\echo '  same key - so this case needs a second session on another node and'
\echo '  is left as the procedure rather than a script:'
\echo ''
\echo '    node 2:  insert into replicated values (5, $$from node 2$$);'
\echo '    node 1:  begin;'
\echo '               insert into replicated values (7, $$ours$$);'
\echo '               savepoint s;'
\echo '               update replicated set note = $$ours$$ where id = 5;'
\echo '               -- 55409: do not retry; review the row'
\echo '             rollback to savepoint s;'
\echo '             commit;        -- 0A000'

\set ON_ERROR_STOP on

\echo ''
\echo '=== the rule, in one table ==='

select * from (values
  ('a replicated write was sent', 'REFUSED at commit, 0A000'),
  ('a replicated write was sent and then REFUSED by the cluster',
   'REFUSED at commit, 0A000 - it may have reached some members'),
  ('nothing replicated was written yet', 'commits'),
  ('only tables the configuration ignores', 'commits')
) as t(what_the_savepoint_spans, outcome);

\echo ''
\echo 'And the practical consequence, which is the point of the chapter'
\echo 'than a limitation to be worked around: PL/pgSQL EXCEPTION blocks over'
\echo 'replicated writes have to go, or the write has to move out of the'
\echo 'block. exception-is-a-savepoint.sql has the query that lists them.'
