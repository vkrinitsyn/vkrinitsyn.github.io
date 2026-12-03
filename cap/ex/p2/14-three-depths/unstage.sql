-- 14-three-depths: undo every block of stage.sql.
--
-- Each `drop ... if exists`, so running it on a node that was never drifted is
-- harmless. Run it on every node to be sure nothing is left behind, then run
-- one more check row of each kind: all three must come back yt:same.

drop table if exists sw_only_one;              -- block A
drop index if exists sw_one_ix;                -- block B
drop function if exists sw_fn();               -- block C, both halves
alter table sw_t drop column if exists cn;     -- block D

-- the three checks that say it is clean again, one at a time:
--   insert into public.sge_history (source, source_type, version, msg)
--   values ('check', 'Y', '0', 'yt:snapshot') returning id;
--   ... 'yt:dump' ...
--   ... '97.1', 'yt:plan' ...
