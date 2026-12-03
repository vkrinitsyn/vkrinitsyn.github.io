-- 11-versioned-r/P1_0__orders_email.sql - the name, so the declaration has
-- something to point at.
--
-- A P script runs BEFORE the schema of its version, which is what it is for:
-- objects the declaration references - stored functions, extensions - have to
-- exist before CREATE TRIGGER names one. sge's own sql-and-yaml example does
-- exactly this, and that example runs on a fresh PostgreSQL in CI.
--
-- This file is deliberately almost empty. It creates the function with the
-- right name and signature and no behaviour, because the behaviour belongs in
-- the R script that runs after the schema. Putting the real body here would
-- put it before the columns it reads.

CREATE OR REPLACE FUNCTION app.orders_email() RETURNS trigger AS $$
BEGIN
    -- no body: see R1_0__orders_email.sql, and then R1_1__orders_email.sql
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
