-- 06-template-merge - the preparation the declaration cannot express.
--
-- A P file runs before the schema files of its version. S1_0__fields.yaml's
-- template names set_changed_at() in a trigger's `proc`, and no YAML
-- declaration can create a function, so it is made here. Shaped after
-- sge/examples/sql-and-yaml/P1_0__sp.sql, which does the same for
-- set_updated_at().
--
-- A P file always runs inside psql's --single-transaction: the opt-out is a V
-- file's only (ex/p2/06-single-transaction/).

CREATE OR REPLACE FUNCTION set_changed_at() RETURNS trigger AS $$
BEGIN
    IF (
        NEW IS DISTINCT FROM OLD AND
        NEW.changed_at IS NOT DISTINCT FROM OLD.changed_at
    ) THEN
        NEW.changed_at := current_timestamp;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
