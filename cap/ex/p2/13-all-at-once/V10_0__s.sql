-- Version 10.0. The control for version 9.0: the same setting, an UNNAMED
-- roll.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W9c, rolled with
-- the ordinary source:
--
--   insert into public.sge_history (source, source_type, version, msg)
--   values ('roll', 'Y', '10.0', 'yt:roll');
--
-- The setting still holds `public.sw_named`, so this roll does not match it
-- and goes in turn. W9d asserts the spread is at least 9 s - six nodes each
-- sleeping 3 s cannot finish within 9 s of one another unless they ran
-- together.
--
-- The pair is the experiment: one setting, two rolls, and the only difference
-- is what the row's `source` says. Without the control, "together" is a
-- reading of one number against a tolerance; with it, the two numbers answer
-- each other.

select pg_sleep(3);
