-- 02-order: the order a version was applied in, read back out of the history.
--
-- Run this against the database a migration left behind. It is NOT run for
-- the book - the authoring machine has no PostgreSQL - so no output for it is
-- shown anywhere in this directory.
--
--   psql -f order.sql
--
-- `id` is the only thing in the table that records the order. Rows are
-- inserted as the scripts run, so within one version the ids climb in the
-- order the types ran, and `executed_on` is a timestamp that may well be
-- equal across a whole version. Do not sort by it.
--
-- After scripts have no row here at all. That is not an omission in the
-- query: nothing writes one. The history table's own column description
-- promises an `A: After-Migrate` row (sge/src/hl_table.yaml) and no code
-- path writes it, which query 4 is there to show.

\set hist_schema public
\set hist_table  sge_history

\echo
\echo == 1. the order, as the ids record it ==
select id, version, source_type, source, ok, times
  from :"hist_schema".:"hist_table"
 where source <> 'baseline'
 order by id;

\echo
\echo == 2. the same rows, grouped the way the contract reads ==
\echo    P before S, S before V, V before R, D with the S of its version.
select version,
       max(case when source_type = 'P' then source end) as p_file,
       max(case when source_type = 'S' then source end) as s_file,
       max(case when source_type = 'V' then source end) as v_file,
       max(case when source_type = 'R' then source end) as r_file,
       count(case when source_type = 'D' then 1 end)    as d_files
  from :"hist_schema".:"hist_table"
 where source <> 'baseline'
 group by version
 order by version;

\echo
\echo == 3. the id of each type against the id of its version's schema file ==
\echo    A P row below its S row, a V and an R row above it: that is the order.
with s as (
  select version, min(id) as s_id
    from :"hist_schema".:"hist_table"
   where source_type = 'S' and source <> 'baseline'
   group by version
)
select h.version, h.source_type, h.id, s.s_id,
       case when s.s_id is null              then 'no schema file at this version'
            when h.source_type = 'P'
                 and h.id < s.s_id           then 'before the schema file: correct'
            when h.source_type in ('V', 'R')
                 and h.id > s.s_id           then 'after the schema file: correct'
            when h.source_type = 'S'         then 'the schema file'
            else                                  'OUT OF ORDER'
       end as reading
  from :"hist_schema".:"hist_table" h
  left join s on s.version = h.version
 where h.source <> 'baseline'
 order by h.version, h.id;

\echo
\echo == 4. the after scripts, which have no row: this returns nothing ==
select id, source_type, source from :"hist_schema".:"hist_table"
 where source_type in ('A', 'a', ' ')
    or lower(source) like 'after%';
