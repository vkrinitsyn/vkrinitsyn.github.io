-- 17-the-fourth-row/tx-signin-stamped.sql - the fourth row.
--
-- pgbench script. The same sign-in, plus one harmless-looking column update
-- on `accounts` - which is at `nodes` count 1 with sequential consistency
-- on, because a balance is read and then written.
--
-- One transaction, two tables, two levels: it runs at the stronger. The
-- session row has just become an expensive write, on every sign-in,
-- forever, and cost.py says the factor is between 5.7 and 8.3.

\set client random(1, 10000)
begin;
insert into sessions (client_id, seen_at)
     values (:client, clock_timestamp())
on conflict (client_id) do update set seen_at = excluded.seen_at;

update accounts set last_seen = clock_timestamp() where id = :client;
end;
