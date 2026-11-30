#!/bin/sh
# 29-job-as-a-row/job-row.sh - one experiment tests all three properties at
# once, and it is the one nobody runs: kill the leader mid-job.
#
# Illustrative: needs a cluster. NOT RUN. No output is shown anywhere in this
# directory, because the authoring machine has no cluster.
#
# The protocol:
#
#   Chapter 22 built it and this chapter generalises it: AN OPERATION THAT
#   TAKES TIME IS A ROW AN OPERATOR INSERTS, AND ITS PROGRESS IS A `SELECT`.
#
#   The shape, from chapter 22: REQUESTED, APPROVED, RUNNING, FLIPPED, DONE,
#   FAILED OR CANCELLED; approval BY THE LEADER ONLY; LOCKS DERIVED FROM THE
#   ACTIVE ROWS RATHER THAN HELD IN MEMORY; cancellable up to the point of no
#   return. Zone creation and deletion, a table's move between zones, a
#   split, a combine, a manual reconciliation round, a schema migration -
#   EACH IS A ROW, with its status readable from the same surface as
#   everything else.
#
# And the three properties the chapter calls the argument for it:
#
#   IT REPLICATES. The job is cluster state, so every node sees the same
#   queue and THE LEADER'S DECISION IS VISIBLE RATHER THAN REPORTED.
#
#   IT SURVIVES A RESTART, because IT WAS NEVER IN ANYONE'S MEMORY.
#
#   IT IS AUDITABLE without a separate audit mechanism: THE ROW IS THE
#   RECORD, and the history table [...] is a trigger away.
#
# THE FINDING: ONE EXPERIMENT TESTS ALL THREE, AND IT IS THE ONE NOBODY RUNS.
#
#   Take the third property's mechanism - "locks derived from the active
#   rows rather than held in memory" - and kill the leader while a job holds
#   a lock. Then ask a NEW leader for a conflicting job.
#
#     the new leader REFUSES it    the lock was derived from rows. All three
#                                  properties hold: the row replicated, it
#                                  survived the restart, and the new leader
#                                  read it rather than being told about it.
#     the new leader ACCEPTS it    the lock was in the old leader's memory
#                                  and died with it. Two operations now run
#                                  on one table.
#
#   One kill, one insert, and the answer is unambiguous. Every gentler test
#   - insert a job, read it back, see the status change - passes on an
#   implementation that keeps its locks in memory, because nothing ever
#   takes the memory away.
#
#   THAT IS WHY THIS DIRECTORY IS BUILT AROUND A KILL. Phases 1 to 3 are the
#   happy path and settle the surface; PHASE 4 IS THE ONLY PHASE THAT TESTS
#   THE DESIGN.
#
# SECOND FINDING: "VISIBLE RATHER THAN REPORTED" IS A PER-NODE ASSERTION.
#
#   An approval that is announced and an approval that is readable look
#   identical from the requesting session. The difference is whether a node
#   that was NOT involved can read the same row - so the check enumerates
#   every node and compares the approval row byte for byte, which is the
#   same per-node discipline ex/p1/26-dictionary-down/ needed for its own
#   reason.
#
# THIRD FINDING: "THE ROW IS THE RECORD" FAILS IF THE ROW IS OVERWRITTEN.
#
#   A job row that moves requested -> approved -> running -> done by UPDATE
#   ends as a row saying "done" - and who requested it, who approved it and
#   when are gone unless they are separate columns or unless the history
#   trigger of reason 3 exists. So auditability is not implied by the row's
#   existence; it is implied by the row's SHAPE. Phase 5 reads a terminal
#   row and asks what survived.
#
# Phases:
#   1  the job surface, and what this cluster will accept as a job
#   2  a job requested, approved, run and read - the happy path
#   3  the approval, on every node - visible rather than reported
#   4  THE KILL: a lock derived from rows, or a lock that died
#   5  a terminal row: what survived, and is it an audit record?
#   6  cancellation, and the point of no return
#   7  the installation problem this design pays for
#
# Environment:
#
#   NODES    every node, space separated
#
# Required, because the book describes this protocol at length across two
# chapters and PRINTS NO RELATION, NO CALL AND NO COLUMN LIST:
#
#   JOB_LIST_SQL    every job with its status
#   JOB_NEW_SQL     insert a job, with %s for a target table or zone
#   JOB_CANCEL_SQL  cancel a job, with %s for its identifier
#
# Optional:
#
#   KILL_CMD    stop a node hard, with %s for the host - phase 4. Without it
#               phase 4 is skipped, AND PHASE 4 IS THE DIRECTORY. A run
#               without it should be recorded as having tested the surface
#               and not the design.
#   START_CMD   start it again.
#   HIST_SQL    the history table of reason 3, if one exists - phase 5.
#
#   NODES="a b c" JOB_LIST_SQL="..." JOB_NEW_SQL="..." ./job-row.sh
#
# WARNING. Phase 2 starts a real operation - a move, a split, whatever
# JOB_NEW_SQL requests - and phase 4 KILLS THE LEADER WHILE IT IS RUNNING.
# That is the experiment. Expect to finish or cancel a job by hand, and do
# not point this at a cluster anybody needs.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${JOB_LIST_SQL:?set JOB_LIST_SQL - this book prints no job relation}"
: "${JOB_NEW_SQL:?set JOB_NEW_SQL - this book prints no call that requests one}"
JOB_CANCEL_SQL="${JOB_CANCEL_SQL:-}"
KILL_CMD="${KILL_CMD:-}"
START_CMD="${START_CMD:-}"
HIST_SQL="${HIST_SQL:-}"
TARGET="${TARGET:-jobdemo}"

