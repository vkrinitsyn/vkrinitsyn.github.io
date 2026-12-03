-- Lifted verbatim from sge/examples/sql-and-yaml/P1_0__sp.sql, which runs in
-- sge's end-to-end CI as part of that example directory
-- (sge/.github/workflows/e2e.yml, check E1).
--
-- It is here because two of the slots in S1_0__slots.yaml name things no
-- declaration can create: the trigger's `proc: set_updated_at()` and the
-- column's `defaultValue: uuid_generate_v4()`. A P file runs before the schema
-- files of its version, and that is the whole reason P exists.

-- P-files are executed before the schema has been changed.
-- They are useful to create objects used by the schema defined in YAML files, such as:
-- stored procedures, function, extensions etc.

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
    IF (
        NEW IS DISTINCT FROM OLD AND
        NEW.updated_at IS NOT DISTINCT FROM OLD.updated_at
    ) THEN
        NEW.updated_at := current_timestamp;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
