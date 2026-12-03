--test
-- test --single-transaction=false
-- The marker on line 2, which is where the SHIPPED example puts it:
-- sge/examples/simple/V1_1__sample_ddl.sql has these same two first lines.
-- Line 1 is six characters, too short to be scanned, so the first marker the
-- scanner finds is the one on line 2.

insert into tx.step values (11, 'V1_1, no transaction, marker on line 2');
