-- 09-duplicate-account/merge.sql - the merge nobody wants to write.
--
-- Illustrative. The bill, itemised. Not "run an UPDATE to repoint the foreign
-- keys" - that part is four lines and it is the easy part. The bill is the
-- SEVEN DECISIONS that have to be made first, three of which the data cannot
-- answer.
--
-- Run: psql -f setup.sql -f merge.sql

\set ON_ERROR_STOP on

\echo '=== the seven decisions ==='

create temp table decision (
    n        int primary key,
    question text not null,
    answerable_from_the_data text not null,
    note     text not null
);

insert into decision values
 (1, 'which id survives?',
     'arbitrary',
     'The lower id is older. The higher id is the one the customer has '
     'been using. Neither fact decides it, and whichever loses, some '
     'external system holds the dead one.'),
 (2, 'which name is right?',
     'no',
     '"Dana Fletcher" or "Dana R Fletcher". Only the customer knows, and '
     'asking them is the honest answer that nobody budgets for.'),
 (3, 'what happens to two active subscriptions?',
     'no',
     'monthly-basic renewing in December and annual-pro renewing next '
     'June. Cancelling either is a refund decision. Keeping both is '
     'double billing. This is not a data question at all.'),
 (4, 'which permissions survive?',
     'no - and the safe answer is wrong too',
     'Union gives the customer admin they may never have been granted '
     'deliberately. Intersection takes away access they are using. The '
     'security answer and the support answer disagree.'),
 (5, 'which preferences survive?',
     'arbitrary, and one of them is a legal answer',
     'en-GB/marketing-yes against en-US/marketing-no. Marketing consent '
     'is not a preference to merge by coin flip; the restrictive value is '
     'the only defensible one, and that is a rule somebody has to know.'),
 (6, 'do the invoices merge?',
     'yes, and that is the trap',
     'Repointing them is trivial. The result is one account with five '
     'invoices totalling 40500 cents across two plans, which no billing '
     'report will reconcile against either plan. The unpaid one is now '
     'owed by an account that was never billed it.'),
 (7, 'what about the unique index you are about to add?',
     'yes',
     'It cannot be added until this is resolved, so every minute the merge '
     'is deferred is a minute a third duplicate can arrive. The rule is '
     'blocked by the exception to it.');

select n, question, answerable_from_the_data from decision order by n;

\echo ''
\echo '=== three of the seven cannot be answered from the data at all ==='

select n, question, note from decision
 where answerable_from_the_data like 'no%' order by n;

\echo ''
\echo '=== and the part people think the merge IS ==='

-- Four statements. This is the whole of the mechanical work, and it is not
-- the bill.
begin;

  update invoice       set account_id = 1 where account_id = 2;
  update subscription  set account_id = 1 where account_id = 2;
  update login_session set account_id = 1 where account_id = 2;

  -- permission needs a decision, not an update: a plain repoint would
  -- duplicate 'read' and 'write' and silently grant 'admin'.
  insert into permission (account_id, verb)
  select 1, verb from permission where account_id = 2
    and verb not in (select verb from permission where account_id = 1)
    and verb <> 'admin';          -- decision 4, taken: no privilege gain
  delete from permission where account_id = 2;

  -- preference is a primary key, so there is no repoint - only a choice.
  update preference set marketing = false where account_id = 1;  -- decision 5
  delete from preference where account_id = 2;

  delete from account where id = 2;

commit;

\echo ''
\echo '=== what the surviving account now looks like ==='

select
    a.id, a.email, a.name,
    (select count(*) from invoice i where i.account_id = a.id)      as invoices,
    (select sum(cents) from invoice i where i.account_id = a.id)    as cents,
    (select count(*) from subscription s
      where s.account_id = a.id and s.active)                       as active_subs,
    (select string_agg(verb, ',' order by verb) from permission p
      where p.account_id = a.id)                                    as perms,
    (select marketing from preference pr where pr.account_id = a.id) as marketing
  from account a order by a.id;

\echo ''
\echo 'One account, two active subscriptions, five invoices across two plans,'
\echo 'and a name that is a guess. The foreign keys are all valid. The'
\echo 'database is consistent and the customer record is wrong, which is the'
\echo 'distinction the whole chapter is about: a constraint would have made'
\echo 'this impossible, and nothing can make it UNDONE.'
\echo ''
\echo '=== and now the rule can finally be declared ==='

create unique index account_one_email on account (lower(email));

\echo 'Declared. It would have cost one line six months ago.'
\echo ''
\echo 'That is the bill: seven decisions, three of them needing a human, one'
\echo 'of them needing a lawyer, a subscription question that is a refund,'
\echo 'and a billing history that will not reconcile - against one line of'
\echo 'DDL. Chapter 09 point is that the comparison is not close, and that'
\echo 'the expensive side is the one that looks free at the time.'
