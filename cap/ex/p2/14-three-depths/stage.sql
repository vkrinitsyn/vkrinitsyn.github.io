-- 14-three-depths: one difference per depth, each staged on ONE node.
--
-- Run each block on the single node named in its header, not everywhere. The
-- whole example is that the three differences are found at three different
-- depths, so staging them all on every node would find nothing.
--
-- unstage.sql undoes every block.

-- ---------------------------------------------------------------------------
-- A. caught by a SNAPSHOT: a table one node alone has.
--    Run on the drifted node only.
-- ---------------------------------------------------------------------------
create table sw_only_one (x int);

-- ---------------------------------------------------------------------------
-- B. caught by a DUMP and by nothing shallower: an index.
--    Run on the drifted node only. `sw_t (id int primary key, v text)` must
--    exist on every node first - see the header of depths.sh.
-- ---------------------------------------------------------------------------
create index sw_one_ix on sw_t (v);

-- ---------------------------------------------------------------------------
-- C. caught by a DUMP and by nothing shallower: a function body.
--    The first statement on EVERY node, the second on the drifted node only.
-- ---------------------------------------------------------------------------
-- every node:
create or replace function sw_fn() returns int language sql as 'select 1';
-- the drifted node only:
create or replace function sw_fn() returns int language sql as 'select 2';

-- ---------------------------------------------------------------------------
-- D. caught by a PLAN, and by neither of the other two: a node whose database
--    makes the script do something else.
--    Run on the drifted node only, with V97_1__cn.sql in the script source.
-- ---------------------------------------------------------------------------
alter table sw_t add column cn int;
