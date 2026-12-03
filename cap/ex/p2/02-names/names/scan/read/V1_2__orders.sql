-- the scan reads: version 1.2, a versioned script.
-- `V` picks the type, `.sql` confirms it, `__` ends the version, and the
-- single underscore inside the version is a dot. 1.2 is filled out to 1.2.0.
select 1;
