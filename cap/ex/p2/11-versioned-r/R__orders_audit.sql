-- 11-versioned-r/R__orders_audit.sql - the OTHER usable form of a repeatable
-- script, here for contrast.
--
-- No version in the name. sge reads that as version 0, and version 0 sorts
-- first, so this file runs in the FIRST pass of a run - before version 1.0's
-- schema, let alone 1.1's. A target never filters it out either: a run capped
-- at 1.0 still deploys it.
--
-- That is what the editable form is for and what it is not for.
--
--   FOR:     a fix or an addition that needs no schema change. The file is
--            edited in place, the checksum differs, the body is redeployed,
--            and the number of script files does not grow.
--   NOT FOR: a body that uses a column a later version adds. It would be
--            deployed before that column existed, on every node, every run.
--
-- So the body below touches only what version 0 can be sure of: nothing of
-- app.orders at all. It is a view over a table this directory does not own,
-- and it is here to be read beside R1_1__orders_email.sql rather than to do
-- anything.
--
-- Always safe to run again, like every R script: CREATE OR REPLACE, never
-- CREATE.

CREATE OR REPLACE FUNCTION public.sge_audit_mark(note text) RETURNS text AS $$
BEGIN
    -- 0#PROJ-1102: a marker an operator can call to see this file ran
    RETURN 'audit: ' || coalesce(note, '');
END;
$$ LANGUAGE plpgsql;
