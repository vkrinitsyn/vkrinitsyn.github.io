-- 05-pg-partition-and-shard/schema.sql - partitioned by month, placed by tenant.
--
-- Illustrative: the DDL runs on plain PostgreSQL; the placement row needs a
-- cluster and an encoded value from the operator tool.
--
--   psql -v shard="$CFG_SHARD" -f schema.sql

\set ON_ERROR_STOP on

-- The engine's partitioning: which FILE on this machine holds which rows.
drop table if exists invoice cascade;
create table invoice (
    tenant_id  bigint      not null,
    id         bigint      not null,
    issued     timestamptz not null,
    amount     bigint      not null,
    -- PostgreSQL requires the partition key in every unique constraint. That
    -- is the engine's rule, not the cluster's, and it is worth meeting here.
    primary key (tenant_id, id, issued)
) partition by range (issued);

create table invoice_2026_09 partition of invoice
    for values from ('2026-09-01') to ('2026-10-01');
create table invoice_2026_10 partition of invoice
    for values from ('2026-10-01') to ('2026-11-01');
create table invoice_2026_11 partition of invoice
    for values from ('2026-11-01') to ('2026-12-01');

-- The cluster's placement: which MACHINES hold which rows. One row, on the
-- parent, expressed in terms of a column value rather than of a child table -
-- which is why dropping a month later does not disturb it.
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.invoice', :'shard')
on conflict (module, name) do update set value = excluded.value;

-- Read the rule back as the cluster resolves it.
select x.name, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.invoice'))
       as x(name text, module text, value text)
 order by x.name;

-- And the engine's own view of the same table.
select c.relname as child, pg_get_expr(c.relpartbound, c.oid) as holds
  from pg_class p
  join pg_inherits i on i.inhparent = p.oid
  join pg_class c on c.oid = i.inhrelid
 where p.relname = 'invoice'
 order by c.relname;