say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

jobs_on() { qt "$1" "$JOB_LIST_SQL"; }

leader_of() {
    for h in $NODES; do
        _r=$(psql -X -q -A -t -h "$h" 2>&1 <<'SQL'
insert into public.yt_config (module, name, value)
     values ('C', '.probe.' || current_database(), 'probe')
on conflict (module, name) do update set value = excluded.value;
delete from public.yt_config where module = 'C' and name like '.probe.%';
SQL
)
        [ -z "$_r" ] && { echo "$h"; return 0; }
    done
    return 1
}

say "0. what this directory is for"
cat <<'TXT'
  Phases 1 to 3 and 5 to 6 read the surface. PHASE 4 IS THE ONLY PHASE THAT
  TESTS THE DESIGN, because every gentler test passes on an implementation
  that keeps its locks in memory - nothing ever takes the memory away.

  So a run without KILL_CMD should be recorded as having tested the surface
  and not the design, in those words.
TXT
printf "\n  KILL_CMD: %s\n" \
    "$([ -n "$KILL_CMD" ] && echo "set - phase 4 will run" || echo "UNSET - phase 4 skipped")"

say "1. the job surface"
echo "  jobs currently known, per node:"
for h in $NODES; do
    printf "  %-14s %s row(s)\n" "$h" "$(jobs_on "$h" | wc -l | tr -d ' ')"
done
echo ""
cat <<'TXT'
  Equal counts on every node is the first half of "it replicates" and the
  cheapest check in the directory. Unequal counts, with no job in flight,
  is a finding before anything else is attempted.

  The statuses the chapter names: REQUESTED, APPROVED, RUNNING, FLIPPED,
  DONE, FAILED, CANCELLED. Seven, and FLIPPED is the one worth noticing -
  it is a status between running and done that exists because chapter 22's
  move has a point where the rule changes and the data has not finished
  moving. A surface with six statuses has collapsed that distinction, and
  it is the distinction cancellation depends on.
TXT

say "2. a job requested, approved, run and read"
LEADER=$(leader_of) || LEADER=""
echo "  leader, by behaviour: ${LEADER:-NONE}"
if [ -z "$LEADER" ]; then
    echo "  no leader - approval is leader-only, so nothing below can run."
    exit 1
fi
echo ""
echo "  requesting a job for $TARGET:"
# shellcheck disable=SC2059
psql -X -q -h "$LEADER" -c "$(printf "$JOB_NEW_SQL\n" "$TARGET")" \
    2>&1 | sed 's/^/    /'
echo ""
echo "  the progress is a select, so that is what this is - five reads:"
for i in 1 2 3 4 5; do
    printf "    t+%-3ss " "$((i * 3))"
    jobs_on "$LEADER" | tail -1
    sleep 3
done
echo ""
echo "  The status must MOVE. A row stuck at requested means approval is not"
echo "  happening, and approval is leader-only - so check this really is the"
echo "  leader before concluding the approver is broken."

