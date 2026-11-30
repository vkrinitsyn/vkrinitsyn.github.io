-- 15-write-skew-across-nodes/reset.sql - back to two doctors on call.
--
-- Called between rounds, so each round starts from the same state and the
-- rounds can be compared with each other.
--
-- It deliberately does NOT set ON_ERROR_STOP: cure.sql includes this file
-- between sections where an error is the expected result, and a \set here
-- would quietly override the caller's choice for everything after it.
--
-- `delete` rather than `truncate`, because a delete replicates as ordinary
-- row changes and whether a truncate crosses the extension's boundary is a
-- question this example does not need to answer.
--
-- Run: psql -f reset.sql

delete from on_call;
insert into on_call (doctor, shift, on_call) values
    ('alice', 'night', true),
    ('bob',   'night', true),
    ('carol', 'day',   true);

insert into shift_cover (shift, on_call, min_cover) values ('night', 2, 1)
on conflict (shift) do update
   set on_call = excluded.on_call,
       min_cover = excluded.min_cover,
       last_by = null;

select 'on_call'                                   as shape,
       count(*) filter (where on_call)             as night_cover
  from on_call
 where shift = 'night'
union all
select 'shift_cover', on_call from shift_cover where shift = 'night';
