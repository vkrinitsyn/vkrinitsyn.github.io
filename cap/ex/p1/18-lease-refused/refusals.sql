-- 18-lease-refused/refusals.sql - the lease decision, computed from the
-- live catalogue instead of from a reading of the chapter.
--
-- Illustrative: needs a cluster node. Nothing here was run for the book.
--
-- eligible.py encodes the chapter's rules in Python and runs them over
-- chapter 17's schema. This encodes the same rules in SQL and runs them over
-- whatever schema is actually in front of you, which is the version an
-- operator can use. Two independent implementations of one piece of prose
-- is also a check on the reading: they agree on chapter 17's seven tables,
-- and a disagreement would have meant one of them had misread something.
--
-- What it CAN do: name the three inputs the rules need - statement type, key
-- type, effective level - read two of the three out of the catalogue and the
-- configuration, and say what the rules decide.
--
-- What it CANNOT do, and this is the honest limit of the whole directory:
-- observe a grant. This book documents no read surface for the leader's
-- lease registry. So nothing here can confirm that a lease exists, and
-- nothing here can confirm that one does not. Every verdict below is the
-- RULES' verdict and not the cluster's.
--
-- Run: psql -f refusals.sql -v below=<encoded level with sc off> \
--                           -v sc_on=<encoded level with sc on>

\set ON_ERROR_STOP on
\pset null '-'

\if :{?below} \else
  \echo 'STOP: pass -v below=<an encoded level with sequential consistency off>'
  \quit
\endif
\if :{?sc_on} \else
  \echo 'STOP: pass -v sc_on=<an encoded level with sequential consistency on>'
  \quit
\endif

\echo ''
\echo '=== 0. three tables, one per refusal the chapter names ==='
\echo ''

drop table if exists lease_int;
drop table if exists lease_text;
drop table if exists lease_low;

-- An integer key at sequential consistency `on`. The key type the lease
-- likes best, one level short of the level it needs.
create table lease_int  (id bigint primary key, n bigint not null default 0);

-- A text key, same level. An update here would get a capped set of actual
-- keys rather than a frame, and eligible.py part 4 is the arithmetic on why
-- that is a difference in kind and not in degree.
create table lease_text (sku text   primary key, n bigint not null default 0);

-- Below sequential consistency, where neither kind of lease exists.
create table lease_low  (id bigint primary key, n bigint not null default 0);

insert into lease_int  select generate_series(1, 1000);
insert into lease_text select 'sku-' || generate_series(1, 1000);
insert into lease_low  select generate_series(1, 1000);

insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.lease_int',  :'sc_on'),
            ('A', '.' || current_database() || '.public.lease_text', :'sc_on'),
            ('A', '.' || current_database() || '.public.lease_low',  :'below')
on conflict (module, name) do update set value = excluded.value;

\echo ''
\echo '=== 1. the key type, as the rules classify it ==='
\echo ''
-- This part is genuinely a catalogue question and is the one thing in this
-- file that cannot be got wrong by misreading the chapter. The rules split
-- key types four ways: integer, uuid, text, anything else.

create or replace view lease_keys as
select c.relname                                        as table_name,
       string_agg(t.typname, ',' order by a.attnum)      as key_types,
       case
         when count(*) > 1                  then 'composite'
         when min(t.typname) in ('int2', 'int4', 'int8') then 'int'
         when min(t.typname) = 'uuid'                    then 'uuid'
         when min(t.typname) in ('text', 'varchar', 'bpchar') then 'text'
         else 'other'
       end                                              as key_class
  from pg_class c
  join pg_namespace n  on n.oid = c.relnamespace
  join pg_constraint k on k.conrelid = c.oid and k.contype = 'p'
  join unnest(k.conkey) with ordinality as ck(attnum, ord) on true
  join pg_attribute a  on a.attrelid = c.oid and a.attnum = ck.attnum
  join pg_type t       on t.oid = a.atttypid
 where n.nspname = 'public'
   and c.relkind = 'r'
 group by c.relname;

select * from lease_keys where table_name like 'lease%' order by 1;

\echo ''
\echo 'A composite primary key is not in the statement table of the'
\echo 'chapter at all. This view reports it as `composite` rather than'
\echo 'guessing, and the rules below refuse it for the same reason the'
\echo 'chapter refuses any shape it does not name: a lease designed for'
\echo 'one shape should not be inferred for another.'
\echo ''

