#!/bin/sh
# 11-purge-back-to-plain/purge.sh - the way out, as a transcript.
#
# Illustrative: run on a node of your own. No host, key or path from any lab
# appears here.
#
# The chapter's four steps, in order, with the check that belongs in step 4
# rather than in a footnote, and the row census on both sides.
#
# Usage:
#   export PGHOST=... PGDATABASE=... PGUSER=...
#   ./purge.sh
#
# Steps 2 and 4 are the operator tool's and are left as named placeholders:
# inventing ytctl's flags here would be writing fiction, and a purge is not
# something to run from an invented command line.

set -eu

here=$(dirname "$0")
say() { printf '\n== %s\n' "$*"; }
pause() { printf '%s' "press enter when done: "; read _ignored; }

say "BEFORE: the census"
psql -X -f "$here/count-before.sql" | tee "$here/before.txt"

cat <<'MSG'

== STEP 1. Move the application's connections off this node.

   Not a database operation. Whatever moves traffic - a pooler, a DNS record,
   a load balancer - does it, and this step is first for a reason: every
   later step is safe precisely because nothing is writing here.

MSG
pause

cat <<'MSG'
== STEP 2. Delete this node's roster row, ON THE LEADER.

   The members retire it at once: not pinged, not counted, not waited for.
   Note the direction - the cluster is told to forget the node before the
   node is told to forget the cluster. Reversing those two leaves the other
   members waiting for a node that has stopped answering, which is a
   different and worse afternoon.

   This is the operator tool's job, on the leader, not here.

MSG
pause

say "STEP 3. DROP EXTENSION, in each database this node replicated"
cat <<'MSG'

   The sync triggers and the extension's own tables go. THE DATA STAYS.
   CASCADE is needed because the triggers depend on the extension.

MSG
printf '%s' "run DROP EXTENSION yt_cluster CASCADE now? [y/N] "
read answer
case "$answer" in
  y|Y)
    psql -X -v ON_ERROR_STOP=1 -c 'drop extension yt_cluster cascade'
    say "dropped"
    ;;
  *)
    say "skipped - run it yourself, then continue"
    pause
    ;;
esac

say "the check that belongs in step 4, not in a footnote"
psql -X -At -c "select count(*) from pg_prepared_xacts" | {
  read n
  printf 'pg_prepared_xacts: %s\n' "$n"
  if [ "$n" != "0" ]; then
    cat <<'MSG'

   STOP. A prepared transaction left with no slot to hold it STOPS
   POSTGRESQL FROM STARTING. Resolve every one of them by name before the
   next restart:

     select gid, prepared, owner, database from pg_prepared_xacts;
     commit prepared '<gid>';      -- or rollback prepared '<gid>';

   ../../p1/06-prepared/ is what these are and why they outlive their
   sessions.

MSG
    exit 1
  fi
  printf 'empty - safe to restart later\n'
}

cat <<'MSG'

== STEP 4. ytctl --purge, on this node.

   The daemon stops, its files, the cluster WAL and the include file are
   removed. PostgreSQL goes on running, and starts without the library at
   its next restart - because the include file that named it is gone, which
   is why the settings went into an include file rather than into
   postgresql.conf in the first place.

   The operator tool's job.

MSG
pause

say "AFTER: the same census, by the same file"
psql -X -f "$here/count-before.sql" | tee "$here/after.txt"

say "the comparison, which is the whole example"
if diff -u "$here/before.txt" "$here/after.txt" > "$here/census.diff"; then
  cat <<'MSG'

  IDENTICAL. Every row count and every per-table digest is unchanged, and
  the extension, the sync triggers and the prepared transactions are all
  gone.

  That is the falsifiable half of the chapter's claim, checked on your own
  data rather than taken on trust: what is left is a plain PostgreSQL server
  with all of it.

MSG
else
  cat <<'MSG'

  DIFFERENT. Read census.diff before anything else.

  Expected differences: the yt* tables are gone, yt_cluster_installed,
  sync_triggers and yt_node have become 0 or unset. Those lines are the
  purge working.

  A changed row count or a changed digest on an ordinary table is NOT
  expected and is the thing this example exists to catch.

MSG
fi

cat <<'MSG'
== the caveat, which is about the data and not the procedure

  On an unsharded cluster every node holds everything, so whichever node is
  last has the whole database and the four steps are all there is to it.

  On a SHARDED one each node holds its own part by design, and going back to
  a single server means merging those parts together first. That is the hard
  part of leaving, and it is hard in proportion to how much the sharding was
  doing while it was there. This script does not do it and does not pretend
  the census above would pass if it were needed.
MSG
