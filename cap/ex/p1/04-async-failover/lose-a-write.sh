#!/usr/bin/env bash
# 04-async-failover/lose-a-write.sh - acknowledge a write, then lose it.
#
# Illustrative: needs a plain PostgreSQL primary with one streaming standby, and
# the ability to stop the primary and promote the standby. No cluster, no
# extension.
#
#   export PRIMARY=host:port STANDBY=host:port
#   ./lose-a-write.sh async      # the loss
#   ./lose-a-write.sh sync       # the same sequence, guaranteed
#
# How the primary is stopped and the standby promoted differs by installation,
# so those two steps are left to STOP_PRIMARY and PROMOTE_STANDBY, which the
# script requires rather than guesses:
#
#   export STOP_PRIMARY='sudo systemctl stop postgresql@18-main'
#   export PROMOTE_STANDBY='sudo -u postgres pg_ctlcluster 18 standby promote'
#
# It refuses to run if either instance is not in the role it expects.
set -uo pipefail

MODE=${1:-async}
P=${PRIMARY:?set PRIMARY to host:port of the primary}
S=${STANDBY:?set STANDBY to host:port of the standby}
STOP=${STOP_PRIMARY:?set STOP_PRIMARY to the command that stops the primary}
PROMOTE=${PROMOTE_STANDBY:?set PROMOTE_STANDBY to the command that promotes it}
DB=${DB:-postgres}
PSQL=${PSQL:-psql}

say() { printf '\n=== %s\n' "$*"; }
on()  { "$PSQL" -h "${1%%:*}" -p "${1##*:}" -d "$DB" -qtAX -c "$2"; }

say "0. checking that each instance is the role this script expects"
pr=$(on "$P" "select pg_is_in_recovery()")
st=$(on "$S" "select pg_is_in_recovery()")
printf '  primary  %s : in recovery = %s (want f)\n' "$P" "$pr"
printf '  standby  %s : in recovery = %s (want t)\n' "$S" "$st"
if [ "$pr" != "f" ] || [ "$st" != "t" ]; then
    echo "  refusing to run: the roles are not what PRIMARY and STANDBY say" >&2
    exit 2
fi

case "$MODE" in
async) on "$P" "alter system set synchronous_standby_names = ''" > /dev/null
       on "$P" "alter system set synchronous_commit = 'local'" > /dev/null ;;
sync)  on "$P" "alter system set synchronous_standby_names = '*'" > /dev/null
       on "$P" "alter system set synchronous_commit = 'on'" > /dev/null ;;
*)     echo "usage: $0 async|sync" >&2; exit 2 ;;
esac
on "$P" "select pg_reload_conf()" > /dev/null
say "1. mode = $MODE"
on "$P" "select '  synchronous_commit = ' || current_setting('synchronous_commit')
         || ', synchronous_standby_names = ''' ||
         current_setting('synchronous_standby_names') || ''''"

say "2. the table, and the write"
on "$P" "create table if not exists ack (id int primary key, note text)" > /dev/null
on "$P" "delete from ack" > /dev/null
start=$(date +%s%N)
on "$P" "insert into ack (id, note) values (1, 'the client was told this happened')"
end=$(date +%s%N)
printf '  committed and ACKNOWLEDGED in %.3f ms\n' \
       "$(awk -v a="$start" -v b="$end" 'BEGIN{print (b-a)/1000000}')"
printf '  on the primary now: %s row(s)\n' "$(on "$P" "select count(*) from ack")"

say "3. how far behind the standby is at this instant"
on "$P" "select '  primary wal = ' || pg_current_wal_lsn()"
on "$P" "select '  standby replay = ' || coalesce(replay_lsn::text, '(none)')
         || ', behind by ' ||
         coalesce(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)::text, '?')
         || ' bytes' from pg_stat_replication limit 1"
printf '  standby sees: %s row(s)\n' "$(on "$S" "select count(*) from ack" 2>/dev/null || echo '?')"

say "4. stopping the primary"
echo "  + $STOP"
eval "$STOP" || { echo "  stop failed; nothing was promoted" >&2; exit 1; }

say "5. promoting the standby"
echo "  + $PROMOTE"
eval "$PROMOTE" || { echo "  promotion failed" >&2; exit 1; }
for i in $(seq 30); do
    [ "$(on "$S" "select pg_is_in_recovery()" 2>/dev/null)" = "f" ] && break
    sleep 1
done

say "6. the verdict"
rows=$(on "$S" "select count(*) from ack")
printf '  the new primary holds %s row(s) of a write that was acknowledged\n' "$rows"
if [ "$rows" = "0" ]; then
    cat <<'TXT'
  >>> The write is GONE. The client was told it had happened; it had; it has not.
      Nothing malfunctioned: asynchronous replication means exactly this.
      Chapter 04's position is that for data something decides on, this is a
      disqualification rather than a tuning option.
TXT
else
    cat <<'TXT'
  The write survived. That is what the synchronous setting bought, at the
  latency chapter 02 measured for the same guarantee.
TXT
fi

say "afterwards"
echo "  This script does not rebuild the old primary as a standby. Do that"
echo "  before running it again, or the second run measures a different estate."
