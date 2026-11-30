-- 09-the-refusal/check.sql - exactly one claim per seat.
--
-- Illustrative. Run after a round of claim.sql.
--
-- Run: psql -f check.sql

\set ON_ERROR_STOP on

select c.seat_id, c.who, s.taken
  from seat_claim c join seat s on s.id = c.seat_id
 order by c.id;

select
    (select count(*) from seat_claim)                        as claims,
    (select count(distinct seat_id) from seat_claim)          as seats_claimed,
    (select count(*) from seat where taken)                   as seats_taken,
    case
      when (select count(*) from seat_claim)
         > (select count(distinct seat_id) from seat_claim)
        then 'DOUBLE CLAIM: a seat was claimed twice'
      when (select count(*) from seat_claim)
        <> (select count(*) from seat where taken)
        then 'INCONSISTENT: a claim without a taken seat, or the reverse'
      else 'correct'
    end                                                       as verdict;

\echo ''
\echo 'The verdict should be "correct" with one claim, because one of the two'
\echo 'sessions was refused. The refusal is the reason this line reads'
\echo 'correct - not the absence of a conflict, which there certainly was.'
\echo ''
\echo 'Compare with the same schedule at READ COMMITTED, which is'
\echo '../../p1/06-lost-update/ at iso=rc: both sessions commit, both are'
\echo 'told they succeeded, and this verdict reads DOUBLE CLAIM. Same'
\echo 'application code. The difference is whether anything refused.'
