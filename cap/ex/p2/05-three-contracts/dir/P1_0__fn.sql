-- P: immutable, runs once, before the schema file of its own version.
-- Here because a trigger function cannot be declared in an S file: the
-- schema-level `functions` key is parsed and not acted on.

CREATE SCHEMA IF NOT EXISTS tc;

CREATE OR REPLACE FUNCTION tc.touch() RETURNS trigger AS $$
BEGIN
    NEW.changed_at := current_timestamp;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
