-- 12-subterm-order/interleave.sql - one node's burst of single-statement
-- transactions.
--
-- Illustrative: needs a cluster. Run on every node at the same time.
--
-- Each insert must be its own transaction, because a subterm is taken at a
-- transaction's FIRST statement - so a DO block looping a hundred inserts
-- would take one subterm and prove nothing about ordering between
-- transactions. `\gexec` sends each generated statement as its own simple
-- query, which in psql with no open BEGIN is its own transaction, and so its
-- own subterm.
--
-- Run: psql -f interleave.sql -v origin=node-a -v rounds=200

\set ON_ERROR_STOP on
\if :{?origin} \else
  \echo 'STOP: pass -v origin=<a name for this node> -v rounds=<count>'
  \quit
\endif
\if :{?rounds} \else
  \echo 'STOP: pass -v rounds=<count>'
  \quit
\endif

\timing on

-- A short random pause before the first write, so the nodes do not all start
-- on the same tick and produce a tidy block each. The interleaving is what
-- the example needs, and order.sql measures whether it happened.
select pg_sleep(random() * 0.25);

select format(
           'insert into ordered_write (origin, n) values (%L, %s);',
           :'origin', g)
  from generate_series(1, :rounds) as g;
\gexec

\timing off

select :'origin' as origin,
       count(*) as mine_here
  from ordered_write
 where origin = :'origin';

\echo ''
\echo 'done. Now run order.sql on EVERY node and compare the digests.'
