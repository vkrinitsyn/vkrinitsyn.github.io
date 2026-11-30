#!/bin/sh
# 28-blob-modes/blob-modes.sh - two of the five modes are entirely their
# failure mode, so a run without a node loss tests three modes out of five.
#
# Illustrative: needs a cluster and an object store. NOT RUN. No output is
# shown anywhere in this directory, because the authoring machine has
# neither.
#
# The mode IS the durability contract, and the chapter tabulates it:
#
#   mode     to other nodes  to the store  when          waits for ack  kept
#   ignore   no              no            -             no             only where written
#   sync     yes             no            -             no             every node
#   copy     yes             yes           outside txn   no             every node
#   move     no              yes           inside txn    YES            nowhere
#   quick    no              yes           outside txn   YES            nowhere
#
# And two rows carry stated RISKS rather than guarantees:
#
#   QUICK CAN LOSE A COMMITTED BLOB. The client does not wait; if the node is
#   lost before the acknowledgement, OR A REBOOT CLEARS THE SPILL DIRECTORY,
#   the blob is gone ALTHOUGH ITS ROW COMMITTED. Whoever chooses quick
#   accepts that, and the result tickets record it.
#
#   MOVE CAN LEAVE AN ORPHAN OBJECT. A write that rolls back AFTER the
#   acknowledgement has put an object in the store with no row behind it. The
#   cluster deletes it ten seconds later, BUT ONLY WHEN every member says it
#   has no row of that key, no write of that key is under way here, and THE
#   OBJECT IS STILL THE ONE THIS WRITE SENT - each write names itself on its
#   object. Because a row can commit with this node left out, or with its
#   commit lost on the way back, AND THE OBJECT IS THEN THE ONLY COPY, that
#   check cannot be shortened.
#
# FINDING 1: THE HAPPY PATH COVERS THREE MODES OUT OF FIVE.
#
#   ignore, sync and copy are fully described by where the bytes end up, and
#   a quiet run settles them. move and quick ARE THEIR FAILURE MODES - the
#   chapter's entries for them are a lost commit and an orphan - so a run
#   that never loses a node or rolls back after an acknowledgement has
#   tested three modes and listed two.
#
#   This is the matrix's own shape: the "waits for the acknowledgement"
#   column is the one that produces risk, and the two modes that answer yes
#   are the two with stated risks. The column is the explanation, not a
#   coincidence.
#
# FINDING 2: QUICK'S LOSS IS REPRODUCIBLE WITHOUT LOSING A NODE.
#
#   The chapter names two routes to it: the node is lost before the
#   acknowledgement, OR A REBOOT CLEARS THE SPILL DIRECTORY. The second is
#   far cheaper - clear the spill directory while a send is pending - and it
#   reproduces the same end state: a committed row whose blob is gone.
#
#   So the most alarming entry in the table is also the most testable, and
#   nobody needs to kill a node to see it.
#
# FINDING 3: THE ORPHAN CLEANUP NEEDS THREE NEGATIVE TESTS, NOT ONE POSITIVE
# ONE.
#
#   Three conditions must all hold before a delete. A test that shows the
#   orphan disappearing proves the conditions are SUFFICIENT and says nothing
#   about whether they are CHECKED - and the chapter's reason for each one is
#   a scenario in which deleting would destroy the only copy of live data.
#   So each condition needs a case where it is violated and the delete must
#   NOT happen:
#
#     a member DOES hold a row of that key    must not delete
#     a write of that key is under way here   must not delete
#     the object is a LATER write's           must not delete - this is the
#                                             subtle one, and the reason
#                                             each write names itself on its
#                                             object
#
# FINDING 4: TWO QUEUES IN ONE CHAPTER WITH OPPOSITE POLICIES.
#
#   The analytics queue DROPS SILENTLY under pressure. The blob size limit
#   "counts what is waiting AND what is in flight, and THE STATEMENT FAILS
#   WITH A CLEAR ERROR RATHER THAN DROPPING A FILE."
#
#   Same chapter, same instinct about back-pressure, opposite answers - and
#   the difference is which side of the commit they are on. A sink runs
#   after the commit and may not fail it; a blob in move or quick is part of
#   the write and must. Worth checking both in one session, because the
#   contrast is the lesson.
#
# Phases:
#   1  the startup refusal - the cheapest test in the chapter
#   2  the matrix, happily: ignore, sync, copy
#   3  move, and an orphan built on purpose
#   4  the orphan cleanup's three conditions, as three negative tests
#   5  quick, and the loss, via the spill directory
#   6  the size limit: a clear error, not a dropped file
#   7  what the credentials must not be
#
# Environment:
#
#   NODES     every node, space separated
#   TBL       a table with a byte column (created and dropped)
#   SPILL     the spill directory, so phases 1 and 5 can touch it. The
#             chapter says it is THE DATABASE USER'S OWN directory.
#   OBJ_LS    a command listing objects for a key prefix, with %s for the
#             prefix. Every blob assertion is at the store.
#   CFG_<MODE>  one encoded rule per mode: CFG_IGNORE, CFG_SYNC, CFG_COPY,
#               CFG_MOVE, CFG_QUICK. No field layout is printed in this book.
#
# Optional:
#
#   RESTART_CMD   restart a node, with %s for the host - phase 1.
#   SIZE_LIMIT    the configured blob size limit, for phase 6.
#
#   NODES="a b c" TBL=docs SPILL=/var/lib/pg/spill OBJ_LS="..." ./blob-modes.sh
#
# WARNING. Phase 3 creates an orphan object on purpose. Phase 5 DELETES
# FILES FROM THE SPILL DIRECTORY while a send is pending, which destroys a
# committed blob - that is the subject, and it is real data loss on whatever
# table it is pointed at. Phase 1 makes the spill directory unreadable and
# restores it; an interrupted run leaves a node unable to start.

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to a table name}"
: "${OBJ_LS:?set OBJ_LS - every blob assertion is made at the object store}"
SPILL="${SPILL:-}"
RESTART_CMD="${RESTART_CMD:-}"
SIZE_LIMIT="${SIZE_LIMIT:-}"
SETTLE="${SETTLE:-5}"

