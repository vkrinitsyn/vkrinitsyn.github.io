-- 08-two-databases-one-text, the FIRST database.
--
-- Lifted verbatim from sge/src/lib.rs, a_snapshot_text_compares - the one
-- batch_execute that test runs against its database `one`, split across
-- lines here and otherwise untouched. That test runs in sge's CI on a
-- throwaway PostgreSQL it starts itself.
--
-- Four tables in three statements' worth of order: a, b, z.c, own_one. The
-- second database makes the same first three in a different order, and has a
-- bookkeeping table of its own instead of own_one.
CREATE TABLE public.a (id int primary key);
CREATE TABLE public.b (id int);
CREATE SCHEMA z;
CREATE TABLE z.c (id int);
CREATE TABLE public.own_one (x int);
