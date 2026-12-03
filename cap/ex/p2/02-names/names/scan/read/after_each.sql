-- the scan reads: the after-each script, by name, with no version.
-- It runs at the end of every version - and a second time inside the same
-- version when a P file ran there, which is derived from the two call sites
-- and covered by no test. See ex/p2/02-order.
\echo after_each.sql ran
