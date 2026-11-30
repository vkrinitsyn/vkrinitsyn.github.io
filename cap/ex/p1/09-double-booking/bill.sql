-- 09-double-booking/bill.sql - what a year of no constraint costs.
--
-- Illustrative. The rule, written as the query it should never have needed to
-- be. Then the bill, and then the thing nobody expects: the rule still cannot
-- be declared.
--
-- Run: psql -f setup.sql -f bill.sql

\set ON_ERROR_STOP on

\echo '=== 1. the rule, as a report ==='

-- Every pair of bookings that overlaps. On a table with the exclusion
-- constraint this query cannot return a row - that is what the constraint
-- means. Here it is a damage report.
create temp view clash as
select
    a.room,
    a.id            as id_a,
    a.guest         as guest_a,
    a.during        as slot_a,
    a.confirmed     as confirmed_a,
    a.paid_cents    as paid_a,
    b.id            as id_b,
    b.guest         as guest_b,
    b.during        as slot_b,
    b.confirmed     as confirmed_b,
    b.paid_cents    as paid_b,
    a.during * b.during as both_promised
  from booking a
  join booking b
    on a.room = b.room and a.id < b.id and a.during && b.during;

select room, guest_a, guest_b, both_promised, paid_a, paid_b
  from clash order by lower(both_promised);

\echo ''
\echo '=== 2. the bill ==='

select
    count(*)                                        as clashing_pairs,
    count(distinct room)                            as rooms_affected,
    sum(least(paid_a, paid_b))                      as refund_floor_cents,
    sum(paid_a + paid_b)                            as revenue_at_risk_cents,
    sum(upper(both_promised) - lower(both_promised)) as time_sold_twice
  from clash;

\echo ''
\echo 'refund_floor_cents is the cheapest possible outcome: refund the lower'
\echo 'of each pair and nobody escalates. revenue_at_risk_cents is what is'
\echo 'owed if every affected customer asks for their money back, which is'
\echo 'what happens when two parties arrive at one door.'

\echo ''
\echo '=== 3. who was first, and why it does not help ==='

select
    room,
    guest_a, confirmed_a,
    guest_b, confirmed_b,
    case when confirmed_a < confirmed_b then guest_a else guest_b end
        as confirmed_first,
    age(greatest(confirmed_a, confirmed_b),
        least(confirmed_a, confirmed_b))            as apart
  from clash order by lower(both_promised);

\echo ''
\echo 'There IS an order - confirmed_at differs - and it settles nothing.'
\echo 'The later booking is as paid as the earlier one and its holder has a'
\echo 'confirmation e-mail. "First confirmed wins" is a policy somebody has'
\echo 'to decide and then defend to the customer who lost; it is not a fact'
\echo 'the data hands you. A constraint would have made the second one a'
\echo 'refusal at the moment it was requested, when it cost nothing.'

\echo ''
\echo '=== 4. and the rule still cannot be declared ==='

\set ON_ERROR_STOP off

create extension if not exists btree_gist;
alter table booking add constraint booking_no_overlap
    exclude using gist (room with =, during with &&);

\echo '  ERROR 23P01: PostgreSQL will not declare something that is false.'
\echo '  Every clash above has to be resolved - cancelled, moved, refunded,'
\echo '  argued about - BEFORE the rule can be turned on. And until it is'
\echo '  on, more clashes arrive.'
\echo ''
\echo '  That is the compounding part of the bill, and ../07-override/ has'
\echo '  the two honest ways out: clean the data, or narrow the rule so'
\echo '  every row is inside it.'

\set ON_ERROR_STOP on

\echo ''
\echo '=== 5. the comparison ==='

select
    'declared on day one'                       as option,
    1                                           as lines_of_ddl,
    0                                           as customers_to_call,
    0                                           as cents_to_refund,
    '23P01, at the moment of the request'       as what_the_caller_sees
union all
select
    'declared after a year',
    1,
    (select count(*) * 2 from clash),
    (select sum(least(paid_a, paid_b)) from clash),
    'a confirmation, and then a phone call';

\echo ''
\echo 'Same one line of DDL either way. The difference is when it was'
\echo 'written, and chapter 09 point is that the comparison is not close.'
