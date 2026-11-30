#!/bin/sh
# 24-stuck-prepared/stuck.sh - a lock with nobody holding it, what it costs,
# and the ceiling that stops being tuning.
#
# Illustrative: needs PostgreSQL. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no local PostgreSQL.
#
# This is the one example in the chapter that needs LESS than a cluster.
# Everything in phases 1 to 4 is plain PostgreSQL two-phase commit - PREPARE
# TRANSACTION, pg_prepared_xacts, COMMIT PREPARED - because the chapter is
# explicit that there is nothing proprietary underneath:
#
#   It is PostgreSQL's own two-phase commit.
#
# So a single node demonstrates the hazard, and that is worth saying plainly:
# the state the chapter calls severe is reachable in four statements on a
# stock PostgreSQL, with no cluster involved at all.
#
#   Why this family is severe rather than inconvenient: every one of its
#   failures ends with ROWS LOCKED BY A TRANSACTION NO SESSION OWNS, and the
#   damage spreads outward from there.
#
# The chapter's two spreading failures, and what each one teaches:
#
#   A catch-up's write of a row waited on the lock of a transaction held
#   prepared on that node - WHOSE OUTCOME THE SAME CATCH-UP HAD STILL TO
#   BRING. The catch-up never ended, no later one ran, and the node stayed
#   behind: A DEADLOCK BETWEEN A MECHANISM AND ITSELF. The fix is a bounded
#   wait - twice the statement timeout, then fail, roll back, and leave a
#   gap the next catch-up closes.
#
#   row locks were held for good by party sessions whose origin's rollback
#   never arrived [...] and the status call that was supposed to ask the
#   origin, and never answered, had itself to be fixed first. A WATCHDOG
#   THAT DOES NOT ANSWER IS WORSE THAN NO WATCHDOG, BECAUSE THE SYSTEM WAITS
#   FOR IT.
#
# And the operational consequence, which phase 5 is about:
#
#   max_prepared_transactions is the ceiling on how many of these can exist
#   at once, and the apply pool is sized from it. On a node where that
#   ceiling is too low, THE FAILURE IS NOT SLOWNESS; IT IS A REFUSED PREPARE
#   IN THE MIDDLE OF A COMMIT.
#
# Phases:
#   1  make one, and look at what it holds
#   2  what still works - a reader is unaffected, which is why this hides
#   3  what does not - a writer blocks on a lock with no session behind it
#   4  the bounded wait, which is the difference between slow and stuck
#   5  the ceiling, where the failure changes shape
#   6  finish it by name
#
# Environment:
#
#   HOST     the PostgreSQL host, default localhost
#   TBL      the table (created and dropped)
#   TIMEOUT  statement_timeout in ms for the blocked writer in phase 4,
#            default 5000. The chapter's bound is twice the statement
#            timeout, so a writer here should give up rather than hang.
#
# Optional:
#
#   CEILING_CMD  a command that sets max_prepared_transactions low and
#                restarts the server, with %s for the value. Phase 5 is
#                skipped without it, because the setting needs a restart and
#                this script will not restart anybody's database uninvited.
#
#   HOST=localhost TBL=stuck ./stuck.sh
#
# WARNING. Phase 1 deliberately creates a prepared transaction and leaves it
# held through phases 2 to 5. Phase 6 finishes it. IF THIS SCRIPT IS
# INTERRUPTED BETWEEN 1 AND 6, A PREPARED TRANSACTION IS LEFT HOLDING ROWS
# AND WILL SURVIVE A RESTART - that is the whole subject, and it is also a
# real mess on a shared server. The transaction is named so it can always be
# finished by hand:
#
#   ROLLBACK PREPARED 'cap_stuck_demo';

set -u

HOST="${HOST:-localhost}"
TBL="${TBL:-cap_stuck}"
TIMEOUT="${TIMEOUT:-5000}"
CEILING_CMD="${CEILING_CMD:-}"
GXID="cap_stuck_demo"

say() { echo ""; echo "=== $*"; }

q() { psql -X -q -h "$HOST" "$@"; }
qt() { psql -X -q -A -t -h "$HOST" "$@"; }

show_prepared() {
    q -c "select gid, prepared, owner, database from pg_prepared_xacts" \
        2>&1 | sed 's/^/    /'
}

show_locks() {
    q <<SQL 2>&1 | sed 's/^/    /'
select l.locktype, l.mode, l.granted,
       l.pid, l.transactionid::text as xid
  from pg_locks l
  left join pg_class c on c.oid = l.relation
 where c.relname = '$TBL' or l.locktype = 'transactionid'
 order by l.locktype, l.mode;
SQL
}

say "0. check the ceiling, and that nothing is already held"
echo "host: $HOST / table: $TBL"
echo "  max_prepared_transactions = $(qt -c 'show max_prepared_transactions')"
echo ""
echo "  If that is 0, PREPARE TRANSACTION is refused outright and nothing"
echo "  below runs. The chapter notes the apply pool is sized from this"
echo "  setting, so a cluster node always has it raised - a plain"
echo "  PostgreSQL usually does not."
echo ""
echo "  prepared transactions already present:"
show_prepared
echo ""
echo "  Anything listed is from an earlier run or another user. This script"
echo "  only ever touches the one it names, '$GXID'."

q <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
insert into $TBL (id, n) values (1, 10), (2, 20);
SQL

