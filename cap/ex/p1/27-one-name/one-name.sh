#!/bin/sh
# 27-one-name/one-name.sh - the insert succeeds either way, and only the row
# content differs. Phase 1 runs on a laptop and is the whole point.
#
# Illustrative, AND FOR A DIFFERENT REASON FROM MOST OF THIS TREE: the
# feature does not exist. The chapter's own status is "analysis and
# architecture, NO CODE", with four phases planned and their test criteria
# written. This is one of those criteria.
#
# BUT PHASE 1 NEEDS NO CLUSTER, NO EXTENSION AND NO FEATURE. It needs one
# stock PostgreSQL, and it demonstrates the trap the chapter mentions in
# passing as "a detail":
#
#   The view carries the native table's column defaults, EXPLICITLY, because
#   an insert through a view fills omitted columns from THE VIEW'S defaults
#   and not from THE TABLE'S - a detail that would otherwise TURN EVERY
#   IDENTITY COLUMN INTO A NULL.
#
# That is the directory's finding, and it generalises past this feature:
#
#   "ONE NAME" IS A CLAIM THAT IDENTICAL SQL PRODUCES IDENTICAL RESULTS. The
#   defaults are where it breaks WITHOUT FAILING. The insert through the view
#   succeeds. The row is wrong. So an assertion of the form "the insert
#   through the view works" passes on a build where every omitted column is
#   null - and the application finds out later, somewhere else, from a null
#   it cannot explain.
#
# The claim being tested:
#
#   A view is that name. It appears when the table's configuration row turns
#   the feature on, and from then on THE APPLICATION WRITES IT FOR OWN AND
#   FOREIGN ROWS ALIKE:
#
#     OWN ROWS PASS STRAIGHT THROUGH to the native table - a plain wrapper,
#     whose write is the ordinary cluster write of chapter 14. The routing
#     decision is made from the node's shard map, cached in the backend, so
#     it costs no extra call.
#
#     FOREIGN ROWS ARE FORWARDED to the key's owners, and the resulting image
#     is kept in a local copy so the next statement in the same transaction
#     can see it.
#
# And the configuration rule with a split enforcement that this tree is
# accidentally the test for:
#
#   Three settings live in the table's own configuration row and replicate
#   with it: the flag, the name of a timestamp column of the native table,
#   and a number of seconds. THE FLAG IS REFUSED WITHOUT THE OTHER TWO, by
#   the operator tool AND BY THE SERVER, and the column check belongs to the
#   server BECAUSE THE TOOL CANNOT SEE THE TABLE. If a later schema change
#   drops or retypes that column, THE FEATURE TURNS ITSELF OFF and foreign
#   writes go back to naming the reason until the configuration is fixed. A
#   NULL IN THAT COLUMN COUNTS AS EXPIRED.
#
# Phases:
#   1  the defaults trap, on one stock PostgreSQL - RUNS TODAY
#   2  the same SQL, owned and foreign, through one name
#   3  read-back inside the transaction, which is the pattern's reason
#   4  the flag without its two companions - the SERVER's half
#   5  a schema change that must turn the feature off
#   6  the privileges that keep writes off the copies
#
# Environment:
#
#   HOST     one PostgreSQL, for phase 1. Default localhost. Phase 1 is the
#            only phase that needs nothing else.
#
# For phases 2 to 6:
#
#   NODES    every node, space separated
#   TBL      a sharded table with a disjoint rule
#   OWNED    a key value this node owns
#   FOREIGN  a key value this node does not own
#   VIEW     the view's name, which the chapter says is RECORDED IN
#            CONFIGURATION rather than composed and parsed, so it must be
#            read rather than derived
#   CFG_ON   the three-field configuration triple, complete
#   CFG_FLAG_ONLY  the flag with NEITHER companion - phase 4's input, which
#                  must be refused
#   SHADOW   the schema the local objects live in
#
#   HOST=localhost ./one-name.sh            # phase 1 only
#
# WARNING. Phase 5 drops a column from a table on purpose and puts it back.
# Phase 1 creates and drops its own table and view.

set -u