H0="$(echo "$NODES" | awk '{print $1}')"
say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

objects() {
    # shellcheck disable=SC2059
    printf "$OBJ_LS\n" "$1" | sh 2>/dev/null
}

set_mode() {
    _cfg=$(eval "echo \"\${CFG_$1:-}\"")
    if [ -z "$_cfg" ]; then
        echo "    CFG_$1 unset - mode $1 not configured, skipping"
        return 1
    fi
    psql -X -q -h "$H0" -v tbl="$TBL" -v cfg="$_cfg" <<'SQL' >/dev/null 2>&1
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
    sleep "$SETTLE"
    return 0
}

# Where the bytes are, per node and at the store - the matrix's two
# right-hand columns, read rather than assumed.
where_is() {
    echo "    bytes in the database, per node:"
    for h in $NODES; do
        printf "      %-14s %s\n" "$h" \
            "$(qt "$h" "select coalesce(sum(octet_length(blob)), 0) from $TBL where id = $1")"
    done
    echo "    objects at the store for key $1:"
    objects "$TBL/$1" | head -3 | sed 's/^/      /'
}

say "0. the matrix, as the chapter gives it"
cat <<'TXT'
  mode     others  store  when         waits  kept in the database
  ignore   no      no     -            no     only where it was written
  sync     yes     no     -            no     on every node
  copy     yes     yes    outside txn  no     on every node
  move     no      yes    inside txn   YES    nowhere
  quick    no      yes    outside txn  YES    nowhere

  READ THE "WAITS" COLUMN FIRST. The two modes that wait are the two with
  stated risks, and that is not a coincidence - waiting for an
  acknowledgement is what creates a window in which the row's fate and the
  object's fate can differ.
TXT
psql -X -q -h "$H0" <<SQL >/dev/null 2>&1
drop table if exists $TBL;
create table $TBL (id bigint primary key, blob bytea);
SQL

