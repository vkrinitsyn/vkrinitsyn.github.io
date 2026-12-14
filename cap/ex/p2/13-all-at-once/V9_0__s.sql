-- Version 9.0. A script that does nothing but take time, rolled for a NAMED
-- table.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W9, where the
-- setting holds one table name and the roll's row names that table in its
-- `source` column:
--
--   insert into public.sge_history (source, source_type, version, msg)
--   values ('public.sw_named', 'Y', '9.0', 'yt:roll');
--
-- It changes no schema at all, which is deliberate: W9 compares completion
-- times between a named roll and an unnamed one, and a script with no DDL in
-- it takes the same time on every node and leaves nothing behind to undo.
-- W9b asserts the spread is under 8 s.

select pg_sleep(4);