say "3. the approval, on every node"
cat <<'TXT'
  "the leader's decision is VISIBLE RATHER THAN REPORTED."

  Those are indistinguishable from the requesting session, which sees a
  status either way. The difference is whether a node that was NOT INVOLVED
  can read the same row - so this is a per-node comparison, byte for byte.
TXT
echo ""
for h in $NODES; do
    printf "  %-14s %s\n" "$h" "$(jobs_on "$h" | tail -1)"
done
echo ""
echo "  the same row's digest per node, which is the actual assertion:"
for h in $NODES; do
    printf "    %-14s %s\n" "$h" \
        "$(qt "$h" "select md5(string_agg(t::text, '|' order by t::text))
                      from ($JOB_LIST_SQL) t")"
done
echo ""
echo "  Identical digests is the pass. A node whose digest differs sees a"
echo "  different queue, and 'every node sees the same queue' is the first"
echo "  of the three properties."

say "4. THE KILL - a lock derived from rows, or a lock that died"
if [ -z "$KILL_CMD" ]; then
    cat <<'TXT'
  SKIPPED, and this is the phase that matters. Needs KILL_CMD.

  What a run would do:

    1  confirm a job is RUNNING and holds a lock on $TARGET
    2  KILL THE LEADER, hard - not a graceful stop, because a graceful stop
       may hand the lock over and that is a different experiment
    3  wait for a new leader
    4  ask the NEW leader for a conflicting job on the same target

  And the two outcomes, which are unambiguous:

    REFUSED   the lock was derived from the active rows. All three
              properties hold at once: the row replicated, it survived the
              restart, and the new leader READ it rather than being told.
    ACCEPTED  the lock was in the old leader's memory and died with it. Two
              operations now run on one table, and the first one's own
              status row still says running.

  Then the second half, which is just as important and easier to forget:

    5  does the ORIGINAL job resume, fail, or sit at running forever?

  A job that sits at running with nobody running it is the worst of the
  three, because the lock it derives is still in force and the operator has
  a table that can never be operated on again - and chapter 22's own
  lock-derived-from-rows design is what makes that possible. A design
  where the lock outlives the worker needs a way to declare the worker dead,
  and the book does not say there is one.

  THAT IS THE QUESTION THIS DIRECTORY WOULD MOST LIKE ANSWERED and cannot
  answer without a kill.
TXT
else
    echo "  jobs before the kill:"
    jobs_on "$LEADER" | tail -3 | sed 's/^/    /'
    echo ""
    echo "  killing the leader $LEADER:"
    # shellcheck disable=SC2059
    printf "$KILL_CMD\n" "$LEADER" | sh 2>&1 | sed 's/^/    /'
    echo "  waiting for a new leader..."
    NEW=""
    _w=0
    while [ "$_w" -lt 60 ]; do
        NEW=$(leader_of 2>/dev/null) || NEW=""
        [ -n "$NEW" ] && [ "$NEW" != "$LEADER" ] && break
        _w=$((_w + 5)); sleep 5
    done
    echo "  new leader after ${_w}s: ${NEW:-NONE}"
    if [ -n "$NEW" ]; then
        echo ""
        echo "  the job row, as the new leader reads it:"
        jobs_on "$NEW" | tail -3 | sed 's/^/    /'
        echo ""
        echo "  a CONFLICTING job on the same target - must be REFUSED:"
        # shellcheck disable=SC2059
        psql -X -q -h "$NEW" -c "$(printf "$JOB_NEW_SQL\n" "$TARGET")" \
            2>&1 | sed 's/^/    /'
        echo ""
        echo "  and the original job's status over the next 30s - does it"
        echo "  resume, fail, or sit at running with nobody running it?"
        for i in 1 2 3; do
            printf "    t+%-3ss " "$((i * 10))"
            jobs_on "$NEW" | tail -1
            sleep 10
        done
    fi
    [ -n "$START_CMD" ] && {
        echo "  restarting $LEADER:"
        # shellcheck disable=SC2059
        printf "$START_CMD\n" "$LEADER" | sh 2>&1 | sed 's/^/    /'
    }
fi

