-- A sub-directory parses exactly as the top level does: the version is read
-- from the last path segment, so this is 2.0.0.
alter table app_t add column if not exists seen timestamp;
