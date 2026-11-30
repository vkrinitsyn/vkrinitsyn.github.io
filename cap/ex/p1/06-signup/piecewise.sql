-- 06-signup/piecewise.sql - five statements, same failure, different outcome.
--
-- Illustrative. Each statement commits on its own, which is what "no
-- transaction" means in practice: five decisions instead of one.
\set ON_ERROR_STOP off

\i setup.sql

insert into account (email) values ('newuser@example.com');             -- 1
insert into profile (account_id, name)
     select id, 'New User' from account where email = 'newuser@example.com'; -- 2
insert into settings (account_id)
     select id from account where email = 'newuser@example.com';        -- 3

-- The same failure, in the same place.
do $$ begin raise exception 'injected failure between 3 and 4'; end $$;

insert into audit_entry (account_id, what)
     select id, 'signup' from account where email = 'newuser@example.com'; -- 4
insert into welcome_job (account_id)
     select id from account where email = 'newuser@example.com';        -- 5

\echo 'three statements committed before the failure. They are still there.'
