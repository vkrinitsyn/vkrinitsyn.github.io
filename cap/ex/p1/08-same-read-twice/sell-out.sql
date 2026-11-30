-- 08-same-read-twice/sell-out.sql - the world moves on while the page is open.
--
-- Illustrative. Run in terminal 2 while page-then-book.sql waits at its
-- prompt. This books every remaining seat, so the number the other session is
-- holding becomes false while it holds it.
--
-- Run: psql -f sell-out.sql

\set ON_ERROR_STOP on

begin;

  -- Book whatever is left, one booking per remaining seat, and set the
  -- counter from the same statement's view of it. One transaction, so there
  -- is no moment at which the counter and the bookings disagree.
  insert into booking (event_id, who)
  select 42, 'rush-' || g
    from event e, generate_series(1, e.seats_left) g
   where e.id = 42;

  update event set seats_left = 0 where id = 42;

commit;

select
    (select seats_left from event where id = 42)       as seats_left,
    (select count(*) from booking where event_id = 42) as bookings,
    (select seats_total from event where id = 42)      as seats_total;

\echo 'sold out. The other session is still holding its snapshot and still'
\echo 'believes what it read. That is a stale read, produced on one machine.'
