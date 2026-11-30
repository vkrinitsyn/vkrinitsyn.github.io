-- 10-outbox-vs-cluster-tx/consumer-view.sql - what the other side sees.
--
-- Illustrative. The two designs differ in one more way that neither file
-- above makes obvious, and it is the one a consumer cares about: WHEN the
-- change becomes visible, and what the consumer has to be able to cope with.
--
-- Run: psql -f consumer-view.sql       (plain PostgreSQL; nothing distributed)

\set ON_ERROR_STOP on

create temp table consumer_contract (
    question                            text primary key,
    outbox                              text not null,
    one_cluster_transaction             text not null
);

insert into consumer_contract values
 ('1. when can the consumer see it?',
  'after the worker delivers - commit plus worker lag, which is an SLO',
  'at the commit, at the level the table asks for'),

 ('2. can it see the change twice?',
  'YES. At-least-once: the delivery succeeded and the mark did not. Every '
  'consumer must be idempotent, which is a requirement on code written by '
  'other teams and enforced by convention',
  'no. It is a row, and reading it twice reads the same row'),

 ('3. can it see the event without the change?',
  'no - one commit, so the row and the event are atomic',
  'no - one commit'),

 ('4. can it see the change without the event?',
  'only transiently: the event is owed and durable, so the worker will '
  'deliver it. Permanently, only if the worker never runs again',
  'no'),

 ('5. in what order do events arrive?',
  'by outbox id, IF there is one worker. Two workers with SKIP LOCKED '
  'deliver out of order, and that is usually discovered after the second '
  'worker is added for throughput',
  'commit order, which is chapter 09 write-ordering fix: 298 of 300 '
  'zero-row applies became 0 of 300 when applies got one ordered consumer'),

 ('6. what does the consumer do when it is behind?',
  'nothing it can do - the lag is the producer''s. It needs a staleness '
  'tolerance written into the business process',
  'it reads at the level the table asks for, and chapter 15 is that path'),

 ('7. who finds out when it stops working?',
  'the lag metric, if somebody built it and somebody is watching it',
  'the write fails, at the writer, with a SQLSTATE - chapter 09 claim 12'),

 ('8. what happens to events in flight when the schema changes?',
  'the payload is a JSON document written by the old code and read by the '
  'new. This is a migration with no type checking in it',
  'nothing is in flight');

select question, outbox from consumer_contract order by question;

\echo ''
select question, one_cluster_transaction from consumer_contract
 order by question;

\echo ''
\echo '=== the three rows that decide which design you want ==='

select question, outbox, one_cluster_transaction
  from consumer_contract
 where question like '2.%' or question like '5.%' or question like '7.%'
 order by question;

\echo ''
\echo 'Row 2 is a requirement on other teams. Row 5 is a property that'
\echo 'changes the day somebody adds a second worker. Row 7 decides whether'
\echo 'a failure is an error at the writer or a graph nobody is looking at.'
\echo ''
\echo 'None of the eight rows makes the outbox wrong. The chapter is explicit'
\echo 'that it is the one on the list that is correct. What the table shows is'
\echo 'the SHAPE of the price: every row of the outbox column is a thing the'
\echo 'application has to know, document and maintain, and the chapter fifth'
\echo 'shared property is that the business pays for it twice - once in the'
\echo 'milliseconds a configured guarantee would have taken, and again in the'
\echo 'engineering weeks, which do not show up in any latency table.'
