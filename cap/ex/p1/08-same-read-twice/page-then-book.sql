-- 08-same-read-twice/page-then-book.sql - a stale page, and two button handlers.
--
-- Illustrative. The chapter claims a stale number on a page "is wrong on a
-- screen for a moment and costs nothing", and that "what has to be right is
-- the confirmation". Both halves can be shown on one machine.
--
-- A REPEATABLE READ snapshot stands for an eventual read. It is not
-- replication - it is the one mechanism PostgreSQL has for holding a view of
-- the data that the rest of the world has moved past, which is what a stale
-- read is. The staleness is real; its cause is not the cluster's.
--
--   -v form=rewrite   the handler re-decides inside the write  (correct)
--   -v form=carry     the handler carries the page number forward (oversell)
--
-- Run: psql -f setup.sql, then this in terminal 1 and sell-out.sql in 2.

\set ON_ERROR_STOP off
\if :{?form} \else \set form rewrite \endif

\echo '=== rendering the page ==='

begin isolation level repeatable read;

select seats_left as shown_on_the_page from event where id = 42
\gset

\echo 'the page says:' :shown_on_the_page 'seats left'

\prompt 'now run sell-out.sql in the other terminal, then press enter: ' go

-- Still the same number: this transaction is holding its snapshot, exactly
-- as a page already in a browser holds whatever it was rendered with.
select seats_left as still_says from event where id = 42;

commit;        -- the page is rendered and gone. The user sees 12.

\echo ''
\echo '=== and now the user clicks Book ==='
\echo '    (a NEW transaction - the page read and the click are not one'
\echo '     operation, which is the whole reason the number can be stale)'
\echo ''

\if :'form' = 'carry'

  \echo 'FORM: carry - the handler trusts the page'
  begin;
    -- The 12 the page showed, minus the one being booked. This is trigger
    -- one in its plainest form: the written value IS the read value.
    update event set seats_left = :shown_on_the_page - 1 where id = 42;
    insert into booking (event_id, who) values (42, 'alice');
  commit;
  \echo 'COMMIT. The user has a confirmation.'

\else

  \echo 'FORM: rewrite - the handler re-decides inside the write'
  begin;
    -- One statement. The decrement is the decision, and the booking exists
    -- only if the decrement matched a row. Two statements with an IF between
    -- them would be check-then-act again, one level up - which is the trap
    -- ../07-the-window/ counts.
    with taken as (
        update event set seats_left = seats_left - 1
         where id = 42 and seats_left > 0
        returning id
    )
    insert into booking (event_id, who)
    select id, 'alice' from taken
    returning id as booking_id;

    \echo '  ^ a row here means booked. No row means refused, and the'
    \echo '    refusal came from the current state, not from the page.'
  commit;
  \echo 'COMMIT - the transaction succeeded. Whether a seat was sold is a'
  \echo 'different question, and the row count above is its answer.'

\endif

\echo ''
\echo 'Run check.sql.'
