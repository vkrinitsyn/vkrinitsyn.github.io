--single-transaction=false
-- A P file carrying the marker, and the scanner answers for it: the
-- repository's own fixture sge/tests/test_scen/case1/P1_1__data.sql is this
-- same first line, and the unit test `v_test` asserts the scanner's answer
-- for it.
--
-- The EXECUTOR never asks. Its condition is `if self.source_type == 'V'`, so
-- P, S, R and A files always get the transaction whatever their marker says.
-- SHIPPED, sge/src/dbm_log.rs.
--
-- So this file runs inside a transaction, and the way to see that is to make
-- it fail: the second statement below is a duplicate key, and if the first
-- insert is rolled back with it then the transaction is in force.
--
-- Comment the failing line out when running the rest of the directory, or
-- the whole migration stops here - which is what a P file failing does.

create schema if not exists tx;
create table if not exists tx.step (n int primary key, note text);
insert into tx.step values (1, 'P1_0, first');
insert into tx.step values (1, 'P1_0, duplicate - this fails');
