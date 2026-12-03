-- 10-questions - what must be true of the database after a plan has asked it
-- every question in src/V1_1__ask.sql.
--
--   psql -v ON_ERROR_STOP=1 -f check.sql
--
-- Each row of the output names the thing checked, what it should be, and what
-- it is. Nothing here is a plan: it is the inspection afterwards, and it reads
-- only. The same four assertions, against a throwaway server, are
-- a_question_holds_no_lock in sge/src/dbm_digest.rs and the tail of
-- plan_asks_the_database in sge/src/lib.rs.

\pset title 'after the plan: nothing of a question survived it'

select 'no lock left on any table a question touched' as checked,
       0 as want,
       count(*) as got
  from pg_locks
 where relation in ('ask.t'::regclass, 'ask.e'::regclass, 'ask.k'::regclass,
                    'ask.a'::regclass, 'ask.o'::regclass)
union all
select 'the session is read-write, as it was',
       0,
       (select count(*) from (select current_setting('default_transaction_read_only') as v) s
         where s.v <> 'off')
union all
select 'the sequence never advanced',
       0,
       (select count(*) from ask.s where is_called)
union all
select 'ask.t still has its three rows',
       3,
       (select count(*) from ask.t)
union all
select 'ask.e still has its two',
       2,
       (select count(*) from ask.e)
union all
select 'ask.k still has its one',
       1,
       (select count(*) from ask.k)
union all
select 'ask.a was not written by the read-only escape',
       1,
       (select count(*) from ask.a where x = 1)
union all
select 'ask.t still has two columns: no email, no name added',
       2,
       (select count(*) from information_schema.columns
         where table_schema = 'ask' and table_name = 't')
union all
select 'the plan created no table of its own',
       0,
       (select count(*) from pg_tables
         where schemaname = 'ask' and tablename in ('n', 'gone'))
union all
select 'o_chk, trg and pol are all still there',
       3,
       (select (select count(*) from pg_constraint where conname = 'o_chk')
             + (select count(*) from pg_trigger where tgname = 'trg')
             + (select count(*) from pg_policy where polname = 'pol'))
union all
select 'no history table was written',
       0,
       (select count(*) from pg_tables where tablename = 'sge_history');
