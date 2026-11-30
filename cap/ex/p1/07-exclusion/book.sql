-- 07-exclusion/book.sql - one booking attempt, run twice at once.
--
-- Illustrative. Run this in BOTH terminals with the same -v table=... value
-- and different -v guest=... values. The two slots overlap each other but
-- neither overlaps the booking setup.sql already made, so the only conflict
-- possible is between the two of you.
--
--   -v table=booking_app   the application checks, then inserts
--   -v table=booking_db    the same, against the exclusion constraint
--
-- Order: bring terminal 1 to its prompt, then terminal 2 to its prompt, then
-- release terminal 1, then terminal 2.
\set ON_ERROR_STOP off
\if :{?table} \else \set table booking_app \endif
\if :{?guest} \else \set guest 'someone' \endif
\if :{?slot}  \else \set slot  '[2026-12-01 11:00+00,2026-12-01 12:00+00)' \endif

begin;

-- THE CHECK. Every application-side version of this rule starts here, and
-- this query is as good as the query can be: it uses the overlap operator,
-- not a pair of comparisons, so it is correct about the boundaries.
select id, guest, during
  from :table
 where room = 'mercury'
   and during && :'slot'::tstzrange;

\echo '--- if the result above is empty, the application proceeds ---'

\prompt 'bring the other session to this point, then press enter: ' go

-- THE ACT.
insert into :table (room, during, guest)
values ('mercury', :'slot'::tstzrange, :'guest');

commit;

\echo ''
\echo 'this session is done - read the lines above:'
\echo '  INSERT 0 1 then COMMIT   = it believes it booked the room'
\echo '  ERROR  23P01             = the constraint refused it'
