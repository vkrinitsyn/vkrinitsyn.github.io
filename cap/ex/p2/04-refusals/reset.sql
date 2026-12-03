-- 04-refusals: back to the baseline, between provocations.
--
-- Only needed after a run with an option turned on, which is the half of the
-- script that changes something. With the defaults in force nothing is applied,
-- so a refused run leaves the table as it was and this file is not needed.
--
-- It drops the schema this directory made and nothing else. The role is left
-- alone, because a role may be the database's and not this example's.

DROP SCHEMA IF EXISTS rf CASCADE;

-- then: psql -f baseline.sql
--
-- sge's own history of the attempts stays behind in sge_history, which is
-- deliberate: `select source, version, ok, msg from sge_history where
-- source_type = 'S' order by id` is the record of which provocation refused and
-- with what message. Clear it only if a rerun of the same file under the same
-- version has to be forced.
