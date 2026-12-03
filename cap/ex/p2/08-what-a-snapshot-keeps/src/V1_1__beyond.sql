-- 08-what-a-snapshot-keeps - the objects a schema file cannot declare, added
-- by SQL so that the snapshot has every case to leave out.
--
-- A schema file's `views:`, `sequences:`, `functions:`, `procedures:` and
-- `roles:` keys exist and are validated, and schema_guard/src/schema.yaml
-- marks all five "reserved for future usage - not yet implemented". So these
-- are not objects one drops to SQL by preference: SQL is the only way to have
-- them at all.
--
-- Each block says what a snapshot does with it. "not read" means no catalog
-- pass fetches it; "read, then dropped" means a pass fetches it into PgTable
-- and the writer sets the field to empty; "read as its columns" means it
-- comes back as a table.

-- ---- constraints ---------------------------------------------------------

-- not read: a CHECK constraint. No pass asks for contype = 'c'
ALTER TABLE keeps.everything
    ADD CONSTRAINT everything_qty_positive CHECK (qty > 0);

-- not read as a constraint: a table-level UNIQUE over two columns. Its
-- BACKING INDEX is read, so what comes back is an index of that name on each
-- of the two columns - which is how a composite index is written - and the
-- constraint itself is gone. Here it is also the only index `code` is in
ALTER TABLE keeps.everything
    ADD CONSTRAINT everything_code_region_uq UNIQUE (code, region);

-- ---- indexes: one per column, the strictest ------------------------------

-- the SECOND index on region. region already carries everything_region_ix
-- from the declaration, and is in everything_code_region_uq above. The order
-- is unique first, then the fewest columns, then by name, so this one wins
-- and the other two do not appear on region at all. sge diff cannot judge
-- what the snapshot does not hold
CREATE UNIQUE INDEX everything_region_uq ON keeps.everything (region);

-- not read: an index's WHERE. The index is read and comes back as a plain
-- index on state, so a snapshot of this database and a snapshot of one with
-- the same index made without the WHERE are the same text
CREATE INDEX everything_state_open_ix ON keeps.everything (state)
    WHERE state <> 'done';

-- not read at all: an index on an expression. The index pass joins
-- pg_attribute on a.attnum = ANY(ix.indkey), and an expression's indkey
-- entry is 0, which is no column - so this index matches no row of the pass
CREATE INDEX everything_lower_code_ix ON keeps.everything (lower(code));

-- READ, and the two cases that do travel. A non-btree method comes back as
-- `using: hash`; DESC comes back as `order: DESC`, and NULLS LAST under a
-- DESC is not PostgreSQL's default there, so it comes back too. Each is on a
-- column with no other index, or the stricter one would hide it
CREATE INDEX everything_touched_hash_ix ON keeps.everything USING hash (touched_at);
CREATE INDEX everything_owner_desc_ix ON keeps.everything (owner_id DESC NULLS LAST);

-- ---- relations that are not tables ---------------------------------------

-- read as its columns: a view. The column pass joins pg_class on
-- relkind IN ('r','v','m','p'), so a view comes back as a table of its
-- columns with the query lost - and a schema file carrying that table would
-- try to create a table where the view is
CREATE VIEW keeps.open_items AS
    SELECT id, code, region FROM keeps.everything WHERE state <> 'done';

-- read as its columns too: a materialised view. Its own index is not read,
-- because the index pass joins information_schema.tables and a materialised
-- view is not in that view
CREATE MATERIALIZED VIEW keeps.item_counts AS
    SELECT region, count(*) AS n FROM keeps.everything GROUP BY region;
CREATE INDEX item_counts_region_ix ON keeps.item_counts (region);

-- read as a plain table: a partitioned table, relkind 'p'. Its partition is
-- an ordinary table, so that comes back as a table of its own, and nothing
-- says either is part of the other
CREATE TABLE keeps.by_month (
    id int4 NOT NULL,
    at date NOT NULL
) PARTITION BY RANGE (at);
CREATE TABLE keeps.by_month_2026 PARTITION OF keeps.by_month
    FOR VALUES FROM ('2026-01-01') TO ('2027-01-01');

-- not read: a sequence of its own. keeps.everything.id has one too, from its
-- serial, and neither is written out; `type: serial` is what carries that one
CREATE SEQUENCE keeps.ticket_no START 100;

-- ---- privileges, and the comments that do travel -------------------------

-- read, then dropped: a GRANT made in SQL rather than declared. The
-- declaration in S1_1__keeps.yaml grants SELECT and this grants INSERT, so
-- the loss is the writer's and not the declaration's
GRANT INSERT ON keeps.everything TO keeps_reader;

-- READ AND KEPT, both of them: a table comment is the table's `description`
-- and a column comment is the column's. They are the control - the passes
-- that read comments are not the ones whose results are thrown away
COMMENT ON TABLE keeps.by_month IS 'kept: a table comment';
COMMENT ON COLUMN keeps.everything.qty IS 'kept: a column comment';
