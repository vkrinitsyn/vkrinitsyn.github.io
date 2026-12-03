-- 09-row-check - the three columns, on this node's own row.
--
-- Run on: every node, one at a time, and compare the answers. There is no
-- node that can answer for the others: each node's sge_history holds that
-- node's part only (yt-cluster/sge_worker.md section 7), and the CI function
-- yt_sge_rows() reads the table on the node it runs on. rows.sh is this file
-- in a loop.
--
-- Needs: a running cluster whose sge worker has finished a roll of :ver.
-- Nothing here is run for the book.
--
--   psql -v ver=20.0 -f row_check.sql
--
-- The query is the fixture's `row_note`, which is
--
--   select coalesce(script_tag,'') || ' ' || coalesce(checksum,'') || ' ' || size
--     from public.sge_history
--    where target = '<this node's uuid>' and version = '<v>'
--    order by id desc limit 1
--
-- widened into columns an operator can read, and with the uuid left out so
-- that it needs no lookup: a row with a target is a node's own row, and this
-- node has only its own.

\set ON_ERROR_STOP on
\set hist public.sge_history

-- ---------------------------------------------------------------------------
-- the row
-- ---------------------------------------------------------------------------
-- The latest row of this version that has a target. order by id desc limit 1
-- is the fixture's own choice and it matters: a version set back by an
-- operator after a halt has more than one row, and the last one is the one
-- that stands.

select coalesce(script_tag, '')            as script_tag,
       coalesce(checksum, '')              as checksum,
       size,
       msg,
       ok,
       executed_on
  from :hist
 where version = :'ver'
   and coalesce(target, '') <> ''
 order by id desc
 limit 1;

-- ---------------------------------------------------------------------------
-- the same thing as one string, which is what a shell loop compares
-- ---------------------------------------------------------------------------
-- rows.sh collects this line from every node and counts the distinct values.
-- One value means the same scripts everywhere. More than one names the nodes
-- that are elsewhere.

select coalesce(script_tag, '') || ' ' || coalesce(checksum, '') || ' '
       || size
  from :hist
 where version = :'ver'
   and coalesce(target, '') <> ''
 order by id desc
 limit 1;

-- ---------------------------------------------------------------------------
-- what the three columns should look like, so a wrong one is obvious
-- ---------------------------------------------------------------------------
-- An archive roll: script_tag is zip:<name>@<12 hex digits>, checksum is 32
-- hex digits of the same md5, and the first twelve of the checksum are the
-- twelve in the tag. A git roll: script_tag is 40 hex digits (64 for a sha256
-- repository) and checksum and size are the script's, not an archive's -
-- nothing overwrites them, because there is no archive to measure.

select case
         when script_tag like 'zip:%' then 'archive'
         when script_tag ~ '^[0-9a-f]{40}$' then 'git, whole commit'
         when script_tag ~ '^[0-9a-f]{12}$' then 'git, short - a single-node run wrote this'
         when coalesce(script_tag, '') = '' then 'no tag: a plain directory, or none'
         else 'something else: ' || script_tag
       end                                                  as what,
       script_tag like 'zip:%@' || substr(checksum, 1, 12)   as tag_matches_checksum,
       length(coalesce(checksum, ''))                        as checksum_digits,
       size > 0                                              as size_recorded
  from :hist
 where version = :'ver'
   and coalesce(target, '') <> ''
 order by id desc
 limit 1;

-- ---------------------------------------------------------------------------
-- and the operator's own row, which has no target
-- ---------------------------------------------------------------------------
-- yt:done on it means every node finished. yt:failed halted <node>: <reason>
-- means the roll stopped, and chapter 14 is picking it up. The operator's row
-- carries no archive columns: it is the request, not a run.

select id, source, msg, ok
  from :hist
 where version = :'ver'
   and coalesce(target, '') = ''
 order by id;
