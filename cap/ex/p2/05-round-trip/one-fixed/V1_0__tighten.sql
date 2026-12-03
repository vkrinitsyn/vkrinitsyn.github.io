-- The constraint the declaration cannot add. A NOT NULL is never added to an
-- existing column by a comparison, so if it is wanted on a column that is
-- already there, it is this script or it is nothing.
--
-- S runs before V inside one version, so this script meets the table the file
-- beside it just created.

UPDATE rt.account SET email = 'unknown@example.invalid' WHERE email IS NULL;

ALTER TABLE rt.account ALTER COLUMN email SET NOT NULL;
