-- 09-double-booking/setup.sql - a year of bookings, with the damage in it.
--
-- Illustrative. ../07-exclusion/ races two sessions and shows the constraint
-- refusing. This is the other end: a table that has been running without the
-- constraint for a year, and the question of what is owed.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

drop table if exists booking;
drop table if exists room;

create table room (
    name      text primary key,
    seats     integer not null,
    rate_cents bigint not null
);

create table booking (
    id       bigint generated always as identity primary key,
    room     text not null references room(name),
    during   tstzrange not null,
    guest    text not null,
    confirmed timestamptz not null,
    paid_cents bigint not null
);

insert into room values
  ('mercury', 8,  6000),
  ('venus',  20, 15000),
  ('earth',  60, 40000);

-- A year of ordinary bookings, mostly fine. generate_series lays down one
-- booking per working day per room, non-overlapping.
insert into booking (room, during, guest, confirmed, paid_cents)
select
    r.name,
    tstzrange(d + time '09:00', d + time '11:00'),
    'team-' || to_char(d, 'MMDD'),
    d - interval '7 days',
    r.rate_cents
  from room r,
       generate_series('2026-01-05'::date, '2026-12-18'::date,
                       interval '1 day') d
 where extract(isodow from d) <= 5;

-- And the damage. Each clash is derived from a booking that already exists,
-- shifted an hour later, so it is certainly on the same day, certainly in
-- the same room, and certainly overlapping. Every 70th booking gets a twin:
-- a race that nothing refused, both confirmed, both paid.
insert into booking (room, during, guest, confirmed, paid_cents)
select
    b.room,
    tstzrange(lower(b.during) + interval '1 hour',
              upper(b.during) + interval '1 hour'),
    'clash-' || b.id,
    b.confirmed + interval '1 day',
    b.paid_cents
  from (select *, row_number() over (order by id) as rn from booking) b
 where b.rn % 70 = 13;

select
    (select count(*) from booking)              as bookings,
    (select count(*) from room)                 as rooms,
    (select sum(paid_cents) from booking)       as revenue_cents,
    (select count(*) from booking where guest like 'clash-%') as clashes_seeded;

\echo ''
\echo 'A year of bookings. Nothing in that summary says anything is wrong -'
\echo 'revenue is up, the room count is right, and the system has never'
\echo 'raised an error. The clashes_seeded column is there because this is a'
\echo 'constructed example; on a real table nothing tells you the number and'
\echo 'bill.sql is how you find it out.'
