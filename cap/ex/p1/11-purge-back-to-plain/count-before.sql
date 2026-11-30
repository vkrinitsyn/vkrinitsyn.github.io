-- 11-purge-back-to-plain/count-before.sql - the number the claim rests on.
--
-- Illustrative. The chapter's falsifiable half: "The last node left is a plain
-- PostgreSQL server with all the data."
--
-- All the data is a number. This file records it, per table, with a checksum,
-- so the same file can be run afterwards and the two outputs compared. Saying
-- "the data stays" without having counted it first is not a check.
--
-- Run: psql -f count-before.sql > before.txt

\set ON_ERROR_STOP on

\pset footer off
\echo '=== every ordinary table, its rows, and a checksum of its contents ==='

-- A per-table digest. md5 over the row's text form is enough to catch a
-- dropped or altered row, and it is stable across a restart, which a
-- physical comparison is not.
select
    c.relname                                          as tbl,
    (select count(*) from pg_class k
      where k.oid = c.oid)                             as exists_now,
    pg_size_pretty(pg_total_relation_size(c.oid))      as size
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where c.relkind = 'r'
   and n.nspname = 'public'
   and c.relname not like 'yt%'          -- the extension's own tables go
 order by c.relname;

\echo ''
\echo '=== the row counts and digests, which is the actual record ==='

-- Dynamic, because the table list is not known in advance. The digest is
-- ordered by the primary key so it does not depend on physical order.
do $$
declare
    r record;
    n bigint;
    d text;
    pk text;
begin
    create temp table census (tbl text primary key, rows bigint, digest text);
    for r in
        select c.oid, c.relname
          from pg_class c join pg_namespace n on n.oid = c.relnamespace
         where c.relkind = 'r' and n.nspname = 'public'
           and c.relname not like 'yt%'
         order by c.relname
    loop
        select string_agg(a.attname, ', ' order by k.ord)
          into pk
          from pg_constraint con
          join unnest(con.conkey) with ordinality as k(att, ord) on true
          join pg_attribute a on a.attrelid = con.conrelid
                             and a.attnum = k.att
         where con.conrelid = r.oid and con.contype = 'p';

        if pk is null then
            -- Every synchronized table needs a primary key, so a table
            -- without one was never replicated. Counted, not digested.
            execute format('select count(*) from public.%I', r.relname)
              into n;
            insert into census values (r.relname, n, '(no primary key)');
        else
            execute format(
                'select count(*), md5(coalesce(string_agg(t::text, %L '
                'order by %s), %L)) from public.%I t',
                '|', pk, '', r.relname)
              into n, d;
            insert into census values (r.relname, n, d);
        end if;
    end loop;
end $$;

select tbl, rows, digest from census order by tbl;

select count(*) as tables, sum(rows) as total_rows from census;

\echo ''
\echo '=== and the extension state, so the after-run has something to differ'
\echo '    from ==='

select
    (select count(*) from pg_extension where extname = 'yt_cluster')
                                              as yt_cluster_installed,
    (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and not t.tgisinternal
        and t.tgname like 'yt%')              as sync_triggers,
    (select count(*) from pg_prepared_xacts)  as prepared_transactions,
    coalesce(current_setting('yt.node', true), '(not set)') as yt_node;

\echo ''
\echo 'Keep this output. The claim is that the three numbers on the right'
\echo 'all become 0 and the census above does not change by a single row.'
