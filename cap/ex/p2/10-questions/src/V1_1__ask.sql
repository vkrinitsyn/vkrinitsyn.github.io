-- PROJ-7
-- Every statement here is one question the plan will put to the database, or
-- one it refuses to put. The table beside each line says which, and the
-- README's "What to look for" says what the answer should be given the state
-- setup.sql leaves behind.
--
-- A plan's questions are each asked in a read-only transaction of its own:
--
--   BEGIN READ ONLY; SET LOCAL lock_timeout = '10s'; SET LOCAL statement_timeout = '60s'
--   <the question>
--   ROLLBACK
--
-- (shipped, sge/src/dbm_digest.rs, `one`). Three statements below are here
-- precisely because they try to escape that transaction, and cannot.

-- --------------------------------------------------------------------------
-- 1. Conditional DDL: IF [NOT] EXISTS is asked of the catalog, and a
--    condition that does not hold contributes no change to the plan.
-- --------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS ask.t (id int);          -- t is there: no change
DROP TABLE IF EXISTS ask.gone;                      -- not there: no change
CREATE TABLE IF NOT EXISTS ask.n (id int);          -- not there: created
ALTER TABLE ask.t ADD COLUMN IF NOT EXISTS name text;   -- there: no change
ALTER TABLE ask.t ADD COLUMN IF NOT EXISTS email text;  -- not there: added
CREATE INDEX IF NOT EXISTS t_pkey ON ask.t (id);    -- that name is taken

-- --------------------------------------------------------------------------
-- 2. Counted DML: an UPDATE's and a DELETE's WHERE is turned into a
--    SELECT count(*) with the same filter and asked.
-- --------------------------------------------------------------------------
UPDATE ask.t SET name = 'x' WHERE id >= 2;          -- counted
DELETE FROM ask.t WHERE id = 99;                    -- counted: zero rows
DELETE FROM ask.t WHERE id = 1;                     -- counted

-- An INSERT is counted where the table has its key, through ON CONFLICT.
INSERT INTO ask.t (id, name) VALUES (3, 'c'), (4, 'd') ON CONFLICT (id) DO NOTHING;
INSERT INTO ask.t (id, name) VALUES (2, 'z') ON CONFLICT (id) DO UPDATE SET name = excluded.name;

-- --------------------------------------------------------------------------
-- 3. Three shapes that are not read, and are counted instead: they add to
--    "statements not read: N" on the plan page rather than to a table's line.
-- --------------------------------------------------------------------------
INSERT INTO ask.t SELECT * FROM ask.t;              -- INSERT ... SELECT
COPY ask.t FROM stdin;
9	z
\.
\echo a backslash command is psql's, not SQL

-- --------------------------------------------------------------------------
-- 4. A DO block's IF: the condition is asked, and only the branch it takes
--    contributes.
-- --------------------------------------------------------------------------
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_class WHERE relname = 't')
  THEN ALTER TABLE ask.t ADD COLUMN never int; END IF; END $$;

DO $$ BEGIN IF (SELECT count(*) FROM ask.t WHERE name <> 'O''Brien') > 0 -- rows there
  THEN UPDATE ask.t SET name = 'y' WHERE id = 3; ELSE DELETE FROM ask.t; END IF; END $$;

-- A condition whose value is NULL takes its ELSE, as plpgsql's IF does.
DO $$ BEGIN IF (SELECT name FROM ask.t WHERE id = 99) = 'on'
  THEN UPDATE ask.k SET b = 'n'; ELSE DELETE FROM ask.k WHERE a = 1; END IF; END $$;

-- --------------------------------------------------------------------------
-- 5. The three that try to escape the read-only transaction. check.sql after
--    the plan is what proves they did not.
-- --------------------------------------------------------------------------

-- Its WHERE turns read only off. SET LOCAL means the next question is
-- unaffected, and the ROLLBACK means this one wrote nothing.
UPDATE ask.a SET x = 2 WHERE set_config('default_transaction_read_only', 'off', false) = 'off';

-- Its WHERE takes a value from a sequence. A sequence cannot be advanced in a
-- read-only transaction, so the question is refused: unanswered, and it costs
-- no other question its answer. The row is then uncounted rather than wrong.
UPDATE ask.e SET v = 1 WHERE id = nextval('ask.s');

-- --------------------------------------------------------------------------
-- 6. On a table the plan itself creates, there is nothing to count: the
--    statement is reported as a statement, not as a row count.
-- --------------------------------------------------------------------------
UPDATE ask.n SET id = 1;
TRUNCATE ask.k, ask.n;

-- --------------------------------------------------------------------------
-- 7. Each kind of object asked for by its own catalog question, and under a
--    search_path rather than by schema.
-- --------------------------------------------------------------------------
ALTER TABLE ask.o DROP CONSTRAINT IF EXISTS no_chk;   -- not there
ALTER TABLE ask.o DROP CONSTRAINT IF EXISTS o_chk;    -- there
DROP TRIGGER IF EXISTS notrg ON ask.o;                -- not there
DROP TRIGGER IF EXISTS trg ON ask.o;                  -- there
DROP POLICY IF EXISTS nopol ON ask.o;                 -- not there
DROP POLICY IF EXISTS pol ON ask.o;                   -- there
CREATE INDEX IF NOT EXISTS o_id ON ask.o (id);        -- not there
CREATE EXTENSION IF NOT EXISTS plpgsql;               -- there
CREATE SCHEMA IF NOT EXISTS shop;                     -- there
CREATE SEQUENCE IF NOT EXISTS ask.s;                  -- there
CREATE SEQUENCE IF NOT EXISTS s2;                     -- not there
DROP FUNCTION IF EXISTS ask.nof();                    -- not there
DROP FUNCTION IF EXISTS f();                          -- public.f, found on the path
DROP TYPE IF EXISTS ask.noty;                          -- not there
DROP TYPE IF EXISTS ty;                               -- public.ty, found on the path

SET search_path TO shop, ask;
ALTER TABLE IF EXISTS o ADD COLUMN IF NOT EXISTS id int;   -- shop.o: no such table
ALTER TABLE o ADD COLUMN IF NOT EXISTS z int;              -- ask.o, found on the path
RESET search_path;
