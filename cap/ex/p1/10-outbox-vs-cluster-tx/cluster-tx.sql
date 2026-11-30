-- 10-outbox-vs-cluster-tx/cluster-tx.sql - the same change, as one transaction.
--
-- Illustrative: needs a cluster, because the whole point is that the setting
-- does the work the worker was doing.
--
-- The same business change: an order is paid, and the warehouse has to know.
-- Here the warehouse's table is a table, in the same cluster, and the thing
-- that must hold across the two is a configured guarantee rather than a
-- delivery pipeline.
--
-- Run:
--   psql -v two="$CFG_TWO" -f cluster-tx.sql
--
-- The encoded value comes from the operator tool, as in
-- ../03-dictionary/configure.sql.

\set ON_ERROR_STOP on
\if :{?two} \else
  \echo 'STOP: pass -v two=... from the operator tool'
  \quit
\endif

create table if not exists orders (
    id      bigint primary key,
    state   text not null,
    paid_at timestamptz
);

create table if not exists dispatch (
    order_id bigint primary key,
    state    text not null,
    queued   timestamptz not null default now()
);

----------------------------------------------------------------------
-- THE CONFIGURATION. Two rows. This is the part that corresponds to the
-- worker, the four delivery columns, the partial index, the claim
-- function, the lag query and the pruning job in outbox.sql.
----------------------------------------------------------------------
insert into public.yt_config (module, name, value) values
  ('A', '.' || current_database() || '.public.orders',   :'two'),
  ('A', '.' || current_database() || '.public.dispatch', :'two')
on conflict (module, name) do update set value = excluded.value;

-- Read it back as the cluster resolves it, with the source of each field.
-- Assuming a configuration is how a design ends up behaving as something
-- else.
select 'orders' as tbl, x.name, x.value, x.module as source
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.orders'))
       as x(name text, module text, value text)
union all
select 'dispatch', x.name, x.value, x.module
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.dispatch'))
       as x(name text, module text, value text)
 order by 1, 2;

insert into orders values (42, 'unpaid', null)
  on conflict (id) do update set state = 'unpaid', paid_at = null;
delete from dispatch where order_id = 42;

----------------------------------------------------------------------
-- THE BUSINESS CHANGE. Two statements, one commit, and the commit is the
-- cluster's.
----------------------------------------------------------------------
begin;

  update orders set state = 'paid', paid_at = now() where id = 42;

  insert into dispatch (order_id, state) values (42, 'ready');

commit;

select o.id, o.state, d.state as dispatch_state, d.queued
  from orders o left join dispatch d on d.order_id = o.id
 where o.id = 42;

\echo ''
\echo 'That is the whole file. There is no delivery state, no attempts'
\echo 'column, no claim function, no lag metric and no pruning job, because'
\echo 'there is nothing in flight: the second row is committed with the'
\echo 'first, at the level the configuration asked for.'
\echo ''
\echo '=== what is NOT being claimed ==='
\echo ''
\echo 'This is not free, and the chapter does not pretend it is:'
\echo ''
\echo '  * the write is priced at the setting. Chapter 08 measured it on the'
\echo '    three-node rig: 2.686 ms a write at the cheap setting against'
\echo '    16.134 ms across the line, at concurrency 1 on the 80/20 mix.'
\echo '  * the far side does not scale with concurrency - 250, 280, 263 per'
\echo '    TFLOP at 1, 4 and 8 clients - so this is a cost you cannot buy'
\echo '    your way out of with load.'
\echo '  * it requires the warehouse to be a table in this cluster. A'
\echo '    warehouse that belongs to another company is the case where a'
\echo '    saga is the correct shape, and the chapter says so.'
\echo ''
\echo 'The claim is only the comparison. Both files make one commit. In one'
\echo 'of them the thing after the commit is a subsystem the application'
\echo 'owns; in the other it is a field.'
