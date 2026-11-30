-- 11-paused-node/write-and-watch.sql - one write, labelled with the phase.
--
-- Illustrative: needs a cluster of at least three nodes.
--
-- Run on each node, in each phase:
--   psql -h nodeN -v who=nodeN -v phase=before -f write-and-watch.sql
--   psql -h nodeN -v who=nodeN -v phase=during -f write-and-watch.sql
--   psql -h nodeN -v who=nodeN -v phase=after  -f write-and-watch.sql

\set ON_ERROR_STOP on
\if :{?who}   \else \set who 'somewhere' \endif
\if :{?phase} \else \set phase 'unknown' \endif

create table if not exists pulse (
    id      bigint generated always as identity primary key,
    node    text not null,
    phase   text not null,
    at      timestamptz not null default now()
);

insert into pulse (node, phase) values (:'who', :'phase')
  returning id, node, phase, at;

-- This node's view of the roster and its own state. The one line to read is
-- what this node thinks it is.
select x.name, x.value
  from json_to_recordset(yt_info('E')) as x(name text, value text)
 order by x.name;

select
    :'who'                                    as node,
    coalesce(current_setting('yt.node', true), '(not set)') as yt_node,
    count(*)                                  as pulse_rows_visible,
    count(*) filter (where phase = 'before')  as before_rows,
    count(*) filter (where phase = 'during')  as during_rows,
    count(*) filter (where phase = 'after')   as after_rows
  from pulse;
