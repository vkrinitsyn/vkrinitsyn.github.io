-- 04-ambiguous-error/kill.sql - cut the answer off in flight.
--
-- Illustrative. Run in terminal 2 while pay.sql is waiting. It finds the
-- session by application_name, so no pid has to be typed by hand.
\set ON_ERROR_STOP on

select pid, application_name, state,
       pg_terminate_backend(pid) as terminated
  from pg_stat_activity
 where application_name = 'ambiguous-payer'
   and pid <> pg_backend_pid();

select 'terminal 1 now sees a broken connection, which is indistinguishable'
       ' from "the write never happened"' as what_the_client_sees;
