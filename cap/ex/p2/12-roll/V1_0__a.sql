-- Version 1.0. The compatible roll: one nullable column added to one table.
--
-- Verbatim from yt-cluster-lite/tests/topology/38_sge_worker.sh, W3, where it is
-- written to the script source directory on every node as V1_0__a.sql. The
-- table there is sw_t (id int primary key, v text).
--
-- Category (1) of sge_worker.md section 6, backward compatible: old code runs
-- unchanged against the new schema. State the classification before the roll
-- starts - that is the invariant for an agent, section 9, item 4.

alter table sw_t add column a int;
