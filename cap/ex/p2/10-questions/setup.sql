-- 10-questions - the state the plan's questions will be asked against.
--
-- Everything the script in src/ names either exists here or deliberately does
-- not, so that both halves of every IF [NOT] EXISTS are exercised in one run.
-- Shaped after the fixture of sge's own test plan_asks_the_database
-- (sge/src/lib.rs), which builds the same thing on a throwaway server.
--
--   psql -v ON_ERROR_STOP=1 -f setup.sql
--
-- Undo it with teardown.sql.

CREATE SCHEMA IF NOT EXISTS ask;
CREATE SCHEMA IF NOT EXISTS shop;

-- t: three rows, two columns. The script adds email and not name.
CREATE TABLE ask.t (id int primary key, name text);
INSERT INTO ask.t VALUES (1, 'a'), (2, 'b'), (3, 'c');

-- e: the data file's table, with a row the file does not carry (id 5), so a
-- clean load has something to delete.
CREATE TABLE ask.e (id int primary key, v int);
INSERT INTO ask.e VALUES (1, 10), (5, 50);

-- k: no primary key, one row the data file repeats.
CREATE TABLE ask.k (a int, b text);
INSERT INTO ask.k VALUES (1, 'x');

-- a: the table the read-only escape attempt would have written to.
CREATE TABLE ask.a (x int);
INSERT INTO ask.a VALUES (1);

-- o: a constraint, a trigger and a policy to be dropped by name, and a column
-- to be added under a search_path.
CREATE TABLE ask.o (id int);
ALTER TABLE ask.o ADD CONSTRAINT o_chk CHECK (id > 0);
CREATE POLICY pol ON ask.o USING (true);
CREATE FUNCTION ask.tf() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RETURN NEW; END$$;
CREATE TRIGGER trg BEFORE INSERT ON ask.o FOR EACH ROW EXECUTE FUNCTION ask.tf();

-- In public, so that the script's `DROP FUNCTION IF EXISTS f()` and
-- `DROP TYPE IF EXISTS ty` - written with no schema - are found under the
-- connection's own search_path, while its ask.nof() and ask.noty are not
-- found at all. Both halves of the lookup in one pair.
CREATE FUNCTION public.f() RETURNS int LANGUAGE sql AS 'SELECT 1';
CREATE TYPE public.ty AS (a int);

-- the sequence a question will try to advance, and must not
CREATE SEQUENCE ask.s;