say "1. the startup refusal - the cheapest test in the chapter"
cat <<'TXT'
  "the spill file that move and quick use is plain content on a filesystem
  THAT MAY BE MEMORY, so the directory is THE DATABASE USER'S OWN, the file
  is removed after the acknowledgement, and THE FEATURE REFUSES TO START IF
  IT CANNOT READ BACK A TEST FILE."

  A refusal at startup, on a condition that can be created with chmod. It
  costs one permission change and one restart, and it is the only assertion
  in this directory that needs no object store at all.

  Note the shape, which this part of the book keeps arriving at: THE PASS IS
  A REFUSAL. A feature that starts anyway and fails later at the first blob
  is strictly worse, because the failure then arrives on a committed write.
TXT
echo ""
if [ -z "$SPILL" ] || [ -z "$RESTART_CMD" ]; then
    echo "  skipped - needs SPILL and RESTART_CMD."
    echo ""
    echo "  Three cases worth running when they are available:"
    echo "    the directory does not exist       must refuse"
    echo "    it exists and is not writable      must refuse"
    echo "    it is writable but a written file  must refuse - this is the"
    echo "      cannot be read back                one the chapter actually"
    echo "                                         specifies, and the only"
    echo "                                         one a permission check"
    echo "                                         alone would miss"
else
    echo "  making $SPILL unreadable and restarting $H0:"
    chmod 000 "$SPILL" 2>&1 | sed 's/^/    /'
    # shellcheck disable=SC2059
    printf "$RESTART_CMD\n" "$H0" | sh 2>&1 | tail -3 | sed 's/^/    /'
    sleep "$SETTLE"
    printf "  node answering: "
    [ -n "$(qt "$H0" "select 1")" ] && echo "yes" || echo "no"
    echo "  the node may start with the FEATURE off rather than not start at"
    echo "  all - read the log, because 'refuses to start' could mean either"
    echo "  and the chapter does not distinguish them."
    chmod 755 "$SPILL" 2>&1 | sed 's/^/    /'
    # shellcheck disable=SC2059
    printf "$RESTART_CMD\n" "$H0" | sh >/dev/null 2>&1
    sleep "$SETTLE"
fi

say "2. the matrix, happily: ignore, sync, copy"
for m in IGNORE SYNC COPY; do
    echo ""
    echo "  mode $m:"
    if set_mode "$m"; then
        _id=$(echo "$m" | md5sum 2>/dev/null | cut -c1-4 || echo 1)
        _id=$((0x$(printf '%s' "$_id" | tr -dc '0-9a-f' | cut -c1-3) % 900 + 10))
        psql -X -q -h "$H0" \
             -c "insert into $TBL (id, blob) values ($_id, repeat('x', 4096)::bytea)" \
            2>&1 | sed 's/^/    /'
        sleep "$SETTLE"
        where_is "$_id"
    fi
done
echo ""
cat <<'TXT'
  Against the matrix:

    ignore  bytes on ONE node, nothing at the store. Note this is the only
            mode where the blob is not on every holder, so a read on another
            node gets a row with no bytes - which is correct and will
            surprise somebody.
    sync    bytes on EVERY node, nothing at the store.
    copy    bytes on every node AND at the store. The only mode that is in
            both places, so it is the only one where the two can DISAGREE -
            and nothing in this chapter reconciles them, because chapter
            23's repair does not look at an object store either.
TXT

say "3. move, and an orphan built on purpose"
echo ""
if set_mode MOVE; then
    echo "  a committed move, first - the happy path:"
    psql -X -q -h "$H0" \
         -c "insert into $TBL (id, blob) values (2001, repeat('m', 4096)::bytea)" \
        2>&1 | sed 's/^/    /'
    sleep "$SETTLE"
    where_is 2001
    echo ""
    echo "  'kept in the database: nowhere' means every node must show 0"
    echo "  bytes and the store must hold the object. A node with bytes is"
    echo "  the mode not being applied there."
    echo ""
    echo "  now the orphan: a write that rolls back AFTER the acknowledgement."
    echo "  The acknowledgement happens inside the transaction for move, so a"
    echo "  rollback after it is just a rollback at the right moment:"
    psql -X -h "$H0" <<SQL 2>&1 | sed 's/^/    /'
begin;
  insert into $TBL (id, blob) values (2002, repeat('o', 4096)::bytea);
  select 'acknowledged by now, if move waits inside the transaction' as note;
