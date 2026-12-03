-- 02-repeatable: the second pass, same file, safe again.
--
-- Same two statements, one new value. Run this ten times and the database
-- looks the same as after one: one setting row, one audit row. That is the
-- whole of the obligation the type puts on the author and the tool does not
-- check.
--
-- The delete-then-insert on an unkeyed table is the unglamorous answer to a
-- table with no key: without one there is nothing for ON CONFLICT to be
-- about, so the script has to make its own idempotence.
--
-- version 2, ticket DEMO-2

insert into rr_demo.setting (name, value) values ('retries', '5')
on conflict (name) do update set value = excluded.value;

delete from rr_demo.audit where note like 'retries set to %';
insert into rr_demo.audit (note) values ('retries set to 5 by DEMO-2');
