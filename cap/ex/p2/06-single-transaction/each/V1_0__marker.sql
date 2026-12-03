--single-transaction=false
-- The marker on line 1, which is where the article and the command-line help
-- both say it must be. 26 characters exactly, with nothing before it: one
-- character shorter and the line would not be scanned at all.
--
-- Transcribed in shape from sge/tests/test_scen/case1/P1_1__data.sql, whose
-- first line is this same line, and whose scanner answer a unit test asserts.

create table if not exists tx.step (n int primary key, note text);
insert into tx.step values (10, 'V1_0, no transaction');
