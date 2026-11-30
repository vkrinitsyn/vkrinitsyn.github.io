-- 07-override/swap.sql - the legitimate override: an illegal step, a legal end.
--
-- Illustrative. Alice and Bob were set up with each other's e-mail addresses
-- and support has to swap them. There is no order in which the two UPDATEs can
-- run without the table briefly holding two accounts on one address.
--
-- This is the case deferral is for: the END STATE is legal, only the step
-- between is not. Nothing is weakened - the constraint is still checked, once,
-- at commit.
--
-- Run: psql -f setup.sql -f swap.sql

\set ON_ERROR_STOP off

\echo '=== 1. without the override: there is no order that works ==='

begin;
  -- Alice first.
  update account set email = 'bob@example.com'
   where email = 'alice@example.com';
rollback;

\echo '  (23505 above: bob@ is taken)'

begin;
  -- Then Bob first.
  update account set email = 'alice@example.com'
   where email = 'bob@example.com';
rollback;

\echo '  (23505 again: alice@ is taken. The rule is not wrong and neither is'
\echo '   the request. The two statements are the problem.)'
\echo ''

\set ON_ERROR_STOP on

\echo '=== 2. with the override: one transaction, audited, re-checked ==='

begin;

  -- The audit row is written FIRST, inside the same transaction. If the
  -- correction rolls back, so does its record - and if the correction
  -- commits, the record cannot fail to. There is no path that performs the
  -- override without recording it.
  insert into correction_log (rule_name, target, ticket, reason) values
    ('account_one_email',
     'account.id in (1, 2)',
     'SUP-4471',
     'Addresses were entered transposed at onboarding; swapping them back '
     'requires a transient duplicate. End state satisfies the rule.');

  set constraints account_one_email deferred;

  update account set email = 'tmp.swap@invalid'
   where email = 'alice@example.com';
  update account set email = 'alice@example.com'
   where email = 'bob@example.com';
  update account set email = 'bob@example.com'
   where email = 'tmp.swap@invalid';

  -- Inside the transaction, right now, the table is legal again. It was not
  -- legal two statements ago. Nobody outside this transaction ever saw that.
  select id, email, note from account order by id;

commit;

\echo ''
\echo '  COMMIT above means the constraint was re-checked and held.'

select id, email, note from account order by id;
select id, actor, rule_name, target, ticket from correction_log order by id;

\echo ''
\echo 'Note what did NOT happen: the constraint was never dropped, never'
\echo 'disabled, and is immediate again for every other session and for this'
\echo 'one as soon as the transaction ended. SET CONSTRAINTS is scoped to the'
\echo 'transaction, which is why it cannot be left switched off by accident.'
