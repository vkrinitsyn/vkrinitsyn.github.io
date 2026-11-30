-- 13-roster-rows/roster.sql - the roster, and the four questions.
--
-- Illustrative: needs a cluster. Run on EVERY node and compare - that
-- comparison is most of the point, because the roster is a cluster-wide list
-- and not a local opinion.
--
-- The chapter keeps four questions apart:
--
--   Is this node a member?       a row in the roster          module N
--   Can we reach it right now?   the ping                     live status
--   May it vote?                 the roster, and its position module N + status
--   Does a write wait for it?    the per-table level, state   module A + status
--
-- Two of the four are answerable from configuration rows alone, and this file
-- answers those two exactly. The other two need the live status, and the file
-- prints it raw rather than pretending to parse fields this book does not
-- document. That split is not a shortcoming of the example: it is the reason
-- the chapter keeps the questions apart.
--
-- Run: psql -f roster.sql

\set ON_ERROR_STOP on
\pset null '-'

\echo '=== module N: the roster. One row is one member. ==='
\echo ''

-- <uuid> = host:port[;mac;descr]
create temporary view roster as
select x.name                                   as uuid,
       split_part(x.value, ';', 1)               as endpoint,
       nullif(split_part(x.value, ';', 2), '')   as mac,
       nullif(split_part(x.value, ';', 3), '')   as descr
  from json_to_recordset(yt_info('N'))
       as x(name text, module text, value text);

select uuid, endpoint, mac, descr from roster order by endpoint;

\echo ''
\echo '=== the denominator, and what it takes to elect ==='
\echo ''
-- One query, and it is the number every other chapter's arithmetic rests on.
-- A Spare has a row and is not counted for quorum, so the roster row count is
-- an upper bound on the denominator rather than the denominator itself - see
-- the status section below for which of these are Spares right now.

select count(*)                      as roster_rows,
       count(*) / 2 + 1              as majority_if_none_are_spares,
       count(*) - (count(*) / 2 + 1) as can_lose,
       case when count(*) % 2 = 0
            then 'EVEN - a half-and-half split elects nobody'
            else 'odd' end           as shape
  from roster;

\echo ''
\echo '=== module J: joins waiting for an operator ==='
\echo ''
-- A node that presents itself is Unconfirmed: it is not in the roster, it
-- does not vote, it is not counted, and it waits. If a row appears here and
-- not in N, that is the whole of what Unconfirmed means.

select x.name                      as uuid,
       x.value                     as presented,
       case when exists (select 1 from roster r where r.uuid = x.name)
            then 'ALREADY A MEMBER - look again'
            else 'waiting for approval' end as reading
  from json_to_recordset(yt_info('J'))
       as x(name text, module text, value text)
 order by 1;

\echo ''
\echo '=== am I in my own roster? ==='
\echo ''
-- current_setting is the node name out of the configuration file of chapter
-- 11; the roster is the cluster's list. A node whose own uuid is missing from
-- the list it is serving is the single most useful thing this file can find,
-- and it has nothing to do with reachability.

select current_setting('yt.node', true)                  as i_am,
       exists (select 1 from roster r
                where r.uuid = current_setting('yt.node', true))
                                                         as in_the_roster;

\echo ''
\echo '=== the live status, printed as it comes back ==='
\echo ''
-- The two questions configuration cannot answer. Which field carries the
-- state, the position and the Backup/Reserve names depends on the build, so
-- nothing here is parsed: read it, and map it to the two remaining questions
-- by hand. `rank` is in this payload and is reserved - the field ships frozen
-- with its live computation behind two configuration gates that default off.

select x.name, x.module, x.value
  from json_to_recordset(yt_info('E'))
       as x(name text, module text, value text)
 order by 2, 1;

\echo ''
\echo '=== the digest, for comparing nodes ==='
\echo ''
-- Run this on every node. The roster is a cluster-wide list, so every node
-- should print the same digest. A node printing a different one is holding a
-- different denominator, which is the whole subject of
-- ex/p1/13-minority-cannot-elect.

select current_setting('yt.node', true)                  as node,
       count(*)                                          as rows,
       md5(string_agg(uuid || '=' || endpoint, ',' order by uuid))
                                                         as roster_digest
  from roster;
