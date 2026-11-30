-- 09-the-refusal/setup.sql - a table to be refused on.
--
-- Illustrative.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

drop table if exists seat_claim;
drop table if exists seat;

create table seat (
    id     integer primary key,
    taken  boolean not null default false
);

create table seat_claim (
    id      bigint generated always as identity primary key,
    seat_id integer not null references seat(id),
    who     text not null
);

insert into seat (id) select g from generate_series(1, 10) g;

select count(*) as seats, count(*) filter (where taken) as taken from seat;
