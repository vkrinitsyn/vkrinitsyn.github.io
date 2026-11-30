-- 09-the-refusal/refusals.sql - the five refusals, and which are local.
--
-- Illustrative. Chapter 09's conclusion: "The correct outcome of a failure is
-- an error. Not a wrong answer, which is the first three shapes, and not a wait
-- with no end, which is this one."
--
-- An error is an outcome a program can be written against. This file is the
-- catalogue: what each code means, where it comes from, whether a retry is the
-- right response, and which of them a single PostgreSQL can produce at all.
--
-- Run: psql -f refusals.sql

\set ON_ERROR_STOP on

create temp table refusal (
    sqlstate    text primary key,
    name        text not null,
    raised_by   text not null,
    retry       text not null,
    local       boolean not null,
    meaning     text not null
);

insert into refusal values
 ('23505', 'unique_violation', 'the storage engine, on every copy that holds '
           'the row', 'no - the retry will be refused again for the same '
           'reason', true,
  'The rule said no. In a cluster the refusal also has to REACH the '
  'decision, which is what Jepsen finding 1 was about: every party member '
  'refused the insert and it committed anyway.'),

 ('23P01', 'exclusion_violation', 'the storage engine, after waiting for the '
           'conflicting transaction', 'no - same reason', true,
  'Two rows satisfy a predicate pairwise. Note the wait: an exclusion '
  'constraint takes a lock, so the refusal arrives after the other '
  'transaction resolves, and would NOT have arrived if it had rolled back.'),

 ('23514', 'check_violation', 'the storage engine, on the row being written',
           'no', true,
  'A property of the row is false. The one kind of constraint that cannot '
  'be deferred, which ../07-override/ is about.'),

 ('40001', 'serialization_failure', 'the isolation level, or the cluster when '
           'a member holds a different row', 'YES - this is the retryable '
           'one', true,
  'The database detected what the application could not and refused rather '
  'than guessing. In the cluster it is also what a diverged row answers '
  'with, on every node, until repair converges it.'),

 ('40P01', 'deadlock_detected', 'the lock manager', 'YES', true,
  'Two transactions each hold what the other needs. One is chosen and '
  'ended. The cluster version of this is a deadlock ACROSS nodes, which '
  'is one of the two severe lock findings in this chapter.'),

 ('55000', 'object_not_in_prerequisite_state', 'the cluster, for a row it '
           'cannot vouch for', 'no - not until an operator acts', false,
  'A diverged row with no majority available is blocked for good and '
  'reported with this code. It is the chapter''s claim 12 in its purest '
  'form: the system refuses, names the row, and tells somebody. Chapter 23 '
  'is the repair path.');

\echo '=== the refusals a caller must handle ==='

select sqlstate, name, retry from refusal order by sqlstate;

\echo ''
\echo '=== which can be produced on one machine ==='

select
    case when local then '1 single PostgreSQL' else '2 needs the cluster' end
        as where_from,
    string_agg(sqlstate, ', ' order by sqlstate) as codes
  from refusal group by local order by 1;

\echo ''
\echo '=== and what each one means ==='

select sqlstate, meaning from refusal order by sqlstate;

\echo ''
\echo '=== the two-column decision a client needs ==='

select
    sqlstate,
    case when retry like 'YES%' then 'retry, bounded'
         else 'do not retry - report or escalate' end as the_handler,
    case when retry like 'YES%'
         then 'the state changed under you; try again on the new state'
         else 'the state is what it is; trying again cannot change it' end
        as why
  from refusal order by the_handler desc, sqlstate;

\echo ''
\echo 'Two of six are retryable and four are not, and that is the whole of'
\echo 'the client contract. A handler that retries 23505 loops until it gives'
\echo 'up; one that reports 40001 to a user turns a transient conflict into a'
\echo 'support ticket. ../04-retry/ prices the bounded retry: 137 of 20000'
\echo 'requests applied on a retry, costing 5.4774% of a 99.99% month.'
\echo ''
\echo 'The point the chapter makes about the fix log is visible in the'
\echo 'raised_by column: again and again the change was from silence or a'
\echo 'hang to a SQLSTATE the caller can act on. 55000 exists for exactly'
\echo 'that reason - the alternative was a wait with no end.'
