-- 11-versioned-r/R1_0__orders_email.sql - the function body at 1.0.
--
-- A repeatable script, in the VERSIONED form: the version is in the file name,
-- so this file belongs to version 1.0's pass and runs after 1.0's schema.
--
-- Two obligations come with a repeatable script, and they are rules rather
-- than advice:
--
--   1. keep backward compatibility in repeatable scripts;
--   2. mark the body with a version and a ticket comment, so an operator can
--      read which code version a given database runs.
--
-- The comment inside the function is obligation 2. It is inside the body on
-- purpose: pg_get_functiondef on any node prints it, so the version is
-- readable from the database itself and not only from the file that produced
-- it. That is the nearest thing in this part of the book to the article's
-- closing requirement that application code and database version be checked
-- against each other.
--
-- Obligation 1 is why this body touches nothing but columns 1.0 has. It reads
-- and writes NEW.email, and nothing else.
--
-- Always write SQL that is safe to run again: a repeatable script runs
-- whenever its recorded checksum differs from the one in the history, so this
-- file may run on the same database any number of times.

CREATE OR REPLACE FUNCTION app.orders_email() RETURNS trigger AS $$
BEGIN
    -- 1.0#PROJ-1234: fix email caps
    NEW.email := lower(NEW.email);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
