-- The operator's side of the practice, and the limit beside it. Run against the
-- database the history table lives in, with the table named:
--
--   psql -v hist=sge_history -f clear.sql
--
-- Nothing here is destructive except the last statement, which is commented out
-- and says why.

\set ON_ERROR_STOP on

\echo '-- the history as it stands: type, version, checksum, times'
select target, source_type, version, source, ok, checksum, times
  from :hist
 order by source_type, version;

\echo '-- the practice: clear the checksum of the repeatable script R1'
-- A NULL checksum is read as the empty string, which no file can match, so the
-- next migrate treats R1__fn.sql as changed and deploys what the file now
-- holds. The row is then updated in place: the checksum is written back and
-- times goes up by one.
update :hist
   set checksum = null
 where source_type = 'R' and version = '1';

\echo '-- the same statement against the versioned script V1'
-- This one is accepted by the database and does nothing at all for the run.
-- V and P are decided by the row's existence, not by its digest: with
-- checksum=false the script is passed over in silence, with checksum=true the
-- run stops with SGE-E305. Either way the file is not deployed.
update :hist
   set checksum = null
 where source_type = 'V' and version = '1';

\echo '-- what would actually re-run V1, and why it is not run here'
-- Removing the row is the only thing that makes a versioned script run again,
-- and it is a different act from clearing a digest: it drops the record that
-- the script ever ran. Left commented deliberately.
-- delete from :hist where source_type = 'V' and version = '1';
