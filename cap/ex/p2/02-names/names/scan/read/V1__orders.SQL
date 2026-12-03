-- the scan reads: version 1, a versioned script.
-- The extension is matched case-insensitively (dbm_files.rs FileFilter::
-- parse_type lower-cases the whole name before testing the suffix), so .SQL
-- is a versioned script and not an unknown file.
select 1;
