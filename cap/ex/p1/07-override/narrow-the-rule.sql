-- 07-override/narrow-the-rule.sql - when the data cannot be made legal.
--
-- Illustrative. legacy_account holds two rows on one address, created before
-- anybody wrote the rule down. The business still wants the rule for every new
-- account. There are three ways to go, and only one of them is any good.
--
--   (a) leave the rule out of the schema         - the chapter's whole subject
--   (b) add it and clean the data                - right when it is possible
--   (c) STATE THE EXCEPTION AS PART OF THE RULE  - right when it is not
--
-- (c) comes in two forms. The obvious one has a hole, this file finds it, and
-- the second form closes it. That sequence is the example: an exemption is a
-- rule like any other and has to be read as carefully as the rule it amends.
--
-- Run: psql -f setup.sql -f narrow-the-rule.sql

\set ON_ERROR_STOP off

\echo '=== the rule cannot simply be added ==='

alter table legacy_account
  add constraint legacy_one_email unique (email);

\echo '  ERROR 23505: PostgreSQL refuses to declare something that is false.'
\echo '  A constraint can never be a lie about existing data. The catalogue'
\echo '  says nothing it has not checked. That is the property the whole'
\echo '  chapter rests on, and it is the reason this is hard.'
\echo ''

\set ON_ERROR_STOP on

\echo '=== form 1: exempt the pre-rule rows ==='

begin;

  insert into correction_log (rule_name, target, ticket, reason) values
    ('legacy_one_email',
     'legacy_account where legacy',
     'DATA-118',
     'Two 2019 rows share carol@example.com and neither can be deleted: '
     'both carry invoices. Exempting the pre-rule rows and enforcing '
     'uniqueness for every row created after it.');

  -- Flag exactly the rows the exception covers. Not a pattern, not a date
  -- range evaluated later: the specific rows, chosen now, by a human.
  update legacy_account set legacy = true
   where email in (select email from legacy_account
                    group by email having count(*) > 1);

  create unique index legacy_one_email
      on legacy_account (email) where not legacy;

commit;

select id, email, legacy, note from legacy_account order by id;

\echo ''
\echo '=== and it is a real rule, for the rows it covers ==='

\set ON_ERROR_STOP off

insert into legacy_account (email, note)
  values ('dave@example.com', 'a new duplicate of a non-legacy address');

\echo '  ERROR 23505: refused, correctly.'
\echo ''

\echo '=== but here is the hole ==='

insert into legacy_account (email, note)
  values ('carol@example.com', 'a NEW account on a legacy address');

\set ON_ERROR_STOP on

\echo '  INSERT 0 1 - accepted. Carol now has three rows.'
\echo ''
\echo '  Nothing is broken in the index. "Unique among rows that are not'
\echo '  legacy" is exactly what was declared, and carol had no non-legacy'
\echo '  row until now. The declaration was true and the rule was still'
\echo '  wrong, because the business rule was never "unique among new rows".'
\echo '  It was "one address, one account", and the exemption was read as'
\echo '  covering rows when it needed to cover ADDRESSES.'
\echo ''

select email, count(*) as rows,
       count(*) filter (where legacy)     as exempt,
       count(*) filter (where not legacy) as covered
  from legacy_account group by email order by email;

\echo ''
\echo '=== form 2: keep every row in the rule, and number the duplicates ==='

begin;

  insert into correction_log (rule_name, target, ticket, reason) values
    ('legacy_account_email_seq',
     'legacy_account, all rows',
     'DATA-119',
     'Form 1 let a new account take an address a legacy row already held. '
     'Replacing it with a total rule over (email, dup_seq) so no row is '
     'outside the rule and no new row can take a held address.');

  delete from legacy_account
   where note = 'a NEW account on a legacy address';

  alter table legacy_account add column dup_seq integer not null default 0;

  -- The canonical row of each address keeps 0. Its historical duplicates
  -- get 1, 2, ... So every row is inside the rule, and the exception is
  -- expressed as a FACT ABOUT THE DATA - "this address has one recorded
  -- historical duplicate" - rather than as a hole in the rule.
  with ranked as (
      select id, row_number() over (partition by email order by id) - 1 as n
        from legacy_account)
  update legacy_account a set dup_seq = ranked.n
    from ranked where ranked.id = a.id;

  drop index legacy_one_email;
  alter table legacy_account
    add constraint legacy_account_email_seq unique (email, dup_seq);

  -- And the exemption cannot be used by anything new: only dup_seq 0 is
  -- reachable by an ordinary insert, because that is the column default.
  alter table legacy_account
    add constraint legacy_dup_seq_is_historical
      check (dup_seq = 0 or legacy);

commit;

select id, email, dup_seq, legacy, note from legacy_account order by id;

\echo ''
\set ON_ERROR_STOP off

insert into legacy_account (email, note)
  values ('carol@example.com', 'the same new account, tried again');
\echo '  ERROR 23505: refused. carol@example.com + dup_seq 0 is taken.'

insert into legacy_account (email, note, dup_seq)
  values ('carol@example.com', 'trying to claim a duplicate slot', 2);
\echo '  ERROR 23514: refused. dup_seq above 0 requires the legacy flag, and'
\echo '  nothing but a reviewed statement sets that.'

\set ON_ERROR_STOP on

\echo ''
select
    count(*)                            as rows_in_the_rule,
    count(*) filter (where dup_seq > 0) as recorded_historical_duplicates
  from legacy_account;

select rule_name, ticket, target from correction_log order by id;

\echo ''
\echo 'Four properties this has and "someone disabled the constraint" does'
\echo 'not: the exception is visible in the schema, it is countable, it'
\echo 'cannot grow, and - the one form 1 lacked - no row is outside the'
\echo 'rule, so there is nowhere for a new row to hide.'
\echo ''
\echo 'The duplicate count is also a number somebody can be asked to reduce,'
\echo 'and the day it reaches zero the whole exception can be dropped in one'
\echo 'statement. A disabled constraint offers neither.'
