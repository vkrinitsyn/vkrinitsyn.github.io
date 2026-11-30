-- 12-lower-subterm-retry/why-not-in-plpgsql.sql - the retry cannot live here.
--
-- Part 1 runs on ANY PostgreSQL 13 or later and needs no cluster. It is the
-- useful half of this file.
-- Part 2 needs a cluster.
--
-- The chapter says the retry "belongs in the driver". That sounds like a
-- preference. It is not: the obvious alternative - a retry loop in a PL/pgSQL
-- function, right next to the write - cannot work, and the reason is visible
-- in four lines of output on a laptop.
--
-- A subterm is taken at a transaction's FIRST statement. A retry therefore
-- needs a new transaction. A PL/pgSQL EXCEPTION block is a subtransaction, not
-- a new transaction, so a loop built on one retries under the SAME subterm and
-- is refused again, for ever, until it gives up.
--
-- Run: psql -f why-not-in-plpgsql.sql

\set ON_ERROR_STOP on

\echo '================================================================'
\echo ' PART 1: a retry loop that never leaves its transaction'
\echo '================================================================'
\echo ''

drop table if exists probe;
create table probe (k text primary key);
insert into probe (k) values ('taken');

-- `unique_violation` stands in for `40001` here, because a serialization
-- failure needs two sessions and this part is meant to run on one. The code
-- SHAPE is what is under examination, and the only difference between this
-- loop and the real one is the SQLSTATE in the WHEN clause.
create or replace function retry_in_plpgsql()
returns void language plpgsql as $fn$
declare
    attempt   int  := 0;
    xid_entry text;
    xid_now   text;
begin
    xid_entry := pg_current_xact_id()::text;
    raise notice 'transaction id at entry: %', xid_entry;

    loop
        attempt := attempt + 1;
        begin
            insert into probe (k) values ('taken');   -- always refused
            raise notice 'attempt %: succeeded', attempt;
            return;
        exception when unique_violation then
            xid_now := pg_current_xact_id()::text;
            raise notice
                'attempt % refused. transaction id in handler: % - same one? %',
                attempt, xid_now, (xid_now = xid_entry);
            if attempt >= 3 then
                raise notice
                    'gave up after % attempts, having never started a new transaction',
                    attempt;
                return;
            end if;
        end;
    end loop;
end
$fn$;

begin;
select pg_current_xact_id() as transaction_id_before_the_call;
select retry_in_plpgsql();
select pg_current_xact_id() as transaction_id_after_the_call;
commit;

\echo ''
\echo 'One transaction id, printed four times. Three attempts, one'
\echo 'transaction. On a cluster all three carry the same subterm, so a'
\echo 'refusal for being out of order is a refusal all three times, and the'
\echo 'loop is a slower way of failing.'
\echo ''

-- The proof that the handler is a savepoint, without relying on the id alone:
-- a write inside the block is undone by the handler while writes outside it
-- survive the same transaction. That is exactly a savepoint's behaviour, and
-- 11-savepoint-refusal/exception-is-a-savepoint.sql is the long form of it.
create table if not exists trace (note text);
truncate trace;

do $do$
begin
    insert into trace values ('outside the block');
    begin
        insert into trace values ('inside the block');
        insert into probe (k) values ('taken');       -- refused
    exception when unique_violation then
        insert into trace values ('in the handler');
    end;
end
$do$;

select note,
       case note
         when 'inside the block' then 'should be ABSENT - rolled back to the savepoint'
         else 'expected'
       end as reading
  from trace;

\echo ''
\echo '================================================================'
\echo ' PART 2: the same function over a replicated table (needs a cluster)'
\echo '================================================================'
\echo ''
\echo 'On a cluster the loop does not even get as far as being useless. The'
\echo 'EXCEPTION block is a savepoint, and a savepoint rolled back over a'
\echo 'replicated write is refused with 0A000 - chapter 11. So the retry is'
\echo 'not merely in the wrong place: that place is closed.'
\echo ''
\echo 'To see it, run the function above against a table configured for'
\echo 'replication rather than against `probe`. The transaction aborts with'
\echo '0A000 and the handler never completes.'
\echo ''
\echo '================================================================'
\echo ' WHERE IT GOES'
\echo '================================================================'
\echo ''
\echo 'Outside the transaction, in the code that opened it:'
\echo ''
\echo '    for attempt in range(ATTEMPTS):'
\echo '        try:'
\echo '            with conn:                 # a NEW transaction each pass'
\echo '                with conn.cursor() as cur:'
\echo '                    cur.execute(SQL, params)'
\echo '            break'
\echo '        except DatabaseError as e:'
\echo '            if e.sqlstate not in RETRYABLE or attempt == ATTEMPTS - 1:'
\echo '                raise'
\echo '            sleep(BACKOFF[attempt])'
\echo ''
\echo 'The bounded form, with its duplicate-safety assertion and its cost in'
\echo 'a 99.99% budget, is ex/p1/04-retry/retry.py. RETRYABLE for a cluster is'
\echo 'ex/p1/09-the-refusal/refusals.sql: 40001 and 40P01 retry, 55409 and'
\echo '55000 must not.'
\echo ''
\echo 'And nothing in that loop is cluster-specific. It is the handler a'
\echo 'single PostgreSQL under SERIALIZABLE already needs, which is the whole'
\echo 'of the chapter claim: the cluster reuses the code path the application'
\echo 'has rather than asking for a new one.'
