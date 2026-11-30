-- 16-wal-is-inert/tx.sql - one row, on the probe table.
--
-- pgbench script. Explicit begin/end, as everywhere in these examples: the
-- default wrapping is pgbench's decision and being explicit is the
-- difference between measuring what this file says and measuring that.
--
-- One statement, so the figure compares with the book's own one-statement
-- price list: 2.577 ms at nodes=0, and the `none` level below it.

begin;
insert into wal_probe (note) values ('inert.sh');
end;
