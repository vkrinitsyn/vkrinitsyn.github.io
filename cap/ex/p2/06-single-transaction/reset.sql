-- 06-single-transaction - back to nothing.
--
-- Every pass of run.sh records a row in sge_history, and a V file is recorded
-- once, so a second run of the directory needs both the schema and those rows
-- gone. The `baseline` row is left alone: sge writes it when it first sees a
-- database and it is not this directory's.
--
--   psql -f reset.sql
--
-- Run it before run.sh as well as after, if a previous run was interrupted:
-- the whole subject of this directory is what a SECOND attempt at a failed
-- file does, and that question only means something from a known state.

drop schema if exists tx cascade;

delete from public.sge_history
 where source in ('P1_0__marker-ignored.sql', 'V1_0__marker.sql',
                  'V1_1__line2.sql', 'V1_2__after-statement.sql',
                  'V1_3__spelling-space.sql', 'V1_4__spelling-value.sql',
                  'V1_5__half.sql', 'V1_6__half-no-tx.sql');
