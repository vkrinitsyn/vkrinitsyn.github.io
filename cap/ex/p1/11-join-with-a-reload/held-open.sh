#!/bin/sh
# 11-join-with-a-reload/held-open.sh - a connection that outlives the install.
#
# Illustrative: run on a server of your own that is about to become node 1.
# No host, key or path from any lab appears here.
#
# The chapter's claim, which this is written to check:
#
#   the first replicated write in a backend loads the library, and the commit
#   callback is registered inside that same transaction, INCLUDING IN
#   CONNECTIONS THAT WERE OPENED BEFORE THE EXTENSION WAS INSTALLED.
#
# So the test is not "does the install work". It is: does a client that was
# already connected, and never reconnected, replicate its next write?
#
# Usage:
#   export PGHOST=... PGDATABASE=... PGUSER=...
#   export NODE_UUID=...            # this node's identity in the roster
#   ./held-open.sh
#
# The install step is left as a named placeholder rather than a command,
# because the install is the operator tool's job and inventing its flags here
# would be writing fiction.

set -eu

: "${NODE_UUID:?set NODE_UUID to this node's roster identity}"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fifo="$work/in"
mkfifo "$fifo"

say() { printf '\n== %s\n' "$*"; }

say "opening a client connection and leaving it open"
# A psql reading from a fifo stays connected until the fifo closes. Its
# backend is the thing under test: it exists before the extension does.
( psql -X -v ON_ERROR_STOP=0 -f "$fifo" ) &
client=$!
exec 3>"$fifo"

tell() { printf '%s\n' "$*" >&3; }

tell "\\echo '--- client connected, before anything is installed ---'"
tell "select pg_backend_pid() as this_backend, now() as connected_at;"
tell "create table if not exists held (id bigserial primary key, note text);"
tell "insert into held (note) values ('written before the install');"
tell "select count(*) as rows_now from held;"

sleep 2

say "the client is still connected. Install the extension now."
cat <<'MSG'

  Do this on the server, in another terminal, WITHOUT restarting PostgreSQL
  and WITHOUT touching the client above:

    1. put the include file beside postgresql.conf with
         yt.node = '<uuid>'
       (and max_prepared_transactions, if preflight.sql said you need it -
        in which case this test is not the one you are running: that needs
        a restart, and the restart kills the connection, which is the whole
        point of checking first)

    2. SELECT pg_reload_conf();

    3. CREATE EXTENSION yt_cluster;        in this database

    4. add this node's roster row on the leader

  Creating the sync trigger conflicts with writers, which is what makes each
  transaction fall wholly before or wholly after it. The client above is idle,
  so it will not be the one holding that up.

MSG
printf 'press enter when the install is done: '
read _ignored

say "now the SAME connection writes again - it has never reconnected"
tell "\\echo '--- same backend, after the install ---'"
tell "select pg_backend_pid() as this_backend;"
tell "insert into held (note) values ('written after the install, same connection');"
tell "select id, note from held order by id;"

sleep 2

say "and this is the line that matters"
tell "\\echo '--- did the second write reach the cluster? ---'"
tell "select * from json_to_recordset(yt_info('E')) as x(name text, value text);"

sleep 2
exec 3>&-
wait "$client" || true

cat <<'MSG'

Read the output in this order:

  1. this_backend is the SAME number before and after the install. If it
     changed, the connection was dropped and this test proved nothing.
  2. both rows are in `held`.
  3. the second write is on the other nodes and the first is not - the first
     happened before the trigger existed, so it reached no peer, and nothing
     sends it later. That is not a bug being demonstrated; it is the reason
     the forward procedure is install, back up, carry a dump, restore, add
     the node, rather than install and hope.

What this does NOT show: whether the application noticed. It should not have.
That is the claim - a reload, no restart, no reconnect, while the application
keeps writing.
MSG
