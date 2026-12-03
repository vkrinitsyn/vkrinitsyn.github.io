-- single-transaction=false
-- One space inside the literal, and there is no match at all: the scanner
-- looks for 21 characters beginning with two dashes and ending in an equals
-- sign, and this line does not contain them. The transaction is KEPT, and
-- nothing says so.
--
-- This file deliberately does not spell the literal out anywhere below line
-- 1, because the scanner reads EVERY comment line of the file and a mention
-- of it in prose would be read as a marker. That is itself worth knowing:
-- the only safe place to write about the marker is outside the script.

insert into tx.step values (14, 'V1_3, transaction kept: no match');
