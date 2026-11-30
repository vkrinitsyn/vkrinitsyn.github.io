-- 09-the-refusal/claim.sql - producing a real 40001, then handling it.
--
-- Illustrative. Run in BOTH terminals. Two SERIALIZABLE transactions each
-- claim "the first free seat", which is a write-skew schedule: each reads a
-- set, each writes based on it, and the two writes make each other's read
-- false.
--
-- One of them gets 40001. That is the mechanism working, and this file's
-- second half is what a caller does about it.
--
-- Order: bring terminal 1 to its prompt, then terminal 2, then release 1,
-- then 2.
--
-- Run: psql -v who=alice -f claim.sql   /   psql -v who=bob -f claim.sql

\set ON_ERROR_STOP off
\if :{?who} \else \set who 'somebody' \endif

\echo '=== the naive handler: no retry ==='

begin isolation level serializable;

  -- The read: which seats are free.
  select min(id) as pick from seat where not taken
  \gset

  \echo :who 'picked seat' :pick

  \prompt 'bring the other session to this point, then press enter: ' go

  -- The write, based on that read.
  update seat set taken = true where id = :pick;
  insert into seat_claim (seat_id, who) values (:pick, :'who');

commit;

\echo ''
\echo 'If this session printed ERROR 40001, read it as a SUCCESS of the'
\echo 'mechanism: the database detected a conflict the application could not'
\echo 'see and refused rather than guessing. Nothing was written. No seat was'
\echo 'claimed twice.'
\echo ''
\echo 'If it printed COMMIT, this session is the one that won. Exactly one of'
\echo 'the two sessions should be in each state.'
\echo ''
\echo 'Now consider what a user experiences from the losing session: an'
\echo 'error, having asked for a seat that was free when they asked. That is'
\echo 'correct and it is not acceptable, and the gap between those two is'
\echo 'where the retry lives.'

\echo ''
\echo '=== the handler that is actually correct ==='
\echo ''
\echo 'Not this file. A retry has to re-run the READ as well as the write -'
\echo 'picking the same seat again would be refused again - so it cannot be'
\echo 'a loop around a single statement, and psql has no loop. The handler'
\echo 'belongs in the caller, and ../04-retry/retry.py is one that was run:'
\echo '20000 requests, 137 applied on a retry, 0 applied more than once.'
\echo ''
\echo 'What a correct handler must do, stated as a contract:'
\echo ''
\echo '  on 40001 or 40P01   re-run the whole operation, reads included,'
\echo '                      with a bound on attempts and a backoff'
\echo '  on 23505 23P01'
\echo '     23514            do not retry. Report. The state is what it is.'
\echo '  on 55000            do not retry. Escalate: a human has to act,'
\echo '                      and chapter 23 is what they do.'
\echo '  on a TIMEOUT        the hardest case, because the outcome is'
\echo '                      UNKNOWN rather than refused - which is'
\echo '                      ../04-ambiguous-error/, and why the operation'
\echo '                      needs an idempotency key.'
\echo ''
\echo 'Four behaviours, one of which is a retry. The chapter asks for a'
\echo 'SQLSTATE the caller can act on, and this is what acting on it means.'