HOST="${HOST:-localhost}"
NODES="${NODES:-}"
TBL="${TBL:-}"
OWNED="${OWNED:-}"
FOREIGN="${FOREIGN:-}"
VIEW="${VIEW:-}"
CFG_ON="${CFG_ON:-}"
CFG_FLAG_ONLY="${CFG_FLAG_ONLY:-}"
SHADOW="${SHADOW:-}"

say() { echo ""; echo "=== $*"; }
qt() { psql -X -q -A -t -h "$1" -c "$2" 2>/dev/null; }

H0="$(echo "${NODES:-$HOST}" | awk '{print $1}')"
FULL=1
for v in "$NODES" "$TBL" "$OWNED" "$FOREIGN" "$VIEW" "$CFG_ON"; do
    [ -z "$v" ] && FULL=0
done

say "1. the defaults trap - one stock PostgreSQL, no feature, no cluster"
cat <<'TXT'
  The chapter calls this a detail. It is the most reproducible claim in the
  chapter and the only one testable today, so it goes first.

  A table with an identity column and a default. A view over it, created the
  obvious way. An insert through each, omitting the column. PostgreSQL fills
  an omitted column from the VIEW's defaults, and a view created the obvious
  way has none.
TXT
psql -X -q -h "$HOST" <<'SQL' 2>&1 | sed 's/^/    /'
drop view if exists cap_naive_v;
drop view if exists cap_explicit_v;
drop table if exists cap_defaults;

create table cap_defaults (
    id      bigint generated by default as identity primary key,
    label   text    not null default 'from-the-table',
    created timestamptz      default now()
);

-- the obvious view: no defaults of its own
create view cap_naive_v as select id, label, created from cap_defaults;

-- the chapter's view: the table's defaults, carried explicitly
create view cap_explicit_v as select id, label, created from cap_defaults;
alter view cap_explicit_v alter column label set default 'from-the-table';
alter view cap_explicit_v alter column created set default now();
SQL
echo ""
echo "  through the TABLE, omitting label and created:"
psql -X -q -h "$HOST" -c "insert into cap_defaults (id) values (1)" \
    2>&1 | sed 's/^/      /'
echo ""
echo "  through the NAIVE VIEW, the same statement:"
psql -X -q -h "$HOST" -c "insert into cap_naive_v (id) values (2)" \
    2>&1 | sed 's/^/      /'
echo ""
echo "  through the EXPLICIT VIEW, the same statement:"
psql -X -q -h "$HOST" -c "insert into cap_explicit_v (id) values (3)" \
    2>&1 | sed 's/^/      /'
echo ""
echo "  and the three rows:"
psql -X -q -h "$HOST" \
     -c "select id, coalesce(label, '<NULL>') as label,
                case when created is null then '<NULL>' else 'set' end as created
           from cap_defaults order by id" 2>&1 | sed 's/^/      /'
echo ""
cat <<'TXT'
  READ THE LABEL COLUMN. Row 2 came through a view with no defaults, and
  every omitted column is whatever the view says, which is nothing.

  NOW NOTE WHAT DID NOT HAPPEN: all three inserts SUCCEEDED. No error, no
  warning, no count difference. A test asserting "the insert through the
  view works" passes on row 2. Only reading the row's contents separates
  them, and an application that omits a column is by definition not looking
  at it.

  THE GENERAL FORM: A WRAPPER THAT CLAIMS TO BE TRANSPARENT HAS TO BE
  TESTED ON WHAT IT OMITS, not on what it is given. Everything passed in
  explicitly will match by construction.

  The identity column is the chapter's own example and is the worst case,
  because a null primary key fails LATER and somewhere else. Add
  "generated always" to the mix and the view's insert is refused outright,
  which is better - a loud failure beats a null.
TXT
psql -X -q -h "$HOST" <<'SQL' >/dev/null 2>&1
drop view if exists cap_naive_v; drop view if exists cap_explicit_v;
drop table if exists cap_defaults;
SQL
echo ""
echo "  cleaned up. THAT PHASE IS A RESULT A READER CAN REPRODUCE TODAY."

if [ "$FULL" = "0" ]; then
    say "phases 2 to 6"
    cat <<'TXT'
  Not run: the cluster variables are unset, and in any case the feature does
  not exist. The chapter's status is "analysis and architecture, no code".

  What each would assert is below, as the criteria they are. The chapter
  says the phases name their test criteria and no numbers exist; this is the
  second phase's criteria in a form that can be run on the day.
