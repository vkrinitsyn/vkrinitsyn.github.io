-- 06-lost-update/session.sql - read, modify, write - at four settings.
--
-- Illustrative. Run this in BOTH terminals with the same -v iso=... value.
-- Order: bring terminal 1 to its prompt, then terminal 2 to its prompt, then
-- release terminal 1, then terminal 2.
--
--   -v iso=rc    READ COMMITTED                (expect a LOST UPDATE, no error)
--   -v iso=rr    REPEATABLE READ               (expect 40001 in one session)
--   -v iso=ser   SERIALIZABLE                  (expect 40001 in one session)
--   -v iso=lock  READ COMMITTED + FOR UPDATE   (expect a wait, then correct)
--
-- The write below uses a value captured into a psql variable, because that is
-- what "read, modify, write" means: the new value is computed OUTSIDE the
-- database, from a value that may already be history by the time it is sent.
-- Chapter 03's form - n = n - 70 - is a different thing and is demonstrated in
-- ex/p1/03-read-then-write/.
\set ON_ERROR_STOP off
\if :{?iso} \else \set iso rc \endif

\if :'iso' = 'rr'
  begin isolation level repeatable read;
\elif :'iso' = 'ser'
  begin isolation level serializable;
\else
  begin isolation level read committed;
\endif

\if :'iso' = 'lock'
  select n AS read_value from counter where id = 1 for update
  \gset
  \echo 'took a row lock; the other session WAITS at its read rather than'
  \echo 'reading a value that is about to be stale'
\else
  select n AS read_value from counter where id = 1
  \gset
\endif

\echo 'this session read:'
\echo :read_value

\prompt 'bring the other session to this point, then press enter: ' go

-- The application decided on the value it read, and sends the result.
\if :'iso' = 'lock'
  -- With the lock, this session's read happened AFTER the other committed, so
  -- the value is current. The guard is still needed: the lock prevents a lost
  -- update, not a broken invariant. An application that takes the lock and
  -- then forgets to re-check has fixed the smaller of its two problems.
  \if :read_value >= 70
    update counter set n = :read_value - 70 where id = 1;
  \else
    \echo 'REFUSED by the application: it read' :read_value 'and 70 does not fit'
  \endif
\else
  update counter set n = :read_value - 70 where id = 1;
\endif

commit;
\echo 'committed (or refused - read the error above, if any)'
