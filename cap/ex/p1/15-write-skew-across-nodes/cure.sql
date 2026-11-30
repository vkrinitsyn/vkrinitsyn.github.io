-- 15-write-skew-across-nodes/cure.sql - where the decision lives.
--
-- Illustrative: runs on ANY PostgreSQL, needs no cluster and no concurrency.
--
-- skew.sh shows the anomaly and needs two overlapping sessions to do it.
-- This file shows the chapter's rule, and needs neither - because the rule is
-- not about concurrency. It is about WHERE the decision is held:
--
--   If a decision depends on a row this transaction did not write, the thing
--   that has to hold the decision is a constraint in the database - evaluated
--   at commit, on the node that holds the row - or the two rows must be
--   written in one transaction at a level that makes both their nodes parties
--   to it. What must not hold the decision is the value the transaction read.
--
-- A value a transaction read is a fact about the past. That is true on one
-- machine too; concurrency is only what makes it matter.
--
-- Run: psql -f setup.sql && psql -f cure.sql

\set ON_ERROR_STOP off
\set VERBOSITY verbose
\pset null '-'

\echo ''
\echo '=== 0. the predicate shape has nothing to refuse ==='
\echo ''
-- Each of these two statements is legal on its own, and so is the other one.
-- No constraint is violated by either, because the invariant is a property of
-- the SET of matching rows and no row carries it. There is nothing for the
-- schema to object to - which is why round 1 of skew.sh needs no trick to
-- break it beyond running two transactions at once.

\i reset.sql

begin;
update on_call set on_call = false, last_by = 'alone-1' where doctor = 'alice';
select count(*) as night_cover_after_one from on_call
 where shift = 'night' and on_call;
commit;

begin;
update on_call set on_call = false, last_by = 'alone-2' where doctor = 'bob';
select count(*) as night_cover_after_two from on_call
 where shift = 'night' and on_call;
commit;

\echo ''
\echo '--> 0 on call, two legal statements, no error anywhere. The schema was'
\echo '    never asked, because nothing asked it.'
\echo ''

\echo '=== 1. the first cure: gather the invariant onto one row ==='
\echo ''
-- Same decision, same two transactions, but now the thing being decided is a
-- column with a CHECK on it. The second transaction is refused - by the
-- database, at the moment of the write, and on whichever node holds the row.
--
-- No concurrency is needed to show this, and that is the point: the refusal
-- does not depend on the two transactions overlapping. It depends on the
-- constraint existing.

\i reset.sql

begin;
update shift_cover set on_call = on_call - 1, last_by = 'cure-1'
 where shift = 'night';
select on_call, min_cover from shift_cover where shift = 'night';
commit;

\echo ''
\echo '-- and now the one that must not be allowed:'
begin;
update shift_cover set on_call = on_call - 1, last_by = 'cure-2'
 where shift = 'night';
commit;

select on_call as cover_now,
       last_by,
       case when on_call >= min_cover then 'invariant holds'
            else 'INVARIANT BROKEN - the CHECK did not fire' end as verdict
  from shift_cover
 where shift = 'night';

\echo ''
\echo '--> expect 23514 check_violation on the second update, and cover = 1.'
\echo '    The decision was taken by `on_call >= min_cover`, not by a value'
\echo '    either transaction read.'
\echo ''

\echo '=== 2. the second cure: both rows in ONE transaction ==='
\echo ''
-- When the invariant genuinely spans two rows and cannot be gathered onto
-- one, the chapter's other form applies: write both rows in one transaction
-- at a level that makes both their nodes parties to it.
--
-- On a single PostgreSQL the "parties" half is not visible, but the half that
-- matters here is: inside one transaction, the check at the end sees that
-- transaction's OWN writes. A transaction cannot break the invariant without
-- seeing that it did.

\i reset.sql

begin;
update on_call set on_call = false, last_by = 'both-1' where doctor = 'alice';
update on_call set on_call = false, last_by = 'both-2' where doctor = 'bob';

do $$
declare
    cover int;
begin
    select count(*) into cover
      from on_call where shift = 'night' and on_call;
    if cover < 1 then
        raise exception
            'night shift would be left with % on call', cover
            using errcode = 'check_violation';
    end if;
end $$;

commit;   -- never reached: the exception aborted the transaction

select count(*) filter (where on_call) as night_cover,
       string_agg(doctor || '=' || on_call::text, ' ' order by doctor) as state
  from on_call
 where shift = 'night';

\echo ''
\echo '--> expect the raise, and cover back at 2 because the whole'
\echo '    transaction rolled back. Both writes belonged to it, so'
\echo '    its own last statement could see the result of both.'
\echo ''
\echo '    This is a cure ONLY in that shape. Put the same check at the end of'
\echo '    each of TWO transactions and it passes in both, every time: each'
\echo '    one sees its own write plus a snapshot in which the other has not'
\echo '    happened. That is round 1 of skew.sh with extra steps.'
\echo ''

\echo '=== 3. what about a trigger that counts the predicate? ==='
\echo ''
-- The question a reader asks next, and it deserves a straight answer rather
-- than a demonstration that would overclaim.
--
-- A constraint trigger counting `shift = 'night' and on_call` after every
-- write would catch section 0's second statement. Whether it CURES the
-- cross-node pair depends entirely on when it is evaluated relative to the
-- origin's commit:
--
--   * evaluated before the origin commits, as part of the commit the other
--     nodes are parties to, it refuses - and the application sees an error.
--     That is the same place chapter 09's refusals happen.
--
--   * evaluated on the receiving side AFTER the origin has committed, it
--     cannot refuse anything. The write is already durable where it was made.
--     A trigger that raises there does not prevent the anomaly; it creates
--     divergence, which is chapter 23's subject and a worse problem than the
--     one it was added to solve.
--
-- Which of the two happens is a property of the configured consistency level
-- and not of the trigger, so this file does not guess. skew.sh round 4 is
-- what settles it on a real cluster, and chapter 16 is where the levels are.

select tgname,
       tgconstraint <> 0                           as is_constraint_trigger,
       tgdeferrable,
       tginitdeferred
  from pg_trigger
 where tgrelid = 'on_call'::regclass
   and not tgisinternal
 order by 1;

\echo ''
\echo '(empty unless you added one. The enumeration above is the answer; the'
\echo 'cluster is where it is tested.)'
