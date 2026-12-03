-- 08-two-databases-one-text, the SECOND database.
--
-- Lifted verbatim from sge/src/lib.rs, a_snapshot_text_compares - the one
-- batch_execute that test runs against its database `two`, split across
-- lines here and otherwise untouched.
--
-- The same three application tables as one.sql, created in the opposite
-- order, and a bookkeeping table of its own with a different column of a
-- different type - own_two (y text) against own_one (x int) - so that
-- skipping them is doing real work rather than removing two identical rows.
CREATE SCHEMA z;
CREATE TABLE z.c (id int);
CREATE TABLE public.b (id int);
CREATE TABLE public.a (id int primary key);
CREATE TABLE public.own_two (y text);
