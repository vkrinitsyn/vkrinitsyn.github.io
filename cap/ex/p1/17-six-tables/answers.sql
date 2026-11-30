-- 17-six-tables/answers.sql - the chapter's table, checked rather than read.
--
-- Illustrative: needs a cluster node, with schema.sql already run.
--
-- The chapter's answer table says what each of the six tables should end up
-- at. This writes those levels, reads back what is IN EFFECT, and prints a
-- verdict column. That is what "reproduced rather than believed" means: if
-- a configuration did not apply, the verdict says so instead of the reader
-- assuming the table above it describes the cluster in front of them.
--
-- Six encoded values, all from the operator tool, none written by hand:
--
--   zero      nodes count 0, sequential consistency off      sessions
--   one       nodes count 1, sequential consistency off      products
--   one_sc    nodes count 1, sequential consistency on       accounts, postings
--   one_zone  nodes count 1, sc on, with zone routing        patients
--   half_sc   half, sequential consistency on                rates
--   cfgnone   none                                           events
--
-- Run: psql -f answers.sql -v zero="$CFG_ZERO" -v one="$CFG_ONE" \
--        -v one_sc="$CFG_ONE_SC" -v one_zone="$CFG_ONE_SC_ZONE" \
--        -v half_sc="$CFG_HALF_SC" -v cfgnone="$CFG_NONE"

\set ON_ERROR_STOP off
\set VERBOSITY verbose
\pset null '-'

\if :{?zero} \else     \echo 'STOP: -v zero=...'     \quit \endif
\if :{?one} \else      \echo 'STOP: -v one=...'      \quit \endif
\if :{?one_sc} \else   \echo 'STOP: -v one_sc=...'   \quit \endif
\if :{?one_zone} \else \echo 'STOP: -v one_zone=...' \quit \endif
\if :{?half_sc} \else  \echo 'STOP: -v half_sc=...'  \quit \endif
\if :{?cfgnone} \else  \echo 'STOP: -v cfgnone=...'  \quit \endif

\echo ''
\echo '=== writing the six configuration rows ==='
\echo ''
-- `patients` is the one to watch. Chapter 16's guardrail refuses placement
-- with `half` or `all`, and the refusal arrives WHERE THE ROW IS WRITTEN
-- rather than at the first commit - so if the encoded value for
-- `one_zone` carried `half` instead of count 1, the error is here and not
-- in some later transaction. That is the guardrail working, and it is one
-- of the few places in this chapter where a wrong answer is caught for you.

insert into public.yt_config (module, name, value) values
    ('A', '.' || current_database() || '.public.accounts', :'one_sc'),
    ('A', '.' || current_database() || '.public.postings', :'one_sc'),
    ('A', '.' || current_database() || '.public.sessions', :'zero'),
    ('A', '.' || current_database() || '.public.products', :'one'),
    ('A', '.' || current_database() || '.public.events',   :'cfgnone'),
    ('A', '.' || current_database() || '.public.patients', :'one_zone'),
    ('A', '.' || current_database() || '.public.rates',    :'half_sc')
on conflict (module, name) do update set value = excluded.value;

\echo ''
\echo '=== what the chapter says, beside what is in effect ==='
\echo ''

with expected (table_name, q1, q2, q3, q4, q5, q6, chapter_says) as (
    values
      ('accounts', 'no',  'yes', 'many', 'two',         'everywhere', 'yes',
       'nodes 1, sc on'),
      ('postings', 'no',  'yes', 'many', 'two',         'everywhere', 'yes',
       'nodes 1, sc on'),
      ('sessions', 'no',  'no',  'one',  'origin only', 'everywhere', 'yes',
       'nodes 0, sc off'),
      ('products', 'no',  'no',  'one',  'two',         'everywhere', 'yes',
       'nodes 1, sc off'),
      ('events',   'no',  'no',  'one',  'zero',        '-',          'no',
       'none, commit hook'),
      ('patients', 'no',  'yes', 'one',  'two',         'by zone',    'yes',
       'nodes 1, sc on, zone routing'),
      ('rates',    'no',  'no',  'one',  'majority',    'everywhere', 'yes',
       'half, sc on')
),
effective as (
    select e.table_name,
           x.name  as field,
           x.value as value
      from expected e
      cross join lateral json_to_recordset(
             yt_info('a:' || current_database() || '.public.' || e.table_name))
           as x(name text, module text, value text)
)
select e.table_name,
       e.q1, e.q2, e.q3, e.q4, e.q5, e.q6,
       e.chapter_says,
       coalesce(
         (select string_agg(f.field || '=' || f.value, ' ' order by f.field)
            from effective f
           where f.table_name = e.table_name
             and (f.field ilike '%commit%' or f.field ilike '%node%'
                  or f.field ilike '%count%' or f.field ilike '%sequential%')),
         'NO CONFIGURATION IN EFFECT') as in_effect
  from expected e
 order by e.table_name;

\echo ''
\echo 'The last two columns are the point. Compare them by eye, in this'
\echo 'order:'
\echo ''
\echo '  1. does every row have a configuration in effect at all? A'
\echo '     "NO CONFIGURATION IN EFFECT" is the chapter'
\echo '     §Where the argument fails scenario and the most expensive'
\echo '     outcome on this page - a row that was written and is not read.'
\echo '  2. does the mode match? A table the chapter puts at `none` showing'
\echo '     a commit mode means the wrong encoded value went in.'
\echo '  3. does the count match? Count 0 and count 1 are one character'
\echo '     apart in the label and a fan-out, a prepare and a commit apart'
\echo '     in the price - ex/p1/17-the-fourth-row brackets that at 12.9 to'
\echo '     18.3 ms against 2.577.'
\echo '  4. does sequential consistency match? `rates` is the row where the'
\echo '     chapter carries a decision its own six questions do not'
\echo '     produce - questions.py part 1 is where that is set out.'
\echo ''

\echo '=== and the transaction table, which is not about tables at all ==='
\echo ''
-- §The rule the procedure cannot express: a level belongs to a table and a
-- price belongs to a transaction. The six rows above describe what each
-- table costs ALONE.

with tx (what, tables_written, runs_at) as (
    values
      ('post a payment',              'accounts, postings', 'nodes 1, sc on'),
      ('post a payment, log it',      'accounts, postings, events',
                                      'nodes 1 - none adds nothing'),
      ('sign in',                     'sessions',           'nodes 0'),
      ('sign in, touch last_seen',    'sessions, accounts',
                                      'nodes 1, sc on - THE FOURTH ROW'),
      ('publish a price change',      'products',           'nodes 1'),
      ('monthly rate update',         'rates',              'half')
)
select * from tx;

\echo ''
\echo 'Nothing in SQL derives that table: it depends on which tables each'
\echo 'transaction writes, which is in the application and not in the'
\echo 'database. That is the seventh step the chapter adds - list the'
\echo 'transactions - and it is the step a schema review skips.'
