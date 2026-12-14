-- The two tables the gate is read over. Both the same on every node, both
-- registered for reconciliation with repair on, because a gate asserted
-- against a table reconciliation was never going to touch proves nothing.
--
-- Lifted from yt-cluster-lite/tests/topology/86_schema_block.sh, which creates
-- exactly this pair and registers both with `recon=repair; recon_rows=1`.
-- Run on every node.

drop table if exists sb_t;
create table sb_t (id bigint primary key, v text);

drop table if exists sb_ok;
create table sb_ok (id bigint primary key, v text);

-- Registering a table is the operator tool's job: the configuration row holds
-- an encoded value, and this book never spells one by hand. In the repository
-- the helper is `register_table public.sb_t "$CFG"` where
--
--   CFG=$(ytctl --encode-table-cfg 'recon=repair; recon_rows=1' | tail -1)
--
-- yt-cluster-lite/tests/it_init.sql is the reference for the rows a fresh node
-- needs before any of this.

-- The seed. A table with no rows also reports "nothing to compare", and the
-- two answers are worth telling apart, so both tables get three rows through
-- the cluster write path from the leader.
begin;
insert into sb_t values (1, 'base-1');
insert into sb_ok values (1, 'base-1');
select yt_complete(true);
commit;

begin;
insert into sb_t values (2, 'base-2');
insert into sb_ok values (2, 'base-2');
select yt_complete(true);
commit;

begin;
insert into sb_t values (3, 'base-3');
insert into sb_ok values (3, 'base-3');
select yt_complete(true);
commit;
