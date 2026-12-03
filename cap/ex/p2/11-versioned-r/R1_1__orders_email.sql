-- 11-versioned-r/R1_1__orders_email.sql - the function body at 1.1.
--
-- THIS FILE IS A COPY OF R1_0__orders_email.sql UNDER A NEW NAME, and that is
-- the rule rather than a habit: if the body uses fields that will appear in
-- 1.1, the file is copied under a new name rather than edited in place.
-- R1_0__orders_email.sql stays exactly as it was and is not touched.
--
-- Two mechanical reasons, and either alone is enough:
--
--   1. The version is the outer loop. Inside version 1.1's pass the order is
--      P, then S, then V, then R, so S1_1__orders.yaml adds email_domain and
--      then this file runs. Editing R1_0 in place would have put the new body
--      in version 1.0's pass, before 1.1's column existed.
--   2. A database stopped at a target of 1.0 gets R1_0's body and not this
--      one. Scripts past the target are not loaded, so the 1.0 body is still
--      the right body for a 1.0 database - which it would not be if the 1.0
--      file had been edited.
--
-- The schema change and the function change are therefore ONE UNIT, bound
-- together by a version number, and that is deliberate: a trigger function
-- uses its table's context, so there is no "before" for it to occupy. Category
-- (2) says adaptive code is deployed before the migration and never with it;
-- this is the case where that is impossible, and the answer is to bind them
-- openly instead of pretending they are separable.
--
-- Obligation 1 again, and it matters more here than at 1.0: the body has to
-- keep working for a writer that knows nothing about email_domain, because
-- while this version rolls the old release is still writing. It does, because
-- it DERIVES the column from one the old writers already set rather than
-- expecting them to supply it.

CREATE OR REPLACE FUNCTION app.orders_email() RETURNS trigger AS $$
BEGIN
    -- 1.0#PROJ-1234: fix email caps
    NEW.email := lower(NEW.email);
    -- 1.1#PROJ-1301: fill email_domain from email, for any writer
    NEW.email_domain := nullif(split_part(NEW.email, '@', 2), '');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
