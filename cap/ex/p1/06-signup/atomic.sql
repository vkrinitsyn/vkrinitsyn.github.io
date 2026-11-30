-- 06-signup/atomic.sql - one decision or none.
--
-- Illustrative. The failure is injected between statements 3 and 4, exactly
-- where piecewise.sql injects it.
\set ON_ERROR_STOP off

\i setup.sql

begin;
  insert into account (email) values ('newuser@example.com');           -- 1
  insert into profile (account_id, name)
       select id, 'New User' from account where email = 'newuser@example.com'; -- 2
  insert into settings (account_id)
       select id from account where email = 'newuser@example.com';      -- 3

  -- The failure. In production this is a crashed process or a lost connection;
  -- the only difference here is that it repeats.
  do $$ begin raise exception 'injected failure between 3 and 4'; end $$;

  insert into audit_entry (account_id, what)
       select id, 'signup' from account where email = 'newuser@example.com'; -- 4
  insert into welcome_job (account_id)
       select id from account where email = 'newuser@example.com';      -- 5
commit;

\echo 'the transaction aborted. Nothing above it survived.'
