#!/usr/bin/env sh
# The three-step contract as a CI step: write the row, wait, then deploy -
# with no bridge, so the wait is a poll of the row the CI wrote.
#
# NOT RUN for the book. The authoring machine has no PostgreSQL, no container
# runtime and no cluster, so this file and its README show NO OUTPUT at all.
# receiver.py beside it IS run, and its output is in the README; the two halves
# are different things - this one is the polling path a CI takes when it has no
# way to receive a message, and the model is the receiving path.
#
#   export NODE=...          # ONE node: the row is local, so poll where you wrote
#   export YX_DB=app
#   export VERSION=1.4       # the version the release needs
#   export WAIT_SECONDS=3600 # the CI's OWN timeout. There is no cluster-side one.
#   sh ci_wait.sh && deploy-the-app
#
# Exit status is the contract: 0 means deploy, non-zero means do not. Nothing
# else in this script is load-bearing.
#
#   0  the roll is done on every node
#   2  the roll failed, was refused, or is halted - the reason is printed
#   3  the roll was abandoned by an operator
#   4  this CI's own timeout went by with the row still open
#   5  the worker is off, so no roll will ever start
#
# It needs module M to hold a row (ex/p2/13-one-row/module_m.sql), the version
# to be readable by sge from whatever source module M names, and the change to
# be BACKWARD COMPATIBLE. Only a backward-compatible change goes before the
# app; the contract step that removes what the old code used is its own roll
# afterwards. Chapter 12 carries that rule, chapter 11 the approval before
# step 1. Nothing in this script checks it, and nothing in the product does
# either.

set -u
: "${NODE:?set NODE to the one node this CI writes and polls}"
: "${VERSION:?set VERSION to the version the release needs}"
DB="${YX_DB:-app}"
WAIT_SECONDS="${WAIT_SECONDS:-3600}"
HIST=public.sge_history

say() { printf '%s\n' "$*" >&2; }
q() { psql -X -tAq -v ON_ERROR_STOP=1 -h "$NODE" -d "$DB" -c "$1" 2>&1; }

sge_state() {
	q "select value from json_to_recordset(yt_info('E'))
	     as x(name text, module text, value text) where name = 'sge'"
}

# --- step 0: is there a worker at all? ------------------------------------
# A CI that writes a row into a cluster whose module M is empty waits for
# nothing: the worker is off and no trigger wakes anything.
STATE="$(sge_state)"
say "worker on $NODE: $STATE"
case "$STATE" in
	off*) say "module M is empty: no rolls. Nothing to wait for."; exit 5;;
esac

# --- step 1: BEFORE the app, the row -------------------------------------
# Any node will do and the leader is not required - but the row and its
# progress are LOCAL to the node it was written on, so this script writes and
# polls the same $NODE, and a CI must name a host rather than a DNS alias that
# may answer from a different node next time.
ID="$(q "insert into $HIST (source, source_type, version, msg)
         values ('roll', 'Y', '$VERSION', 'yt:roll') returning id")"
case "$ID" in
	''|*[!0-9]*) say "the row was not written: $ID"; exit 2;;
esac
say "row $ID written on $NODE for version $VERSION"

# --- step 2: WAIT --------------------------------------------------------
# With a bridge, this whole block is replaced by its HTTPS call or its Kafka
# message, and receiver.py is what handles it. With none, poll the row.
#
# A roll has NO DEADLINE: a migration can take hours, so the timeout here is
# the CI's own and nothing in the cluster shares it. A refused row, on the
# other hand, is answered quickly and puts nothing on the notify queue - which
# is exactly why a receiver that waits only for a message would wait longest
# for the cases that were decided fastest.
i=0
while [ "$i" -lt "$WAIT_SECONDS" ]; do
	MSG="$(q "select msg from $HIST where id = $ID")"
	case "$MSG" in
		yt:done)
			say "row $ID: $MSG"
			say "worker: $(sge_state)"
			# the whole cluster, as the rows have it: every node's own row for
			# the version. Run on each node when the answer matters more than
			# the request row does - ex/p2/13-away-and-back/rows.sql is why.
			say "nodes done here: $(q "select count(*) from $HIST
			                            where version = '$VERSION' and msg = 'yt:done'
			                              and coalesce(target,'') <> ''")"
			exit 0;;
		yt:abandoned)
			say "row $ID: $MSG - an operator gave this version up. No node will"
			say "finish it: fix the migration and roll a LATER version."
			exit 3;;
		yt:failed*)
			say "row $ID: $MSG"
			say "That is either a refusal or a halt, and the reason is in the"
			say "message. A halt blocks every later roll until an operator"
			say "retries or abandons it: ex/p2/13-halt-written/halt_rows.sql."
			exit 2;;
		yt:roll)
			;;                      # still going, or waiting its turn
		*)
			say "row $ID: unexpected [$MSG] - stopping rather than guessing"
			exit 2;;
	esac
	# every 30 s, say where it is. The <n> of <m> is on the node whose worker
	# holds the roll, which may not be $NODE.
	if [ $((i % 30)) = 0 ]; then
		say "t+${i}s  row $ID: $MSG   worker here: $(sge_state)"
	fi
	sleep 5
	i=$((i + 5))
done
say "this CI's own timeout of ${WAIT_SECONDS}s went by with row $ID still open."
say "The roll may still be running - a roll has no deadline - or it may be"
say "waiting for a node that is away, which it does indefinitely by design."
say "Do NOT deploy. Read the rows: ex/p2/13-away-and-back/rows.sql."
exit 4

# --- step 3: THEN deploy the app -----------------------------------------
# Not in this script. `sh ci_wait.sh && deploy-the-app` is the whole of it,
# and the exit status above is the contract.
