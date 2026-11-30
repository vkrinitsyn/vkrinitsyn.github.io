-- 08-concurrency-curve/multi-row.sql - the pgbench workload.
--
-- Four rows per transaction, chosen at random from a hundred thousand: three
-- writes and a read. This is the shape the chapter's convergence runs used,
-- and it measures THROUGHPUT - how much work the cluster gets through when
-- the transactions mostly do not collide.
--
-- Used by sweep.sh. Run directly with:
--   pgbench -n -f multi-row.sql -c 4 -j 4 -T 60

\set a random(1, 100000)
\set b random(1, 100000)
\set c random(1, 100000)
\set d random(1, 100000)
BEGIN;
UPDATE sweep_row SET n = n + 1, touched = now() WHERE id = :a;
UPDATE sweep_row SET n = n + 1, touched = now() WHERE id = :b;
SELECT n FROM sweep_row WHERE id = :c;
UPDATE sweep_row SET n = n + 1, touched = now() WHERE id = :d;
END;
