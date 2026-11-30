-- 07-exclusion/check.sql - what each table is holding now.
--
-- Illustrative. Run after a round of book.sql in both terminals.
--
-- Run: psql -f check.sql

\set ON_ERROR_STOP on

select 'booking_app' as "table", id, guest, during from booking_app
 where room = 'mercury' order by lower(during)
union all
select 'booking_db', id, guest, during from booking_db
 where room = 'mercury' order by lower(during);

-- The verdict: find every pair of rows that overlaps. On a table with the
-- constraint this query cannot return a row, which is what the constraint
-- means. On the other one it is a report of damage.
select
    a.room,
    a.guest       as guest_a,
    a.during      as slot_a,
    b.guest       as guest_b,
    b.during      as slot_b,
    a.during * b.during  as both_booked_for
  from booking_app a
  join booking_app b
    on a.room = b.room and a.id < b.id and a.during && b.during;

select count(*) as overlapping_pairs_in_booking_app
  from booking_app a join booking_app b
    on a.room = b.room and a.id < b.id and a.during && b.during;

select count(*) as overlapping_pairs_in_booking_db
  from booking_db a join booking_db b
    on a.room = b.room and a.id < b.id and a.during && b.during;

\echo ''
\echo 'The last two counts are the whole example. booking_db cannot report a'
\echo 'number other than 0 - not because nobody tried, but because the'
\echo 'storage engine refused. booking_app reports whatever the race produced'
\echo 'this time, and both callers were told they succeeded.'