say "1. make a prepared transaction and walk away from it"
q -v ON_ERROR_STOP=1 <<SQL 2>&1 | sed 's/^/    /'
begin;
  update $TBL set n = 99 where id = 1;
prepare transaction '$GXID';
SQL
echo ""
echo "  The session that created it has gone. The transaction has not:"
show_prepared
echo ""
echo "  what it holds:"
show_locks
echo ""
echo "  That is the chapter's sentence made literal - rows locked by a"
echo "  transaction no session owns. Note there is no pid to kill, no"
echo "  session to cancel, and pg_terminate_backend has nothing to aim at."

say "2. what still works, which is why this hides"
echo "A reader is completely unaffected - MVCC gives it the pre-update row:"
q -c "select id, n from $TBL order by id" 2>&1 | sed 's/^/    /'
echo ""
echo "A write to the OTHER row is fine too:"
q -c "update $TBL set n = 21 where id = 2" 2>&1 | sed 's/^/    /'
echo ""
echo "  So the symptom is narrow: reads are normal, most writes are normal,"
echo "  and one row is immovable. On a cluster that row is immovable on one"
echo "  node, which is how the chapter's catch-up ends up deadlocked against"
echo "  a decision it was itself carrying."

say "3. what does not work"
echo "A write to row 1, with a short statement_timeout so this script does"
echo "not hang the way the defect did:"
echo ""
PGOPTIONS="-c statement_timeout=${TIMEOUT}" \
    psql -X -h "$HOST" -c "update $TBL set n = 1 where id = 1" \
    2>&1 | sed 's/^/    /'
echo ""
echo "  It must fail on the timeout. Without a timeout it waits forever, and"
echo "  forever is what the chapter found: a catch-up blocked on a lock whose"
echo "  release depended on that same catch-up continuing."

say "4. the bounded wait, which is the whole fix"
cat <<'TXT'
  The chapter's fix is not to avoid the lock - it cannot - but to BOUND THE
  WAIT: twice the statement timeout, then fail, roll back, and leave a gap
  the next catch-up closes once the prepared transaction is finished.

  Phase 3 just demonstrated the mechanism from the outside, with a
  statement_timeout standing in for it. The distinction the fix turns on:

    UNBOUNDED  the catch-up waits for a decision it was carrying, so the
               decision never arrives. The node stays behind forever and
               nothing in the surface says why - it is not an error, it is
               a wait.

    BOUNDED    the catch-up fails, rolls back, and leaves a hole. The next
               one closes it. Progress is made on everything else, and the
               one row stays wrong until the prepared transaction is
               resolved.

  The second is strictly better and it is not obviously so from inside the
  code: failing a catch-up on purpose looks like giving up. The chapter
  notes it is the same shape as chapter 22's refusal to wait forever for a
  settled state, and that pairing is the generalisable part - A MECHANISM
  THAT WAITS ON ITS OWN OUTPUT NEEDS A BOUND, not a better wait.

  This phase runs nothing. Observing the real bound needs a cluster, a
  catch-up in flight, and a prepared transaction whose decision that
  catch-up carries - which is a harness, not a shell script.
TXT

say "5. the ceiling, where the failure changes shape"
if [ -z "$CEILING_CMD" ]; then
    echo "  skipped - needs CEILING_CMD, because max_prepared_transactions"
    echo "  requires a restart and this script will not restart a database"
    echo "  it was not told it may restart."
    echo ""
    echo "  What a run would show: set it to 1, hold one prepared"
    echo "  transaction, and then try to commit an ordinary distributed"
    echo "  write. The chapter's point is that the failure is NOT SLOWNESS -"
    echo "  it is a refused prepare in the middle of a commit, which arrives"
    echo "  as an error on a write that had already been accepted. A setting"
    echo "  that looks like capacity tuning is a correctness boundary, and"
    echo "  the apply pool being sized from it means the two cannot be"
    echo "  tuned apart."
else
    # shellcheck disable=SC2059
    printf "$CEILING_CMD\n" 1 | sh 2>&1 | sed 's/^/    /'
    echo "  max_prepared_transactions = $(qt -c 'show max_prepared_transactions')"
    echo "  with '$GXID' already held, a second prepare:"
    q -v ON_ERROR_STOP=1 <<SQL 2>&1 | sed 's/^/    /'
begin;
  update $TBL set n = 50 where id = 2;
prepare transaction '${GXID}_2';
SQL
    echo ""
    echo "  That refusal is the finding. Read it as an application would: a"
    echo "  write that was accepted, worked, and then could not be committed."
fi

say "6. finish it by name"
echo "The chapter says the decision finishes it by name, and that is exactly"
echo "what the SQL looks like - the gid is the only handle there is:"
echo ""
q -c "rollback prepared '$GXID'" 2>&1 | sed 's/^/    /'
echo ""
echo "  prepared transactions now:"
show_prepared
echo ""
echo "  and the write that was blocked in phase 3:"
q -c "update $TBL set n = 1 where id = 1" 2>&1 | sed 's/^/    /'
q -c "select id, n from $TBL order by id" 2>&1 | sed 's/^/    /'
echo ""
echo "  It succeeds immediately. The lock was never contended - it was"
echo "  orphaned, and the only thing that could release it was a decision"
echo "  naming it. On a cluster that decision comes from the origin, which"
echo "  is why the chapter's second failure - a status call that never"
echo "  answered - held rows for good: the name was known and the answer"
echo "  was not."
echo ""
echo "cleanup: drop table $TBL when finished."
echo ""
