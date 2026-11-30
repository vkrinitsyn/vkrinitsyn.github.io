-- 08-same-read-twice/four-uses.sql - the chapter's table, as four statements.
--
-- Illustrative. The same SELECT, four times. Each use is labelled with the
-- trigger it fires and the setting it needs, and the labels are not decoration:
-- the first two are the same screen, and they are where a number on a page is
-- most often mistaken for a promise.
--
-- Run: psql -f setup.sql -f four-uses.sql

\set ON_ERROR_STOP on

\echo '=== USE 1: render a number on a page ========================='
\echo '    trigger: none. Nobody decides - the user does.'
\echo '    setting: eventual. The cheapest read available.'

select
    case
      when seats_left = 0  then 'sold out'
      when seats_left <= 3 then 'hurry - only ' || seats_left || ' left'
      when seats_left <= 10 then 'about ' || seats_left || ' left'
      else seats_left || ' seats left'
    end as on_the_page
  from event where id = 42;

\echo '    An exact 12, an approximate "about 10" and a nudge "only 2 left"'
\echo '    differ in tone, not in correctness class. Not one of them holds'
\echo '    anything.'
\echo ''


\echo '=== USE 2: the same number, with a Book button next to it ===='
\echo '    trigger: still none. The button handler is where the decision'
\echo '             happens, and the handler must not trust the number.'
\echo '    setting: eventual for the display; the write re-decides.'

select
    seats_left                       as shown,
    seats_left > 0                   as button_enabled,
    'nothing is reserved until the confirmation comes back'
                                     as the_contract
  from event where id = 42;

\echo '    This row and the one above are the SAME SCREEN. The difference'
\echo '    between use 2 and use 3 is not the data and not the staleness -'
\echo '    it is whether the application carried the number forward into a'
\echo '    decision.'
\echo ''


\echo '=== USE 3: decide, in application code, whether to book ======'
\echo '    trigger: ONE. The read is an input to a write.'
\echo '    setting: move the decision into the write, or pay for agreement.'

-- The form that fires the trigger, written out so it can be compared:
--
--     SELECT seats_left FROM event WHERE id = 42;    -- reads 12
--     -- the application decides 12 > 0
--     INSERT INTO booking (event_id, who) VALUES (42, 'alice');
--     UPDATE event SET seats_left = 11 WHERE id = 42;   -- 11 from the read
--
-- And the rewrite, which is what this file actually runs. The decision is a
-- predicate on the row being written, evaluated by the node holding it.

begin;
  update event set seats_left = seats_left - 1
   where id = 42 and seats_left > 0;

  -- The number of rows that statement matched IS the decision. Zero means
  -- refused, and there is no reading of a stale value that can make it
  -- wrong.
  insert into booking (event_id, who)
    select 42, 'alice' where exists (
        select 1 from event where id = 42 and seats_left < seats_total);
commit;

select
    (select seats_left from event where id = 42)        as seats_left,
    (select count(*) from booking where event_id = 42)  as bookings;

\echo '    No value was carried out of the database and back in. Nothing'
\echo '    the read said can make this write wrong for one event.'
\echo ''


\echo '=== USE 4: no more bookings than seats, across several nodes =='
\echo '    trigger: TWO. The invariant spans machines.'
\echo '    setting: the per-table setting, and chapter 24 price.'

-- Use 3 is correct because ONE row holds the count and ONE node holds that
-- row. Take the counter away - count the bookings instead, which is the
-- normalised design and the one a reviewer usually prefers - and the
-- invariant now reads rows that may live anywhere.

select
    'bookings < seats_total'                                as invariant,
    (select count(*) from booking where event_id = 42)      as bookings,
    (select seats_total from event where id = 42)           as seats_total,
    'reads many rows, so it is trigger two by construction' as why;

\echo '    This is the difference the chapter draws between an invariant on'
\echo '    the row being written - free - and one that must read other rows'
\echo '    elsewhere. Chapter 07 isolation table is where the line falls,'
\echo '    and the denormalised counter in use 3 is how the near side is'
\echo '    bought: one row, one node, one decision.'
\echo ''
\echo 'Four uses. One query. The trigger changed twice and the SQL did not.'
