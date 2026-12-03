-- The cost of the opt-out, in one file: a script that fails half way.
--
-- No marker, so this one runs inside psql's --single-transaction and the
-- failure leaves NOTHING behind. The history row for the file carries psql's
-- own message in `msg` and `ok` false. SHIPPED.
--
-- V1_6__half-no-tx.sql beside it is the same file with the marker added, and
-- the pair is the whole experiment.

insert into tx.step values (20, 'V1_5, before the failure');
insert into tx.step values (20, 'V1_5, the failure: duplicate key');
insert into tx.step values (21, 'V1_5, never reached');
