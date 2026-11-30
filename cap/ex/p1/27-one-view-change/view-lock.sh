#!/bin/sh
# 27-one-view-change/view-lock.sh - the chapter's central PostgreSQL claim,
# measured on one stock server rather than cited.
#
# Illustrative: the product feature does not exist - the chapter's status is
# "analysis and architecture, NO CODE". BUT PHASES 1 TO 3 ARE ABOUT
# POSTGRESQL, NOT ABOUT THE PRODUCT, and they need one stock server and two
# sessions. They were still not run for this book, because the authoring
# machine has no local PostgreSQL. NO OUTPUT IS SHOWN ANYWHERE IN THIS
# DIRECTORY.
#
# The chapter says this is the part worth the chapter, and that it is a
# lesson about PostgreSQL rather than about clusters:
#
#   Revisions eleven to thirteen did the natural thing: swap the view each
#   time a copy table appears, so the view always names exactly the current
#   set. IT CANNOT WORK, and the reason is a lock ordering that cannot be
#   rearranged:
#
#     - replacing a view takes an EXCLUSIVE lock on it;
#     - a writer inside a statement on the view holds a ROW-EXCLUSIVE lock
#       on the view UNTIL ITS TRANSACTION ENDS;
#     - so a writer that waits for the swap it needs IS WAITING ON ITSELF.
#
#   The consequence in those revisions was that writers had to bounce with a
#   serialization failure every time a copy table was created - A RETRY
#   STORM BUILT INTO THE DESIGN. PARTITIONS FAIL FOR THE SAME REASON:
#   attaching a partition takes an exclusive lock on its parent.
#
#   The settled design REMOVES THE CONFLICT instead of scheduling around it.
#   There is ONE parent, which joins the view once, and copy tables join THE
#   PARENT as inherited children. JOINING A CHILD TAKES A LOCK THAT DOES NOT
#   CONFLICT with the view's readers or writers, so a copy can appear while
#   statements are running on the view. The view therefore changes exactly
#   ONCE IN ITS LIFE - at the first foreign insert or pull - which costs
#   exactly ONE SERIALIZATION FAILURE PER VIEW, EVER, for the writers in
#   flight at that instant.
#
# And the transferable form:
#
#   A LOCK YOU MUST TAKE TO CHANGE A SHARED OBJECT IS A LOCK YOU MUST NOT
#   ALREADY BE HOLDING - and in PostgreSQL a view is a shared object that
#   every writer on it holds.
#
# WHY THIS SCRIPT MEASURES RATHER THAN ASSERTS. Three lock claims are made,
# and PostgreSQL's lock levels for inheritance and partition attachment HAVE
# CHANGED ACROSS RELEASES. Taking them from the chapter and asserting them
# would be citing a version nobody named. So phases 1 to 3 each hold a lock
# in one session and time a second session's attempt, and REPORT WHAT THIS
# SERVER DOES - with its version printed, because the answer depends on it.
#
# That is also the more useful artefact: a reader choosing between a view
# swap, inheritance and partitions wants the numbers from their own server.
#
# Phases:
#   1  replacing a view, against a writer holding it - must BLOCK
#   2  joining an inherited child, against the same writer - must NOT block
#   3  attaching a partition, against the same writer - must BLOCK
#   4  what the planner sees: the catalog against the snapshot
#   5  counting view changes over a lifetime - the "exactly once" claim
#   6  the mutex: waiting instead of bouncing, and why a retry loop hides it
#   7  the drop's bounded wait
#
# Environment:
#
#   HOST    one PostgreSQL. Default localhost. Phases 1 to 4 need only this.
#   HOLD    seconds the blocking session holds its lock, default 10. The
#           measurement is whether the other session gets in within this.
#
# For phases 5 to 7, the unbuilt feature:
#
#   NODES, VIEW, SHADOW, FOREIGN   as in the other 27- directories
#
#   HOST=localhost ./view-lock.sh
#
# WARNING. Creates and drops its own tables, views and an event trigger in
# phase 5. The event trigger is dropped at the end; AN INTERRUPTED RUN LEAVES
# AN EVENT TRIGGER THAT LOGS EVERY DDL STATEMENT IN THE DATABASE. Drop it by
# hand:
#
#   drop event trigger if exists cap_view_watch;

set -u

HOST="${HOST:-localhost}"
HOLD="${HOLD:-10}"
NODES="${NODES:-}"
VIEW="${VIEW:-}"
SHADOW="${SHADOW:-}"
FOREIGN="${FOREIGN:-}"

