-- PROJ-2
-- The body a reviewer approves. pipeline.sh copies this file into
-- src/V1_1__note.sql before the first plan.
--
-- Both bodies live outside src/ on purpose: a second file whose name begins
-- V1_1__ would be a second script of version 1.1 in the same directory, which
-- is a different defect from the one this directory is about.
ALTER TABLE app.orders ADD COLUMN note text;
