-- the scan stops here: SGE-E203, and nothing is deployed.
-- A type letter and the right extension, and no `__` to end the version.
-- The whole load fails before a statement is issued - this is not a file
-- that is skipped, it is a run that does not start.
select 1;
