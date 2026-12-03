-- A header comment long enough to be scanned, and with no marker in it.
insert into tx.step values (12, 'V1_2, the first statement');

-- --single-transaction=false
-- The marker is on line 4, AFTER a statement. The code's own documentation
-- comment says the scan stops at the first SQL line; the loop abandons that
-- LINE and carries on to the next one, so this marker is still honoured.
-- DERIVED, and nothing tests the case.
--
-- If this file runs WITH a transaction, that reading is wrong - and the
-- comment in sge/src/dbm_log.rs is right - so read the history row.

insert into tx.step values (13, 'V1_2, after the marker');
