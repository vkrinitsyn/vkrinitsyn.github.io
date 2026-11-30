-- 11-savepoint-refusal/exception-is-a-savepoint.sql
--
-- Illustrative, and this file runs on ANY PostgreSQL. It establishes the fact
-- the chapter's first refusal depends on, which is the fact most developers do
-- not know:
--
--   a PL/pgSQL EXCEPTION block IS a savepoint.
--
-- Nothing about the cluster is needed to show that, and the chapter's warning
-- is only alarming once you believe it: "which is extremely common in existing
-- code".
--
-- Run: psql -f exception-is-a-savepoint.sql

\set ON_ERROR_STOP on

drop schema if exists sp cascade;
create schema sp;
set search_path = sp, public;

create table t (id int primary key, note text);

----------------------------------------------------------------------
-- 1. The explicit form, written by hand.
----------------------------------------------------------------------
\echo '=== explicit SAVEPOINT ==='

\set ON_ERROR_STOP off
begin;
  insert into t values (1, 'before the savepoint');
  savepoint s;
  insert into t values (1, 'a duplicate');       -- 23505, deliberately
rollback to savepoint s;
  insert into t values (2, 'after the rollback');
commit;
\set ON_ERROR_STOP on

select id, note from t order by id;
\echo '  two rows. The transaction survived a failure inside it.'

----------------------------------------------------------------------
-- 2. The same thing, with no SAVEPOINT keyword anywhere.
----------------------------------------------------------------------
\echo ''
\echo '=== a PL/pgSQL EXCEPTION block ==='

truncate t;

create function try_it() returns text language plpgsql as $$
begin
    insert into t values (1, 'before the handler');
    begin
        insert into t values (1, 'a duplicate');
    exception when unique_violation then
        -- Everything the inner block did is undone. That is a savepoint,
        -- and PostgreSQL implements it as one.
        return 'caught, and the inner write was rolled back';
    end;
    return 'no exception';
end $$;

begin;
  select try_it();
  insert into t values (2, 'after the handler');
commit;

select id, note from t order by id;
\echo '  the same two rows, from code containing no SAVEPOINT keyword.'

----------------------------------------------------------------------
-- 3. The proof, rather than the analogy: a subtransaction has its own id.
----------------------------------------------------------------------
\echo ''
\echo '=== and here it is, counted ==='

-- pg_current_xact_id() returns the TOP-LEVEL transaction id, which does not
-- change inside a subtransaction. The subtransaction counter does. On a
-- server where it is exposed, the difference is visible directly; where it
-- is not, the behaviour above is the evidence.
create function depth_probe() returns table (where_we_are text, top_xid text)
language plpgsql as $$
begin
    return query select 'outer'::text, pg_current_xact_id()::text;
    begin
        return query select 'inside an EXCEPTION block'::text,
                            pg_current_xact_id()::text;
        raise exception 'deliberate';
    exception when others then
        return query select 'after catching'::text,
                            pg_current_xact_id()::text;
    end;
end $$;

begin;
  select * from depth_probe();
commit;

\echo ''
\echo 'The top-level id is the same throughout, which is the point: the'
\echo 'EXCEPTION block is not a new transaction. It is a SUBtransaction of'
\echo 'this one - a savepoint - and that is why the cluster has something to'
\echo 'say about it.'

----------------------------------------------------------------------
-- 4. The audit. Which functions in this database contain one?
----------------------------------------------------------------------
\echo ''
\echo '=== the query to run against your own schema ==='

select
    n.nspname                                   as schema,
    p.proname                                   as function,
    l.lanname                                   as language,
    (length(p.prosrc)
     - length(regexp_replace(p.prosrc, 'exception', '', 'gi')))
      / length('exception')                     as exception_keywords
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  join pg_language  l on l.oid = p.prolang
 where l.lanname = 'plpgsql'
   and p.prosrc ~* '\mexception\M'
   and n.nspname not in ('pg_catalog', 'information_schema')
 order by 1, 2;

\echo ''
\echo 'Every row of that is a savepoint over whatever the function writes.'
\echo 'On a cluster, each one that spans a replicated write is a transaction'
\echo 'that will fail with 0A000 if the handler fires - see the-refusal.sql.'
\echo ''
\echo 'The count is a word count, not a parse, so it over-reports: RAISE'
\echo 'EXCEPTION and a comment both match. It is a list to read, not a'
\echo 'verdict - the same honest limit as ../08-find-the-inputs/.'

drop schema sp cascade;
