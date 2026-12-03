-- the scan reads: version 0.0.0, repeatable.
-- Flyway's unversioned repeatable. An empty version string is 0.0.0, which
-- is below every target, so no --target holds this file back.
select 1;
