-- 07-four-kinds/application-version.sql - the same six rules, moved out.
--
-- Illustrative. The chapter's table has a column called "The application
-- version". This file is that column, written out, so the comparison is code
-- against code rather than code against a sentence.
--
-- These are plpgsql functions only so that they can sit in the same file as
-- the schema and be read together. Nothing changes if you imagine them in
-- Java, Go or Python; the window is in the same place either way, and in a
-- real service it is wider, because each statement is a separate round trip.
--
-- Every window is marked. Count the markers.
--
-- Run: psql -f schema.sql -f application-version.sql

\set ON_ERROR_STOP on
set search_path = fourkinds, public;

-- Tables without the rules, so the application can be the only enforcement.
create table account_u    (id bigserial primary key, email text not null);
create table permission_u (id bigserial primary key,
                           membership_id bigint not null, verb text not null);
create table stock_u      (sku text primary key, qty integer not null);
create table booking_u    (id bigserial primary key, room text not null,
                           during tstzrange not null, guest text not null);
create table invoice_u    (invoice_no bigint, account_id bigint not null,
                           cents bigint not null);
create table fleet_u      (id bigserial primary key, fleet_id bigint not null,
                           version text not null,
                           active boolean not null default false);
create table app_counter  (name text primary key, value bigint not null);
insert into app_counter values ('invoice_no', 0);


-- RULE 1. An e-mail address identifies one account.
create function app_create_account(p_email text) returns bigint as $$
declare v_id bigint;
begin
    perform 1 from account_u where lower(email) = lower(p_email);
    if found then
        raise exception 'e-mail already registered';
    end if;
    -- >>> WINDOW 1 <<< another caller may insert p_email right here
    insert into account_u (email) values (p_email) returning id into v_id;
    return v_id;
end $$ language plpgsql;


-- RULE 2. A permission belongs to a membership that exists.
create function app_grant(p_membership bigint, p_verb text) returns void as $$
begin
    perform 1 from membership where id = p_membership;
    if not found then
        raise exception 'no such membership';
    end if;
    -- >>> WINDOW 2 <<< the membership may be deleted right here
    insert into permission_u (membership_id, verb)
        values (p_membership, p_verb);
end $$ language plpgsql;


-- RULE 3. A quantity is not negative.
create function app_take(p_sku text, p_n integer) returns integer as $$
declare v_qty integer;
begin
    if p_n <= 0 then
        raise exception 'nothing to take';       -- validating the input
    end if;
    select qty into v_qty from stock_u where sku = p_sku;
    if v_qty is null then
        raise exception 'no such sku';
    end if;
    if v_qty < p_n then
        raise exception 'not enough stock';      -- validating the decrement
    end if;
    -- >>> WINDOW 3 <<< a concurrent caller may take the same stock here,
    --                  and each decrement is valid on its own
    update stock_u set qty = v_qty - p_n where sku = p_sku;
    return v_qty - p_n;
end $$ language plpgsql;


-- RULE 4. Two bookings of one room do not overlap.
create function app_book(p_room text, p_during tstzrange, p_guest text)
returns bigint as $$
declare v_id bigint;
begin
    perform 1 from booking_u
     where room = p_room and during && p_during;
    if found then
        raise exception 'room is taken';
    end if;
    -- >>> WINDOW 4 <<< the overlapping booking arrives right here.
    -- To close this without the database's help the function would have to
    -- read every potentially conflicting row AND stop anyone else inserting
    -- one while it decides. There is no way to write that in application
    -- code. What is written above is something that is usually right.
    insert into booking_u (room, during, guest)
        values (p_room, p_during, p_guest) returning id into v_id;
    return v_id;
end $$ language plpgsql;


-- RULE 5. An invoice number is used once.
create function app_invoice(p_account bigint, p_cents bigint)
returns bigint as $$
declare v_no bigint;
begin
    select value + 1 into v_no from app_counter where name = 'invoice_no';
    -- >>> WINDOW 5a <<< a concurrent caller reads the same value here
    update app_counter set value = v_no where name = 'invoice_no';
    -- >>> WINDOW 5b <<< and if THIS transaction rolls back, the number is
    --                   reused - which is why a sequence is not a counter
    insert into invoice_u (invoice_no, account_id, cents)
        values (v_no, p_account, p_cents);
    return v_no;
end $$ language plpgsql;


-- RULE 6. Exactly one active version per fleet.
create function app_activate(p_fleet bigint, p_version text)
returns void as $$
begin
    update fleet_u set active = false where fleet_id = p_fleet and active;
    -- >>> WINDOW 6 <<< a crash here leaves the fleet with NO active version,
    --                  and a concurrent activation leaves it with two
    update fleet_u set active = true
     where fleet_id = p_fleet and version = p_version;
end $$ language plpgsql;


----------------------------------------------------------------------
-- The comparison, counted.
----------------------------------------------------------------------
select
    'constraints (schema.sql)'  as "where the rule lives",
    count(*)                    as declarations
from pg_constraint
where connamespace = 'fourkinds'::regnamespace
  and contype in ('u', 'p', 'f', 'c', 'x')
union all
select
    'unique indexes (schema.sql)',
    count(*)
from pg_indexes
where schemaname = 'fourkinds'
  and indexdef like 'CREATE UNIQUE INDEX%'
union all
select
    'functions (this file)',
    count(*)
from pg_proc
where pronamespace = 'fourkinds'::regnamespace
  and proname like 'app\_%';

select
    proname                                           as "function",
    length(prosrc) - length(replace(prosrc, E'\n', ''))
        + 1                                           as lines,
    (length(prosrc) - length(replace(prosrc, '>>> WINDOW', '')))
        / length('>>> WINDOW')                        as windows
from pg_proc
where pronamespace = 'fourkinds'::regnamespace
  and proname like 'app\_%'
order by proname;

\echo ''
\echo 'Each function is longer than the constraint it replaces, is enforced'
\echo 'only for callers that use it, and contains at least one window that'
\echo 'cannot be closed from inside it. The rule did not move. Only the'
\echo 'guarantee did.'
