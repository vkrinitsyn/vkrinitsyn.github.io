-- 11-join-with-a-reload/preflight.sql - will this install need a restart?
--
-- Illustrative, and this file alone runs on ANY PostgreSQL, cluster or not.
-- It answers the question the chapter's three-row table answers, for the
-- server you are actually looking at.
--
-- Run: psql -f preflight.sql

\set ON_ERROR_STOP on

\echo '=== the three settings ==='

select
    'max_prepared_transactions'                      as setting,
    current_setting('max_prepared_transactions')     as value,
    case when current_setting('max_prepared_transactions')::int > 0
         then 'already set - NO RESTART for this row'
         else 'at its default 0 - ONE RESTART needed, because the cluster '
              'commit is a two-phase commit and PostgreSQL refuses every '
              'PREPARE TRANSACTION at 0' end        as verdict
union all
select
    'shared_preload_libraries',
    coalesce(nullif(current_setting('shared_preload_libraries'), ''),
             '(empty)'),
    case when current_setting('shared_preload_libraries') like '%yt_cluster%'
         then 'already preloaded'
         else 'not preloaded - and that is FINE. The preload is only for a '
              'client''s OWN two-phase commit: a COMMIT PREPARED from any '
              'session must finish the cluster side first. Replication needs '
              'no preload' end
union all
select
    'yt.node',
    coalesce(current_setting('yt.node', true), '(not set)'),
    'applies on a RELOAD. This is the node''s identity in the roster';

\echo ''
\echo '=== so what does this server need? ==='

select
    case
      when current_setting('max_prepared_transactions')::int = 0
        then 'ONE RESTART, for max_prepared_transactions, then a reload'
      else 'A RELOAD ONLY. Connections stay open and the application keeps '
           'writing through the install'
    end                                              as to_join_as_a_node,
    case
      when current_setting('shared_preload_libraries') like '%yt_cluster%'
        then 'nothing further'
      else 'one more restart LATER, and only if this application issues its '
           'own PREPARE TRANSACTION - at a time when other nodes carry its '
           'traffic'
    end                                              as and_afterwards;

\echo ''
\echo '=== the include_dir, which is how the settings come out again ==='

-- The settings go in an include file beside postgresql.conf rather than into
-- it. On Debian and Ubuntu the include_dir line is on by default; on the PGDG
-- packages for Enterprise Linux it is commented out and has to be set first.
select
    name,
    coalesce(nullif(setting, ''), '(empty)') as setting,
    sourcefile
  from pg_settings
 where name in ('config_file', 'data_directory', 'hba_file');

select
    count(*) filter (where sourcefile is not null
                       and sourcefile <> current_setting('config_file'))
        as settings_from_an_included_file,
    case when count(*) filter (where sourcefile is not null
                       and sourcefile <> current_setting('config_file')) > 0
         then 'an include is already in use on this server'
         else 'nothing is included yet - check that the include_dir line in '
              'postgresql.conf is not commented out before relying on it'
    end as verdict
  from pg_settings;

\echo ''
\echo 'The point of this file is that the answer is a property of the server'
\echo 'in front of you, not of the software. A database that already runs'
\echo 'with max_prepared_transactions set - and many do, because any'
\echo 'distributed transaction manager needs it - joins with a reload.'