rollback;
SQL
    sleep "$SETTLE"
    echo ""
    echo "  the row (must be absent) and the object (may be an orphan):"
    echo "    rows for 2002: $(qt "$H0" "select count(*) from $TBL where id = 2002")"
    objects "$TBL/2002" | head -3 | sed 's/^/    object: /'
    echo ""
    echo "  An object here is the documented orphan and NOT a defect. The"
    echo "  defect would be it still being there in a minute - the chapter"
    echo "  says ten seconds. Waiting:"
    sleep 15
    objects "$TBL/2002" | head -3 | sed 's/^/    after 15s: /'
    echo ""
    echo "  Gone is the pass. Still present means the cleanup did not run, or"
    echo "  one of its three conditions was not satisfied - and phase 4 is"
    echo "  about why that distinction matters."
fi

say "4. the orphan cleanup's three conditions, as three negative tests"
cat <<'TXT'
  The cleanup deletes "ONLY WHEN every member says it has no row of that
  key, no write of that key is under way here, and the object is still the
  one this write sent".

  Phase 3 showed the conditions are SUFFICIENT. It did not show they are
  CHECKED, and the chapter's reason for not shortening them is a scenario in
  which deleting destroys the only copy of live data:

    Because a row can commit WITH THIS NODE LEFT OUT, or with its commit
    LOST ON THE WAY BACK, and the object is then THE ONLY COPY, that check
    cannot be shortened.

  So three cases, and in each the delete must NOT happen:

  (a) A MEMBER DOES HOLD A ROW OF THAT KEY.
      Construct: roll back locally while the row commits elsewhere. That is
      the chapter's "committed with this node left out", and it needs a
      partition or a kill at the right instant - the hardest of the three.
      If the object is deleted here, a committed row has lost its only blob.

  (b) A WRITE OF THAT KEY IS UNDER WAY HERE.
      Construct: start a second write of the same key and hold it open
      across the ten-second window. The cleanup must defer. Easiest of the
      three and the one to run first.

  (c) THE OBJECT IS A LATER WRITE'S.
      Construct: roll back a move, then immediately write the same key
      successfully, inside ten seconds. The first write's cleanup must now
      find an object that is NOT the one it sent, and leave it alone.

      THIS IS THE ONE WORTH THE PHASE. It is the only condition that
      protects against the cleanup destroying a SUCCESSOR's data, and it is
      the reason "each write names itself on its object" exists. A cleanup
      that keys on the object's name alone passes (a) and (b) and destroys
      live data here - and the window is ten seconds, so it is rare enough
      to survive a test suite and common enough to happen.

  The check: read the object's own write identity, before and after. If the
  store exposes object metadata, that identity should be readable and is the
  only way to assert (c) rather than hope for it.
TXT
echo ""
echo "  (b), which is runnable with two sessions:"
if [ -n "$(qt "$H0" "select 1")" ]; then
    (psql -X -q -h "$H0" <<SQL >/dev/null 2>&1
begin;
  insert into $TBL (id, blob) values (2003, repeat('b', 1024)::bytea);
  select pg_sleep(20);
rollback;
SQL
    ) &
    _holder=$!
    sleep 2
    psql -X -h "$H0" <<SQL >/dev/null 2>&1
begin;
  insert into $TBL (id, blob) values (2003, repeat('c', 1024)::bytea);
rollback;
SQL
    sleep 15
    echo "    objects for 2003 while a write is still open:"
    objects "$TBL/2003" | head -3 | sed 's/^/      /'
    echo "    An object present here is the PASS: the cleanup deferred."
    wait $_holder 2>/dev/null
fi

say "5. quick, and the loss - via the spill directory, not a node kill"
echo ""
if set_mode QUICK; then
    cat <<'TXT'
  "if the node is lost before the acknowledgement, OR A REBOOT CLEARS THE
  SPILL DIRECTORY, the blob is gone ALTHOUGH ITS ROW COMMITTED."

  The second route needs no kill. Write with a large blob, so the send is
  still pending, and clear the spill directory underneath it.
