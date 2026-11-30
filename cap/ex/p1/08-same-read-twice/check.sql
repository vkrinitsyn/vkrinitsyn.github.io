-- 08-same-read-twice/check.sql - was the confirmation right?
--
-- Illustrative. Run after a round. The question is not whether the page was
-- right - it was not, deliberately - but whether the write that followed it
-- was.
--
-- Run: psql -f check.sql

\set ON_ERROR_STOP on

select
    seats_total,
    seats_left,
    (select count(*) from booking where event_id = 42)   as bookings,
    seats_total - seats_left                             as seats_claimed_sold
  from event where id = 42;

select
    case
      when (select count(*) from booking where event_id = 42)
         > (select seats_total from event where id = 42)
        then 'OVERSOLD: more bookings than seats'
      when (select count(*) from booking where event_id = 42)
        <> (select seats_total - seats_left from event where id = 42)
        then 'INCONSISTENT: the counter and the bookings disagree'
      else 'correct'
    end as verdict;

\echo ''
\echo 'form=rewrite  -> correct. 12 bookings, 0 seats left. The user who was'
\echo '                 looking at a page saying 12 was told no, which is the'
\echo '                 right answer and the one the chapter asks for: the'
\echo '                 page was wrong for a moment and cost nothing.'
\echo ''
\echo 'form=carry    -> the counter says 11 seats left with 13 bookings for a'
\echo '                 12-seat event. Two faults from one carried value: a'
\echo '                 seat sold twice, and a counter that now invites'
\echo '                 eleven more. Nobody saw an error.'
\echo ''
\echo 'Note which fault is worse. The oversell is a customer turned away at a'
\echo 'door. The corrupted counter is eleven more of them, and it will'
\echo 'outlive the incident, because nothing in the system knows the number'
\echo 'is wrong. Chapter 09 prices both.'