\echo '=== 2. the effective level, and the field that gates the key lease ==='
\echo ''
-- Two kinds of lease at two levels: a shard's lease from sequential
-- consistency upwards, the heuristic's key lease only at the third level.
-- So the sequential-consistency field is the gate, and it is read here the
-- same way every other example in this book reads it - through yt_info, not
-- out of the stored row, because chapter 16's own failure case is a row
-- written and never read.

create or replace view lease_levels as
select l.table_name,
       (select string_agg(x.name || '=' || x.value, ' ' order by x.name)
          from json_to_recordset(yt_info('a:' || current_database()
                                         || '.public.' || l.table_name))
               as x(name text, module text, value text)
         where x.name ilike '%sequential%' or x.name ilike '%consist%'
       )                                                as sc_fields,
       (select string_agg(x.name || '=' || x.value, ' ' order by x.name)
          from json_to_recordset(yt_info('a:' || current_database()
                                         || '.public.' || l.table_name))
               as x(name text, module text, value text)
         where x.name ilike '%commit%' or x.name ilike '%node%'
            or x.name ilike '%count%'
       )                                                as commit_fields
  from lease_keys l;

select * from lease_levels where table_name like 'lease%' order by 1;

\echo ''
\echo 'READ THESE FIELD NAMES before trusting anything below. The filter is'
\echo 'a pattern match, and which field carries the third consistency level -'
\echo 'the one above sequential consistency - depends on the build. If the'
\echo 'sc_fields column is empty, the verdicts in section 3 are computed'
\echo 'from an absence and are worthless.'
\echo ''

\echo '=== 3. what the rules decide, per table and per statement ==='
\echo ''
-- The chapter's statement/key table, as a CASE expression. Compare it
-- against eligible.py's what_would_be_leased(), which is the same rules in
-- Python: two implementations, one piece of prose.

select l.table_name,
       l.key_class,
       s.statement,
       case
         when v.sc_fields is null or v.sc_fields !~* 'lease'
           then 'no lease: the key lease needs the third consistency level'
         when s.statement = 'delete'
           then 'no lease: deletes are never leased'
         when s.statement = 'update' and l.key_class = 'int'
           then 'a frame of keys, about 20 s of subterms'
         when s.statement = 'update' and l.key_class in ('uuid', 'text')
           then 'up to 100 actual keys - see eligible.py part 4'
         when s.statement = 'insert' and l.key_class = 'int'
           then 'an estimated block of subterms'
         else 'no lease: not a shape the rules name'
       end                                              as the_rules_say
  from lease_keys l
  join lease_levels v using (table_name)
 cross join (values ('insert'), ('update'), ('delete')) as s(statement)
 where l.table_name like 'lease%'
 order by 1, 3;

\echo ''
\echo '=== 4. the three refusals, as statements ==='
\echo ''
\echo 'Each of these runs normally. That is the point and it is why this'
\echo 'file exists: a refused lease is not an error, it is an absence. The'
\echo 'write succeeds, the check-in happens, and nothing anywhere says a'
\echo 'lease was not granted.'
\echo ''

\echo '-- a delete: never leased, at any level, on any key type'
delete from lease_int where id = 1;

\echo '-- a text key: a capped set at best, and nothing at this level'
update lease_text set n = n + 1 where sku = 'sku-2';

\echo '-- below sequential consistency: neither kind of lease exists here'
update lease_low set n = n + 1 where id = 3;

\echo ''
\echo 'Three statements, three successes, zero information about leases.'
\echo ''
\echo 'What WOULD make this file a measurement, in order of how much work'
\echo 'each one is:'
\echo ''
\echo '  * a read surface for the lease registry on the leader - one'
\echo '    function returning the live grants with their holders, tables'
\echo '    and horizons. The registry exists and is unit-tested, by the'
\echo '    account in the chapter; what is missing is a way to look at it.'
\echo '  * failing that, the check-in cost per statement, which IS'
\echo '    observable in the aggregate: ex/p1/18-three-checkins measures'
\echo '    the difference a lease makes to a transaction, and says in'
\echo '    capitals that it cannot tell a lease that was never granted'
\echo '    from a lease that made no difference.'
\echo ''
\echo 'Until one of those exists, the lease is the one mechanism in this'
\echo 'part of the book that an operator can configure and cannot observe.'
