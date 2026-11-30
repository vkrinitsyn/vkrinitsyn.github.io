-- 02-disjointness/hot.sql - the contended twin of stream.sql.
--
-- Written for the book. Same statements as stream.sql, same transaction shape,
-- one difference: the key ranges do NOT depend on the node, so every node
-- writes the same small set of rows. Adding clients then adds arbitration
-- rather than work, which is the curve this example exists to put beside the
-- disjoint one.
--
--   pgbench -f hot.sql -D hot=10 -D scale=<s> ...
--
-- `hot` is how many branches every node shares; 10 is small enough to contend
-- and large enough that the result is not a single-row benchmark. Keep `scale`
-- the same as the disjoint run or the two curves are not comparable.
\set hot_branches  :hot
\set hot_tellers   (10 * :hot)
\set hot_accounts  (100000 * :hot)

\set bid random(1, :hot_branches)
\set tid random(1, :hot_tellers)
\set aid random(1, :hot_accounts)
\set delta random(-5000, 5000)

BEGIN;
UPDATE pgbench_accounts SET abalance = abalance + :delta WHERE aid = :aid;
SELECT abalance FROM pgbench_accounts WHERE aid = :aid;
UPDATE pgbench_tellers  SET tbalance = tbalance + :delta WHERE tid = :tid;
UPDATE pgbench_branches SET bbalance = bbalance + :delta WHERE bid = :bid;
INSERT INTO pgbench_history (tid, bid, aid, delta, mtime)
     VALUES (:tid, :bid, :aid, :delta, CURRENT_TIMESTAMP);
END;
