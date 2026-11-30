-- 17-the-fourth-row/tx-signin-split.sql - the fix, which is not a setting.
--
-- pgbench script, two transactions. The chapter is explicit that the fix is
-- not a configuration change: "it is to stop writing the two tables in one
-- transaction."
--
-- pgbench reports one latency per script execution, so this figure is the
-- pair - which is the number to compare with tx-signin-stamped.sql.
--
-- And the trade, stated rather than skipped: the stamp is no longer atomic
-- with the sign-in. If the second transaction fails, a client is signed in
-- whose account was not stamped. For a last-seen time that is the right
-- trade; the point is that it IS a trade and somebody has to make it.

\set client random(1, 10000)
begin;
insert into sessions (client_id, seen_at)
     values (:client, clock_timestamp())
on conflict (client_id) do update set seen_at = excluded.seen_at;
end;

begin;
update accounts set last_seen = clock_timestamp() where id = :client;
end;