say "5. a terminal row: what survived?"
cat <<'TXT'
  "IT IS AUDITABLE without a separate audit mechanism: THE ROW IS THE
  RECORD."

  That holds only if the row's SHAPE carries the history. A job row moved
  requested -> approved -> running -> done BY UPDATE ends as a row saying
  "done", and who requested it, who approved it and when are gone - unless
  they are separate columns, or unless the history trigger of the chapter's
  reason 3 exists.

  So auditability is not implied by the row's existence. Four things a
  terminal row must still carry to be an audit record:

    who requested it        and when
    who approved it         and when - this one is the whole point, because
                            approval is leader-only and the leader may have
                            changed since
    what it did             the target, and what actually happened to it
    how it ended            done, failed or cancelled, distinguishably
TXT
echo ""
echo "  a terminal job row, in full:"
qt "$LEADER" "$JOB_LIST_SQL" 2>/dev/null | tail -1 | tr '|' '\n' | sed 's/^/    /'
echo ""
if [ -n "$HIST_SQL" ]; then
    echo "  the history table:"
    qt "$LEADER" "$HIST_SQL" | tail -10 | sed 's/^/    /'
    echo ""
    echo "  A history table makes all four survivable regardless of the job"
    echo "  row's shape, which is why the chapter mentions it in the same"
    echo "  breath - 'the database already has the machinery for that'."
else
    echo "  NO HISTORY TABLE CONFIGURED. Then everything above has to be in"
    echo "  the job row itself, and the chapter's reason 3 says a history"
    echo "  table is 'a trigger away' - which is an argument that it CAN be"
    echo "  auditable, not that it IS. Record which one this cluster has."
fi

say "6. cancellation, and the point of no return"
cat <<'TXT'
  "CANCELLABLE UP TO THE POINT OF NO RETURN."

  Two assertions, and the second is the one that needs the FLIPPED status
  from phase 1:

    before the point of no return   a cancel must be accepted AND must
                                    actually stop it. ex/p1/22-cancel-
                                    before-flip/ is where that goes, and its
                                    finding is the one to carry here: A
                                    CANCEL RESTORES THE RULE, NOT THE
                                    CLUSTER. The rows already moved stay
                                    moved.

    after it                        a cancel must be REFUSED, and the
                                    refusal must say so rather than being
                                    accepted and ignored. An accepted cancel
                                    that does nothing is chapter 25's decoy
                                    class: a mechanism that appears to
                                    exist, is used in good faith, and does
                                    nothing.
TXT
echo ""
if [ -n "$JOB_CANCEL_SQL" ]; then
    echo "  cancelling the most recent job:"
    # shellcheck disable=SC2059
    psql -X -q -h "$LEADER" -c "$(printf "$JOB_CANCEL_SQL\n" "$TARGET")" \
        2>&1 | sed 's/^/    /'
    sleep 5
    jobs_on "$LEADER" | tail -2 | sed 's/^/    /'
    echo ""
    echo "  Whether this was before or after the point of no return decides"
    echo "  which assertion applies, and the status at the moment of the"
    echo "  cancel is the only thing that says which - so read the status"
    echo "  FIRST next time, not after."
else
    echo "  skipped - needs JOB_CANCEL_SQL."
fi

say "7. the installation problem this design pays for"
cat <<'TXT'
  The chapter does not leave the cost implicit, and it is the same cost
  ex/p1/25-half-install/ is about:

    a control plane stored in the thing it controls has A
    CHICKEN-AND-EGG PROBLEM AT INSTALLATION TIME - chapter 25's
    registration deadlock, where the configuration write *was* a cluster
    write and a non-leader refused it. The principle that came out of that
    is THE OPERATOR'S SENTENCE FOR THIS WHOLE CHAPTER:

      A CLUSTER THAT CANNOT ELECT A LEADER MUST STILL BE INSTALLABLE.

  Jobs inherit that problem exactly. Approval is leader-only, so with no
  leader there is no way to approve a job - including, presumably, a job
  that would fix whatever is stopping the election. The chapter does not
  say whether any operation is exempt, and that is the one thing an
  operator would want to know on the day.

  ex/p1/25-half-install/ phase 6 is the test for the installable half, and
  it is the only phase in that directory that tests the design rather than
  the bug. The same relationship holds here: phase 4 is this directory's.
TXT

say "cleanup"
echo "  finish or cancel every job this run created - a job left at running"
echo "  derives a lock, and that lock is on $TARGET. Confirm with a read on"
echo "  every node, not just the leader."
echo ""
