-- 04-refusals: the table that already exists.
--
-- Every refusal in this directory is about a COMPARISON, so there has to be
-- something to compare against, and it has to be built outside the tool: a
-- table the generator created in the same run would be a create and not an
-- amend. One table carrying, at once, each thing a guard stands in front of:
-- a type to narrow, a type to break, a primary key to move, an index to
-- change, a trigger to change, and a grant to take away.
--
-- Run this first, then one provocation at a time. Reset with reset.sql.
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL. Nothing below
-- is a transcript.

CREATE SCHEMA IF NOT EXISTS rf;

-- the role the grants go to. A role already there is fine; a cluster where
-- CREATE ROLE is not yours needs an existing role named in its place, in this
-- file and in e061.yaml and e062.yaml.
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rf_report') THEN
        CREATE ROLE rf_report NOLOGIN;
    END IF;
END $$;

CREATE TABLE rf.t (
    id    int         NOT NULL,
    name  varchar(20) NOT NULL,     -- to narrow:      SG-E044
    note  varchar(50),              -- to break:       SG-E045
    moved int         NOT NULL,     -- the second key:  SG-E047
    ref   int,                      -- the index:      SG-E063
    CONSTRAINT t_pkey PRIMARY KEY (id)
);

CREATE INDEX t_ref_idx ON rf.t (ref);

CREATE OR REPLACE FUNCTION rf.touch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RETURN NEW;
END $$;

CREATE TRIGGER t_trg BEFORE UPDATE ON rf.t
    FOR EACH ROW EXECUTE FUNCTION rf.touch();

-- The loader reads grants with `AND grantor != grantee`, so the owner's own
-- implicit privileges are not in the comparison. Only a grant actually made to
-- another role is - which is what these two are.
GRANT SELECT, INSERT ON rf.t TO rf_report;

-- Rows, so that a refusal is a refusal about data and not about an empty
-- table. None of the seven guards looks at row counts; this is here so that a
-- reader who turns a guard on sees what turning it on costs.
-- `twelve chars` is twelve characters, which is more than the ten that
-- e044.yaml asks for: narrowing this column is a change that would lose
-- something, and that is why with_size_cut has to be asked for.
INSERT INTO rf.t (id, name, note, moved, ref) VALUES
    (1, 'twelve chars', NULL, 10, 1),
    (2, 'short',        'x',  20, 2)
ON CONFLICT DO NOTHING;
