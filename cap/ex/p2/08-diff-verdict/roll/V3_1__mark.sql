-- Lifted verbatim from sge/e2e/roll/V3_1__mark.sql - the V script step D1 of
-- sge/e2e/run.sh copies in beside S3, so that the snapshot taken after S3 has
-- a version its mark can name. Nothing below this line is changed.
-- a version for the snapshot after S3 to be marked with: a mark names the last V (or R) script
-- applied, not an S file (dbm_rollout::mark). Nothing else: the nodes stay as S3 left them
select 1;