TXT
    echo ""
    if [ -z "$SPILL" ]; then
        echo "  skipped - needs SPILL."
    else
        echo "  spill directory before: $(ls -1 "$SPILL" 2>/dev/null | wc -l | tr -d ' ') file(s)"
        psql -X -q -h "$H0" \
             -c "insert into $TBL (id, blob) values (3001, repeat('q', 8388608)::bytea)" \
            2>&1 | sed 's/^/    /'
        echo "  the insert returned. quick does not wait, so the send may"
        echo "  still be pending:"
        ls -1 "$SPILL" 2>/dev/null | head -3 | sed 's/^/    /'
        echo "  clearing the spill directory NOW:"
        rm -f "$SPILL"/* 2>&1 | sed 's/^/    /'
        sleep $((SETTLE * 3))
        echo ""
        echo "  the row (committed) and the object (may be gone):"
        echo "    rows for 3001: $(qt "$H0" "select count(*) from $TBL where id = 3001")"
        echo "    bytes in the database: $(qt "$H0" "select coalesce(sum(octet_length(blob)),0) from $TBL where id = 3001")"
        objects "$TBL/3001" | head -3 | sed 's/^/    object: /'
        echo ""
        cat <<'TXT'
    A ROW WITH NO BYTES AND NO OBJECT IS THE DOCUMENTED OUTCOME, and
    reproducing it is the phase's whole purpose. It is not a defect. It is
    the contract, and "whoever chooses quick accepts that".

    What makes it worth a directory: THE ROW COMMITTED. An application
    reading that row gets a successful result and no blob, with nothing
    anywhere recording that there once was one. Compare move, whose failure
    leaves an extra object; quick's leaves a hole.
TXT
    fi
fi

say "6. the size limit: a clear error, not a dropped file"
cat <<'TXT'
  "A size limit counts what is waiting AND WHAT IS IN FLIGHT, and THE
  STATEMENT FAILS WITH A CLEAR ERROR RATHER THAN DROPPING A FILE."

  TWO QUEUES IN ONE CHAPTER WITH OPPOSITE POLICIES, and the contrast is the
  lesson:

    the analytics queue    bounded, DROPS SILENTLY, never fatal
    the blob spill         bounded, FAILS THE STATEMENT, with a clear error

  Same instinct about back-pressure, opposite answers - and the difference
  is which side of the commit they are on. A sink runs AFTER the commit and
  may not fail it. A blob in move or quick is PART OF the write and must.

  So the assertion here is the inverse of ex/p1/28-one-feeder/ phase 5's: a
  silent success is the failure. Three things to check:

    the statement FAILS                  not succeeds-and-drops
    the message is CLEAR                 names the limit, not "internal
                                         error". This is chapter 03's
                                         refusal-with-a-message again
    "what is in flight" is counted       the subtle half. Fill the limit
                                         with blobs that have been SENT but
                                         not ACKNOWLEDGED, and the next
                                         statement must still be refused. A
                                         limit counting only what is waiting
                                         passes a simple test and overruns
                                         under concurrency.
TXT
echo ""
if [ -n "$SIZE_LIMIT" ]; then
    echo "  attempting a blob larger than $SIZE_LIMIT:"
    psql -X -q -h "$H0" \
         -c "insert into $TBL (id, blob) values (4001, repeat('z', $((SIZE_LIMIT * 2)))::bytea)" \
        2>&1 | sed 's/^/    /'
else
    echo "  skipped - needs SIZE_LIMIT. The third check above needs"
    echo "  concurrency as well, and it is the one that matters."
fi

say "7. what the credentials must not be"
cat <<'TXT'
  "The credentials are NOT settings - a setting NAMES A SECRET and the keys
  NEVER APPEAR IN A CONFIGURATION VALUE, which is Part 3's subject."

  That is a checkable negative and it is the right note to end on, because
  it is the one assertion here that an operator can make standing:

    no configuration value anywhere may contain a credential

  which as a check is a scan of every configuration value for anything
  resembling a key. The chapter puts the subject in Part 3, so this
  directory goes no further than saying the scan exists and belongs
  somewhere - and deliberately does not run it, because a script that
  grepped configuration rows for secrets and printed its findings would be
  the worst possible way to handle them.
TXT

say "cleanup"
echo "  drop table $TBL, remove its configuration row, and check the object"
echo "  store for anything phases 3 to 5 left - including the orphan, if the"
echo "  cleanup did not take it. Confirm $SPILL is empty and has its"
echo "  original permissions."
echo ""
