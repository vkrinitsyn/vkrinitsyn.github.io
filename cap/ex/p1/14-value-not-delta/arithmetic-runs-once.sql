-- 14-value-not-delta/arithmetic-runs-once.sql - where the subtraction happened.
--
-- Illustrative: needs a cluster. Write on one node, then read on every node.
--
-- The chapter:
--
--   UPDATE accounts SET amount = amount - 10 WHERE id = 7 is evaluated ONCE,
--   on the node that holds the row and is running the statement. What goes
--   into set_data, out through the fan-out and on to the remaining members is
--   the RESULT - amount is now 70 - and not the instruction to subtract 10.
--   The cluster moves row images, not operations.
--
-- The three consequences are what the other two files in this directory are
-- about. This one establishes the fact, and the useful part is the second
-- half: a shape of statement whose end state tells you which it was.
--
-- Run: psql -f arithmetic-runs-once.sql -v who=node-a

\set ON_ERROR_STOP on
\if :{?who} \else
  \echo 'STOP: pass -v who=<a name for this node>'
  \quit
\endif

\echo '=== 1. one subtraction, run here ==='

update accounts
   set amount = amount - 10,
       last_by = :'who'
 where id = 7;

select id, amount, last_by from accounts where id = 7;

\echo ''
\echo '=== 2. now read row 7 on every node. It is 70 everywhere. ==='
\echo ''
\echo 'That much a delta-shipping system would also produce, so by itself it'
\echo 'proves nothing. The next statement is the one that tells them apart.'
\echo ''
\echo '=== 3. a statement whose result depends on WHERE it was evaluated ==='
\echo ''

-- clock_timestamp() and inet_server_addr() are evaluated where the statement
-- runs. If the cluster shipped the STATEMENT, each node would evaluate them
-- for itself and the stamps would differ per node. If it ships the row image,
-- every node holds the origin's values - identical everywhere.
--
-- This is the test that distinguishes the two designs, and it needs no
-- instrumentation: read the row on three nodes and compare.
update accounts
   set amount = amount - 1,
       last_by = :'who'
        || ' @ ' || to_char(clock_timestamp(), 'HH24:MI:SS.US')
        || ' on ' || coalesce(host(inet_server_addr()), 'local socket')
 where id = 7;

select id, amount, last_by from accounts where id = 7;

\echo ''
\echo 'Read row 7 on every node again and compare last_by.'
\echo ''
\echo '  identical on every node  -> the cluster shipped the row image, and'
\echo '                              the arithmetic ran once. The chapter.'
\echo '  different per node       -> each node evaluated the statement for'
\echo '                              itself, and everything chapter 14 says'
\echo '                              about apply order would need rethinking.'
\echo ''
\echo 'Note which of the two this is BEFORE reading the rest of Part 1. Most'
\echo 'of chapters 15, 23 and 27 follows from it.'
