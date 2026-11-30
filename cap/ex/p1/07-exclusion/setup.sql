-- 07-exclusion/setup.sql - two booking tables, identical but for the rule.
--
-- Illustrative. Run before each round.
--
--   booking_app  - no rule. The application checks for overlaps.
--   booking_db   - the same columns, with an exclusion constraint.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

create extension if not exists btree_gist;

drop table if exists booking_app;
drop table if exists booking_db;

create table booking_app (
    id      bigint generated always as identity primary key,
    room    text not null,
    during  tstzrange not null,
    guest   text not null
);

create table booking_db (
    id      bigint generated always as identity primary key,
    room    text not null,
    during  tstzrange not null,
    guest   text not null,
    constraint booking_db_no_overlap
        exclude using gist (room with =, during with &&)
);

-- One booking already in place on each, so the overlap is with something real.
insert into booking_app (room, during, guest) values
    ('mercury', tstzrange('2026-12-01 09:00+00', '2026-12-01 10:00+00'),
     'already here');
insert into booking_db (room, during, guest) values
    ('mercury', tstzrange('2026-12-01 09:00+00', '2026-12-01 10:00+00'),
     'already here');

select 'booking_app' as "table", count(*) as rows from booking_app
union all
select 'booking_db', count(*) from booking_db;

\echo 'ready: one booking on mercury, 09:00-10:00 UTC, on both tables'
