-- 12-subterm-order/one-key.sql - the third number, under the subterm.
--
-- Illustrative: needs a cluster. Run on two nodes at the same time, with a
-- different tag on each.
--
-- The chapter: "`version` separates the statements inside one transaction -
-- two writes to the same row in the same transaction differ by it, so a
-- sequence on one key lands last-writer-wins."
--
-- The check is for an end state that would mean the statements inside one
-- transaction had been reordered or interleaved with another transaction's.
-- Each session writes three values to the same row, tagged with its own
-- name. Afterwards the row must read `<tag>3` for ONE of the tags, the same
-- tag on every node. Anything else - `a2`, or `a3` on one node and `b3` on
-- another - contradicts the chapter.
--
-- Run: psql -f one-key.sql -v tag=a

\set ON_ERROR_STOP on
\if :{?tag} \else
  \echo 'STOP: pass -v tag=a on one node and -v tag=b on another'
  \quit
\endif

-- Not ON_ERROR_STOP: one of the two sessions may legitimately be refused,
-- and the refusal is one of the expected outcomes rather than a failure of
-- the example. The three outcomes are in the README.
\set ON_ERROR_STOP off

begin;

update one_key set v = :'tag' || '1' where k = 'x';
select pg_sleep(0.4);               -- hold it open, so the other one overlaps
update one_key set v = :'tag' || '2' where k = 'x';
select pg_sleep(0.4);
update one_key set v = :'tag' || '3' where k = 'x';

-- What this session can see of its own writes before anyone else can.
select :'tag' as tag, v as what_i_will_commit from one_key where k = 'x';

commit;

\set ON_ERROR_STOP on

\echo ''
\echo 'Now read the row on EVERY node:'
\echo ''

select current_setting('yt.node', true)  as node,
       k,
       v,
       case
         when v like '%3' then 'a complete transaction landed'
         when v in ('a1','a2','b1','b2')
              then 'PARTIAL - half a transaction is visible'
         when v = 'initial' then 'neither committed'
         else 'unexpected'
       end                               as verdict
  from one_key
 where k = 'x';