say() { echo ""; echo "=== $*"; }
q()  { psql -X -q -h "$HOST" "$@"; }
qt() { psql -X -q -A -t -h "$HOST" "$@"; }

# Hold a row-exclusive lock on the view, in the background, for HOLD seconds.
# This is the writer the chapter describes: inside a statement on the view,
# holding its lock until the transaction ends.
hold_writer() {
    psql -X -q -h "$HOST" >/dev/null 2>&1 <<SQL &
begin;
  insert into cap_v (id, n) values (nextval('cap_seq'), 1);
  select pg_sleep($HOLD);
commit;
SQL
    HOLDER=$!
    sleep 2       # let it take the lock
}

# Time one DDL statement against that writer. The number is the finding.
time_ddl() {
    _label="$1"; _sql="$2"
    _t0=$(date +%s)
    _out=$(timeout $((HOLD + 15)) psql -X -q -h "$HOST" -c "$_sql" 2>&1)
    _dt=$(( $(date +%s) - _t0 ))
    printf "    %-34s %2ss  %s\n" "$_label" "$_dt" \
        "$(echo "$_out" | head -1 | cut -c1-30)"
    if [ "$_dt" -ge $((HOLD - 3)) ]; then
        echo "      -> BLOCKED until the writer's transaction ended"
    else
        echo "      -> did not block"
    fi
}

say "0. the server, because the answer depends on it"
qt -c "select version()" | sed 's/^/  /'
echo ""
echo "  PostgreSQL's lock levels for ALTER TABLE ... INHERIT and ATTACH"
echo "  PARTITION have changed across releases, so the three measurements"
echo "  below belong to THIS version and must be reported with it."

q <<'SQL' 2>&1 | sed 's/^/  /'
drop event trigger if exists cap_view_watch;
drop view if exists cap_v;
drop table if exists cap_child_a;
drop table if exists cap_child_b;
drop table if exists cap_parent;
drop table if exists cap_part;
drop sequence if exists cap_seq;

create sequence cap_seq;
create table cap_parent (id bigint primary key, n int);
create table cap_child_a (like cap_parent);
create table cap_child_b (like cap_parent);
create view cap_v as select id, n from cap_parent;

-- a partitioned equivalent, for phase 3
create table cap_part (id bigint, n int) partition by range (id);
create table cap_part_1 partition of cap_part for values from (0) to (1000);
SQL
echo ""
echo "  objects created. cap_v is a view over cap_parent, which will gain"
echo "  inherited children. cap_part is the partitioned alternative."

say "1. replacing a view, against a writer holding it"
cat <<'TXT'
  The premise of the whole section. One session writes through the view and
  stays in its transaction; another tries to replace the view.

  If this does not block, nothing else in the section follows - so it is the
  first measurement and not an assumption.
TXT
echo ""
hold_writer
time_ddl "create or replace view" \
    "create or replace view cap_v as select id, n from cap_parent where true"
wait $HOLDER 2>/dev/null
echo ""
cat <<'TXT'
  A block here is the chapter's first bullet, measured. Now note what makes
  it a design problem rather than an inconvenience: in the product's case the
  session that needs the swap IS the writer holding the lock, because the
  copy table it needs is created in response to its own statement. It would
  be waiting for itself, and that is not a tuning problem - it is an
  ordering that cannot be rearranged.
TXT

say "2. joining an inherited child, against the same writer"
echo "  The settled design's move. Same writer, same view, but the change is"
echo "  a child joining the PARENT rather than a new view definition:"
echo ""
hold_writer
time_ddl "alter table ... inherit" \
    "alter table cap_child_a inherit cap_parent"
wait $HOLDER 2>/dev/null
echo ""
cat <<'TXT'
  "Did not block" is what the design needs, and it is the one claim in this
  section that a reader should check on their own version rather than take
  from the chapter.

  If it DID block on this server, the settled design has the same problem as
  revisions eleven to thirteen on this version, and the chapter's "a copy can
  appear while statements are running on the view" does not hold here.
  That is a finding about the version, not about the design - and it is
  exactly why this phase measures.
TXT

say "3. attaching a partition, against the same writer"
echo "  The chapter says partitions fail for the same reason as the view"
echo "  swap. This is that claim, measured, because it is the alternative a"
echo "  reader will reach for first:"
echo ""
q -c "drop view if exists cap_pv" >/dev/null 2>&1
q -c "create view cap_pv as select id, n from cap_part" >/dev/null 2>&1
psql -X -q -h "$HOST" >/dev/null 2>&1 <<SQL &
begin;
  insert into cap_pv (id, n) values (nextval('cap_seq'), 1);
  select pg_sleep($HOLD);
