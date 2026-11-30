-- 16-strongest-wins/tx-cheap.sql - one telemetry row, at the cheap level.
--
-- pgbench script. Explicit begin/end: pgbench wraps a script in one
-- transaction by default, and being explicit is the difference between
-- measuring what this file says and measuring what pgbench decided.

begin;
insert into telemetry (note) values ('cheap alone');
end;
