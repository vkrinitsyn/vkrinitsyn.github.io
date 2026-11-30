-- 17-the-fourth-row/tx-signin.sql - the sign-in as designed.
--
-- pgbench script. One row in `sessions`, which is at `nodes` count 0 with
-- sequential consistency off - the cheapest level in the system, chosen
-- because a session row is rewritten on nearly every request, read by the
-- node that wrote it, and worth almost nothing if lost.

\set client random(1, 10000)
begin;
insert into sessions (client_id, seen_at)
     values (:client, clock_timestamp())
on conflict (client_id) do update set seen_at = excluded.seen_at;
end;