commit;
SQL
HOLDER=$!
sleep 2
q -c "create table cap_part_2 (id bigint, n int)" >/dev/null 2>&1
time_ddl "attach partition" \
    "alter table cap_part attach partition cap_part_2 for values from (1000) to (2000)"
wait $HOLDER 2>/dev/null
echo ""
echo "  Blocking here is the chapter's claim. Note the comparison is the"
echo "  deliverable: three DDL operations, one writer, one server, three"
echo "  numbers. That table is worth more than any of the three alone."

say "4. what the planner sees: the catalog against the snapshot"
cat <<'TXT'
  "the writer's own transaction SEES THE NEW TABLE AT ONCE, because THE
  PLANNER TAKES THE PARENT'S CHILDREN FROM THE CATALOG rather than from the
  transaction's snapshot"

  That is a surprising claim and it has a clean experiment. One session
  opens a REPEATABLE READ transaction and reads the parent. Another session
  adds a child with rows in it. The first session reads the parent again.

    the new child's rows appear      the planner used the catalog. The
                                     design works, and this is a genuine
                                     exception to snapshot isolation that
                                     is worth knowing about on its own.
    they do not appear               the planner used the snapshot, and a
                                     writer that triggers a copy's creation
                                     cannot see the copy it just caused.
TXT
echo ""
q -c "insert into cap_child_b (id, n) select nextval('cap_seq'), 42" >/dev/null 2>&1
psql -X -h "$HOST" 2>&1 <<SQL | sed 's/^/    /'
begin isolation level repeatable read;
  select 'before' as when, count(*) from cap_parent;
  select pg_sleep(1);
SQL
echo "    [the above transaction ends with the psql session; see the note]"
echo ""
cat <<'TXT'
  THIS PHASE CANNOT BE DONE WITH SEPARATE psql INVOCATIONS, because each one
  is its own transaction - which is itself worth saying, since it is the
  commonest way a snapshot test in a shell script ends up testing nothing.

  A correct version needs one session held open while another acts: two
  coprocesses, or psql reading from a fifo, or a two-connection program. The
  shape:

    S1: begin isolation level repeatable read;
    S1: select count(*) from cap_parent;        -- takes the snapshot
    S2: alter table cap_child_b inherit cap_parent;
    S1: select count(*) from cap_parent;        -- the question
    S1: commit;

  Recorded as untested rather than inferred, because the obvious shell
  version would report the wrong answer confidently.
TXT

say "5. counting view changes over a lifetime"
cat <<'TXT'
  "The view therefore changes exactly ONCE IN ITS LIFE."

  A claim about a lifetime cannot be checked by one run of one test, because
  a test run starts with a fresh view. What CAN be checked is that the
  SECOND, THIRD and FOURTH copy creations cause no view change - and
  PostgreSQL has the right tool for it, which is an event trigger on DDL.
TXT
echo ""
q <<'SQL' 2>&1 | sed 's/^/  /'
create table if not exists cap_ddl_log (at timestamptz default now(), tag text, cmd text);

create or replace function cap_note_ddl() returns event_trigger
language plpgsql as $$
declare r record;
begin
  for r in select * from pg_event_trigger_ddl_commands() loop
    insert into cap_ddl_log (tag, cmd) values (tg_tag, r.object_identity);
  end loop;
end $$;

create event trigger cap_view_watch on ddl_command_end
  when tag in ('CREATE VIEW', 'ALTER VIEW', 'ALTER TABLE')
  execute function cap_note_ddl();
SQL
echo ""
echo "  the trigger is in place. Now several child joins in a row, which in"
echo "  the product would be several copy windows:"
q -c "alter table cap_child_a no inherit cap_parent" >/dev/null 2>&1
for c in cap_child_a cap_child_b; do
    q -c "alter table $c inherit cap_parent" >/dev/null 2>&1
    q -c "alter table $c no inherit cap_parent" >/dev/null 2>&1
done
echo ""
qt -c "select tag, count(*) from cap_ddl_log group by tag order by tag" \
    | sed 's/^/    /'
echo ""
cat <<'TXT'
  In a real run of the feature the assertion is:

    CREATE VIEW / ALTER VIEW on the shadow view   exactly 1, ever
    ALTER TABLE ... INHERIT                       once per copy window

  and the first number is the one that matters. An event trigger is the only
  way to count it without trusting the implementation to report on itself -
  which is chapter 25's second rule, demand proof not reports, applied to a
  claim about the implementation's own restraint.

  Note the event trigger is also a standing check an operator could keep: a
  second view replacement in production is a regression, and nothing else
  would notice it.
