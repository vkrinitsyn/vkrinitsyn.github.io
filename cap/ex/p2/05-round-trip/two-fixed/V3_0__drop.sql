-- The same statement, at a version that has not run.
--
-- It has to be a new version. V2_0 is recorded ok, so it will not run again,
-- whatever the file beside it now says - which is why fixing this late costs
-- a second script rather than an edit. ex/p2/04-contract-two-edits/ is the
-- model of that deadline, for a column.

DROP TABLE IF EXISTS rt.audit;