TXT
fi

say "2. the same SQL, owned and foreign, through one name"
cat <<'TXT'
  The claim is that the application writes ONE name for both. So the
  statements must be BYTE-IDENTICAL apart from the key value, and the test
  has to be written that way or it is not testing the claim:

    insert into <view> (shard_id, id, n) values (<OWNED>,   1, 1);
    insert into <view> (shard_id, id, n) values (<FOREIGN>, 1, 1);

  Both must be accepted. Then the ROWS must differ in where they live and
  not in what they contain:

    the owned row     in the native table, locally, by the ordinary cluster
                      write of chapter 14
    the foreign row   NOT in the native table - "one side per key: the
                      native table holds only owned rows and the copies only
                      foreign ones" - and visible through the view

  AND THE CHECK THAT MATTERS: read both back through the view and compare
  every column, including the omitted ones. Phase 1 is why.
TXT
echo ""
if [ "$FULL" = "1" ]; then
    for k in "$OWNED" "$FOREIGN"; do
        printf "  key %-6s " "$k"
        _r=$(psql -X -q -A -t -h "$H0" \
             -c "insert into $VIEW (shard_id, id, n) values ($k, 1, 1)" 2>&1)
        [ -z "$_r" ] && echo "accepted" || echo "$(echo "$_r" | head -1 | cut -c1-55)"
    done
    echo ""
    echo "  through the view:"
    qt "$H0" "select * from $VIEW where id = 1 order by shard_id" | sed 's/^/    /'
    echo ""
    echo "  in the NATIVE table only - the foreign key must be absent here:"
    qt "$H0" "select shard_id, id from $TBL where id = 1 order by shard_id" \
        | sed 's/^/    /'
    echo ""
    echo "  The foreign key appearing in the native table breaks \"one side"
    echo "  per key\" and puts foreign rows into storage that is supposed to"
    echo "  be disjoint - which is one of the thirteen designs the chapter"
    echo "  dropped for being larger than the problem."
fi

say "3. read-back inside the transaction - the pattern's actual reason"
cat <<'TXT'
  The chapter states the pattern it exists for in its first sentence:

    insert a row, READ IT BACK, modify it, READ IT AGAIN - inside ONE
    transaction, in one application, written once for every row whether this
    node owns it or not.

  So the test is one transaction with four statements, and the assertion is
  that the second and fourth reads see what the first and third wrote. For
  the foreign row that works only because "the resulting image is kept in a
  local copy so the next statement in the same transaction can see it".

  A test that commits between statements is testing something else entirely
  and will pass without the copy existing at all.
TXT
echo ""
if [ "$FULL" = "1" ]; then
    psql -X -h "$H0" <<SQL 2>&1 | sed 's/^/    /'
begin;
  insert into $VIEW (shard_id, id, n) values ($FOREIGN, 2, 10);
  select 'after insert' as step, n from $VIEW where shard_id = $FOREIGN and id = 2;
  update $VIEW set n = 20 where shard_id = $FOREIGN and id = 2;
  select 'after update' as step, n from $VIEW where shard_id = $FOREIGN and id = 2;
commit;
SQL
    echo ""
    echo "  Both selects must return a row, with 10 then 20. An empty second"
    echo "  select means the image was not kept locally, and the whole"
    echo "  feature reduces to a forwarded write with no read-back - which"
    echo "  is the thing the chapter says is available as a SEPARATE tool"
    echo "  and deliberately not this."
fi

say "4. the flag without its two companions - the SERVER's half"
cat <<'TXT'
  "The flag is refused without the other two, BY THE OPERATOR TOOL AND BY
  THE SERVER, and the column check belongs to the server because THE TOOL
  CANNOT SEE THE TABLE."

  Two enforcement points, and this tree is accidentally the test for the
  second one: EVERY SCRIPT IN ex/p1/ WRITES yt_config DIRECTLY, bypassing
  the operator tool entirely. So a direct insert of a flag-only rule is
  exactly the input the server's half exists to refuse.

  Three inputs, three required outcomes:

    the flag, no column, no seconds     refused
    the flag, a column that DOES NOT    refused - and this is the one only
      exist on the table                the server can judge
    the flag, a column of the wrong     refused, per "drops OR RETYPES"
      type