TXT
q -c "drop event trigger if exists cap_view_watch" >/dev/null 2>&1
echo "  event trigger removed."

say "6. the mutex: waiting instead of bouncing"
cat <<'TXT'
  "a writer that needs a new copy WAITS ON A PER-VIEW MUTEX while the server
  creates it, INSTEAD OF BOUNCING"

  THE TRAP: a client with a retry loop cannot tell these apart. Both end in
  a successful statement. The difference is one round trip and one
  serialization failure, and a retry loop is designed to hide exactly that.

  So the assertion is NOT "the statement succeeded". It is:

    run with retries DISABLED, and the statement must still succeed

  A build that bounces fails that immediately. A build with the mutex
  passes. And a test suite whose client retries by default - which most do,
  because the chapter's own earlier revisions required it - will report a
  pass on both.

  The second assertion, which is the one that would catch a regression: the
  statement's LATENCY at the moment a copy is created. Waiting on a mutex
  costs the creation time once. Bouncing costs a round trip plus the
  client's backoff, and shows up as a latency outlier rather than as an
  error. The chapter says nothing is measured, so no figure exists to
  compare against - but the SHAPE is checkable: one slow statement per copy
  creation and no failures.
TXT

say "7. the drop's bounded wait"
cat <<'TXT'
  The drop is the careful part of the design, and it has three properties
  each of which is a separate assertion:

    it takes an exclusive lock on THAT COPY ONLY - never the parent, never
    the view - so it waits for every transaction still holding that table,
    and A TRANSACTION KEEPS EVERY COPY IT WROTE, PULLED OR READ UNTIL IT
    ENDS;

    it runs with A SHORT LOCK TIMEOUT and is RETRIED ON THE NEXT TICK, so a
    statement that meets a pending drop waits AT MOST THAT LONG and then
    reads the parent without that table;

    it is allowed ONLY inside the shadow schema and ONLY for tables recorded
    as that view's.

  The three experiments:

    1  hold a copy in an open transaction; trigger the drop; the drop must
       NOT succeed and must NOT block anything on the parent or the view.
       The second half is the assertion - a drop that blocks the view has
       taken the wrong lock, and it would only show up under concurrency.

    2  meet a pending drop with a fresh statement and measure the wait. It
       must be BOUNDED by the lock timeout. Unbounded is the defect, and
       chapter 24's bounded wait is the same rule in a different place: a
       mechanism that waits needs a bound, not a better wait.

    3  ask the drop to remove a table OUTSIDE the shadow schema, and one
       inside it that is not recorded as this view's. Both must be refused.
       This is the only phase in the directory about blast radius, and
       "the local objects live in their own schema, SO THE CLEANUP CAN
       NEVER DROP ANYTHING OUTSIDE IT" is a claim worth testing with a
       decoy table rather than by reading the code.

  And the steady state to check afterwards: "normally there are AT MOST TWO
  COPIES PER VIEW - the current one and its predecessor until its rows
  expire." Three or more means a drop is failing silently, and the count is
  the only thing that would say so.
TXT
echo ""
if [ -n "$NODES" ] && [ -n "$SHADOW" ]; then
    echo "  copies present in $SHADOW right now:"
    qt -c "select count(*) from pg_class c
             join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = '$SHADOW' and c.relkind = 'r'" | sed 's/^/    /'
else
    echo "  not run - needs the feature."
fi

say "cleanup"
q <<'SQL' >/dev/null 2>&1
drop event trigger if exists cap_view_watch;
drop view if exists cap_v; drop view if exists cap_pv;
drop table if exists cap_child_a; drop table if exists cap_child_b;
drop table if exists cap_parent; drop table if exists cap_part;
drop table if exists cap_ddl_log; drop sequence if exists cap_seq;
drop function if exists cap_note_ddl();
SQL
echo "  done. If this run was interrupted, check for a leftover event"
echo "  trigger: drop event trigger if exists cap_view_watch;"
echo ""
echo "  THE DELIVERABLE FROM PHASES 1 TO 3 IS A THREE-ROW TABLE: view swap,"
echo "  child join, partition attach, against one writer, on a named"
echo "  PostgreSQL version. The chapter's argument rests on those three"
echo "  numbers and prints none of them."
echo ""
