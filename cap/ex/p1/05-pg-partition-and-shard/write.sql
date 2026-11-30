-- 05-pg-partition-and-shard/write.sql - one row, for pgbench or by hand.
--
--   psql -v tenant=7 -f write.sql
\set ON_ERROR_STOP on
\if :{?tenant} \else \set tenant 1 \endif

insert into invoice (tenant_id, id, issued, amount)
values (:tenant,
        (random() * 1000000000)::bigint,
        '2026-09-01'::timestamptz + (random() * 80 || ' days')::interval,
        (random() * 100000)::bigint);

-- The engine's answer: which child holds the rows this tenant just wrote.
select tableoid::regclass as child_table, count(*) as rows
  from invoice where tenant_id = :tenant
 group by 1 order by 1;
