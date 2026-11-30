-- 08-same-read-twice/setup.sql - one event, twelve seats, four uses.
--
-- Illustrative. The chapter's sharpest version of the rule: the property
-- belongs to the use, not to the query. One query - SELECT seats_left FROM
-- event WHERE id = 42 - and four things done with its answer.
--
-- Run: psql -f setup.sql

\set ON_ERROR_STOP on

drop table if exists booking;
drop table if exists event;

create table event (
    id          bigint primary key,
    name        text not null,
    seats_total integer not null,
    seats_left  integer not null,
    constraint event_seats_left_sane
        check (seats_left >= 0 and seats_left <= seats_total)
);

create table booking (
    id       bigint generated always as identity primary key,
    event_id bigint not null references event(id),
    who      text not null,
    at       timestamptz not null default now()
);

insert into event values (42, 'the only show', 12, 12);

select id, name, seats_total, seats_left from event where id = 42;

\echo 'ready: event 42, twelve seats, none booked'