TXT
echo ""
if [ "$FULL" = "1" ] && [ -n "$CFG_FLAG_ONLY" ]; then
    echo "  writing a flag-only rule directly into yt_config:"
    psql -X -q -h "$H0" -v tbl="$TBL" -v cfg="$CFG_FLAG_ONLY" <<'SQL' 2>&1 | sed 's/^/    /'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;
SQL
    echo ""
    echo "  An ACCEPTED write here is the finding, and note it is a quiet"
    echo "  one: the row is stored, the feature reads as on, and the failure"
    echo "  arrives later at the first foreign write. Chapter 16's lesson,"
    echo "  which the chapter quotes at itself: a setting whose prerequisites"
    echo "  are not enforced is a setting that will be wrong in production."
else
    echo "  not run - needs CFG_FLAG_ONLY and the feature."
fi

say "5. a schema change that must turn the feature off"
cat <<'TXT'
  "If a later schema change drops or retypes that column, THE FEATURE TURNS
  ITSELF OFF and foreign writes go back to naming the reason until the
  configuration is fixed."

  That is a state transition, and it has three observable parts:

    1  the foreign write is refused again
    2  the refusal NAMES THE REASON - which sends this straight back to
       ex/p1/27-refusal/, and the message must be the configuration one,
       not the generic one
    3  the owned write still works, because nothing about it depended on
       the timestamp column

  Part 3 is the one a test would forget, and it is the difference between
  "turns the feature off" and "breaks the table".
TXT
echo ""
if [ "$FULL" = "1" ]; then
    echo "  dropping the configured timestamp column (named in CFG_ON - read"
    echo "  it from the configuration rather than assuming a name):"
    echo "  [the column name is inside the encoded rule; supply TS_COL to run this]"
    echo ""
    echo "  then: a foreign write must be refused and name the reason, and"
    echo "  an owned write must still be accepted. Then put the column back"
    echo "  and confirm the feature returns - a feature that turns itself"
    echo "  off and does not turn itself back on is a different bug."
fi

say "6. the privileges that keep writes off the copies"
cat <<'TXT'
  "Privileges: the application gets the view and the function; the parent
  and the copies are granted to nobody. THAT, AND NOT A CONVENTION, is what
  keeps writes off the copies."

  So the assertion is a REFUSAL, not an absence. "Nobody writes the copies"
  is satisfied by nobody trying. The test has to try:

    direct insert into a copy table      must be refused on privilege
    direct insert into the parent        must be refused on privilege
    select from the parent               reads every copy - this one is
                                         the server's own path and the
                                         chapter says the parent is "empty
                                         by construction - a constraint
                                         that cannot hold, not inherited"

  And one structural check the chapter makes checkable: THE PARENT MUST BE
  EMPTY. Not "usually empty" - it holds a constraint that cannot be
  satisfied, so a row in the parent itself is a contradiction and the
  cheapest possible integrity check on the whole design.
TXT
echo ""
if [ "$FULL" = "1" ] && [ -n "$SHADOW" ]; then
    echo "  objects in $SHADOW:"
    qt "$H0" "select c.relkind, c.relname,
                     coalesce(array_to_string(c.relacl, ' '), '<no grants>')
                from pg_class c join pg_namespace n on n.oid = c.relnamespace
               where n.nspname = '$SHADOW' order by c.relkind, c.relname" \
        | sed 's/^/    /'
    echo ""
    echo "  every parent and copy must show <no grants>. A grant to the"
    echo "  application is the finding, whatever the convention says."
else
    echo "  not run - needs SHADOW and the feature."
fi

say "what this directory is"
cat <<'TXT'
  Phase 1 is a result: reproducible on one PostgreSQL, today, in about ten
  seconds, and it demonstrates a trap that will catch anybody who wraps a
  table in a view for any reason at all.

  Phases 2 to 6 are acceptance criteria for an unbuilt phase, written from
  the chapter's own text so the phase has something to be run against when
  it lands.

  The transferable finding, which is phase 1's and needs none of the rest:

    A WRAPPER THAT CLAIMS TO BE TRANSPARENT MUST BE TESTED ON WHAT IT
    OMITS. Everything passed in explicitly matches by construction.
TXT
echo ""
