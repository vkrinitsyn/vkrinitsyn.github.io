-- 08-concurrency-curve/hot-row.sql - the other question.
--
-- Every transaction writes the SAME row. This measures CONTENTION, not
-- throughput, and it is the run where adding clients cannot help on either
-- side of the line - because the row is a queue whatever the setting is.
--
-- Running both is what makes the chapter's claim precise. The near side
-- scales on the multi-row workload; it does not scale on this one, and
-- saying only the first would be an overclaim.
--
-- Used by sweep.sh with WORKLOAD=hot-row. Run directly with:
--   pgbench -n -f hot-row.sql -c 4 -j 4 -T 60

BEGIN;
UPDATE sweep_row SET n = n + 1, touched = now() WHERE id = 1;
SELECT n FROM sweep_row WHERE id = 1;
END;
