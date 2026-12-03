-- 08-what-a-snapshot-keeps - the objects the declaration needs before it, and
-- the role its GRANT names.
--
-- A P file runs before the schema is applied, which is what it is for: a
-- trigger declared in YAML names a function, and the function has to exist
-- first. sge/examples/sql-and-yaml/P1_0__sp.sql does exactly this, with the
-- same function, and that example runs in CI.
--
-- NONE of what is created here comes back in a snapshot. A function is never
-- read from the catalog at all, and a role is not a schema object. That is
-- half the point of the directory: the declaration below needs them, the
-- database holds them, and the dump of that database does not mention them.

-- the role the GRANT in the schema file names. Harmless and loginless.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'keeps_reader') THEN
        CREATE ROLE keeps_reader NOLOGIN;
    END IF;
END
$$;

-- the function the declared trigger calls
CREATE OR REPLACE FUNCTION set_touched_at() RETURNS trigger AS $$
BEGIN
    NEW.touched_at := current_timestamp;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
