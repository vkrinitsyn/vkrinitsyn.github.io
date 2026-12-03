-- PROJ-2
-- The line this script contributes to the page is the chapter's own example:
--
--   - **page.orders**
--     - `V1_2__orders.sql`: ddl alter: add note | dml insert 3 + 2 statements
--
-- which is to say: a DDL part, a pipe, a DML part, and inside the DML part a
-- count and a statement count for one word. One ALTER, three keyed inserts,
-- and two statements whose rows the database will not count.
ALTER TABLE page.orders ADD COLUMN note text;

-- counted, because the table has its key
INSERT INTO page.orders (id, note) VALUES (1, 'a'), (2, 'b'), (3, 'c')
  ON CONFLICT (id) DO NOTHING;

-- not counted: INSERT ... SELECT is one of the three shapes not read
INSERT INTO page.orders (customer_id, total) SELECT id, 0 FROM page.customers;

-- not counted either: no key to count against on a plain INSERT
INSERT INTO page.orders (customer_id, total) VALUES (1, now());
