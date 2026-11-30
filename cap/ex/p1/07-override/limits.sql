-- 07-override/limits.sql - two things deferral does not do.
--
-- Illustrative. Anyone who has just read swap.sql is one step from a wrong
-- conclusion: that SET CONSTRAINTS is a way to store data the rule forbids.
-- It is not, and this file is the demonstration.
--
-- Run: psql -f setup.sql -f limits.sql

\set ON_ERROR_STOP off

\echo '=== 1. deferral cannot commit an illegal END state ==='

begin;
  set constraints account_one_email deferred;

  insert into account (email, note)
    values ('alice@example.com', 'a second alice, deliberately');

  -- No error. The statement succeeded, and for the length of this
  -- transaction the table holds two rows on one address.
  select count(*) as alices from account where email = 'alice@example.com';
  \echo '  the insert succeeded and the duplicate is sitting there'

commit;

\echo '  ERROR 23505 ON COMMIT - the transaction is gone, whole.'
\echo '  Deferral moves WHEN the rule is checked. It does not move WHETHER.'
\echo ''

select count(*) as alices_after from account where email = 'alice@example.com';

\echo ''
\echo '=== 2. a CHECK constraint cannot be deferred at all ==='

begin;
  set constraints stock_qty_not_negative deferred;
rollback;

\echo '  ERROR above: PostgreSQL accepts DEFERRABLE only on UNIQUE, PRIMARY'
\echo '  KEY, FOREIGN KEY and EXCLUDE. CHECK and NOT NULL are always'
\echo '  immediate. There is no session-level override for them, by design.'
\echo ''

begin;
  update stock set qty = -5 where sku = 'widget';
rollback;

\echo '  ERROR 23514: and there is no way to ask nicely.'
\echo ''
\echo 'So the override path depends on the KIND of rule:'
\echo ''
\echo '  unique / fk / exclusion  a transient violation inside one audited'
\echo '                           transaction, re-checked at commit'
\echo '  check / not-null         nothing at the session level. The rule'
\echo '                           itself has to change, under review, in a'
\echo '                           migration - see narrow-the-rule.sql'
\echo ''
\echo 'That is a better outcome than a uniform override, because the rules'
\echo 'with no session-level escape are the cheap ones to re-state correctly.'
