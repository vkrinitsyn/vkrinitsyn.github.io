#!/bin/sh
# 21-one-owner/levels.sh - which commit levels a placed table is refused at
# configuration time, which are capped at commit, and how many copies exist
# when the client is answered.
#
# Illustrative: needs a cluster. Nothing here was run for the book.
#
# levels.py enumerates this from the three chapters' arithmetic. This is the
# same question put to a cluster, and it can tell apart three outcomes that
# the arithmetic can only predict:
#
#   REFUSED WHEN WRITTEN     the configuration row will not go in. An error
#                            at configure time, before any row is written.
#
#   CAPPED AT COMMIT         the configuration goes in, the write commits,
#                            and fewer nodes hold the row than were asked
#                            for. Chapter 19 says this warns; whether the
#                            warning names the table is unpublished.
#
#   WAITED                   the write does not come back. statement_timeout
#                            turns that into 57014 instead of a hung session,
#                            and it is the outcome that would mean the cap
#                            did not apply.
#
# The point of running it is that those three are indistinguishable in a
# design document and obvious in a terminal.
#
# Environment, because no lab host belongs in a file:
#
#   NODES        every node, space separated - the write originates on the
#                first and every one of them is asked for the row
#   TBL          the table to place (it is created and dropped)
#   TIMEOUT_MS   statement_timeout for the write, default 5000
#   SETTLE       seconds to wait before the second census, default 3
#
# And the placement and level rows, encoded by the operator tool rather than
# written out here - one variable per configuration under test. Leave any of
# them unset and that configuration is skipped and reported as skipped.
#
#   CFG_RING     place the table on the ring, one owner per key
#   CFG_NONE     commit level none
#   CFG_NODES0   commit level nodes, count 0
#   CFG_NODES2   commit level nodes, count 2
#   CFG_NODES3   commit level nodes, count 3
#   CFG_HALF     commit level half
#   CFG_ALL      commit level all
#
#   NODES="host-a host-b host-c" TBL=placed_probe ./levels.sh

set -u

: "${NODES:?set NODES to every node, space separated}"
: "${TBL:?set TBL to the table name to place}"
TIMEOUT_MS="${TIMEOUT_MS:-5000}"
SETTLE="${SETTLE:-3}"
HOME_NODE="$(echo "$NODES" | awk '{print $1}')"

say() { echo ""; echo "=== $*"; }

# Writing a configuration row: the encoded value arrives as a psql variable
# from the operator tool and is never written out here. Kept as one -c string
# so the exit status is psql own, not that of a pipeline stage after it.
SET_RULE="insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.' || :'tbl', :'cfg')
on conflict (module, name) do update set value = excluded.value;"

# Ask every node whether it holds the row, directly, rather than asking one
# node what it thinks the others have. ex/p1/20-zone-write does the same, for
# the same reason: the apply point is what is under test.
census() {
    _k="$1"
    _n=0
    for h in $NODES; do
        _v=$(psql -X -q -A -t -h "$h" \
                  -c "select count(*) from $TBL where id = $_k" 2>/dev/null)
        case "$_v" in
            ''|*[!0-9]*) _v=x ;;
        esac
        printf '%s=%s ' "$h" "$_v"
        if [ "$_v" = "1" ]; then _n=$((_n + 1)); fi
    done
    printf '| holders=%s\n' "$_n"
}

say "0. the cluster, and the table"
echo "origin:  $HOME_NODE"
echo "nodes:   $NODES"
echo "table:   $TBL"
echo "timeout: ${TIMEOUT_MS}ms   settle: ${SETTLE}s"

psql -X -q -h "$HOME_NODE" <<SQL
drop table if exists $TBL;
create table $TBL (id int primary key, n int);
SQL

say "1. place it on the ring"
if [ -n "${CFG_RING:-}" ]; then
    out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
               -v tbl="$TBL" -v cfg="$CFG_RING" -c "$SET_RULE" 2>&1)
    if [ $? -eq 0 ]; then
        echo "placed."
    else
        echo "the placement rule was REFUSED when written:"
        echo "$out" | sed 's/^/      /'
        echo "nothing below would be the placed case, so stop here and read"
        echo "the error - every level that followed would be measuring an"
        echo "unplaced table and saying so."
        exit 1
    fi
else
    echo "CFG_RING unset - the table has no placement rule, so every level"
    echo "below is the unplaced case. That is a useful run of its own: it is"
    echo "the control, and levels.py part 4 is the row to compare it with."
fi

echo ""
echo "--- the resolved rule, printed and not parsed"
psql -X -h "$HOME_NODE" -v tbl="$TBL" <<'SQL'
select x.name as field, x.module, x.value
  from json_to_recordset(
         yt_info('a:' || current_database() || '.public.' || :'tbl'))
       as x(name text, module text, value text)
 order by 1;
SQL

say "2. each level: written, then written to"
echo ""
echo "Three outcomes to tell apart, and the error code is what tells them:"
echo "a configure-time refusal never reaches the write; 57014 is the write"
echo "waiting; anything else on the write is a refusal at commit."
echo ""

k=0
for lv in none nodes0 nodes2 nodes3 half all; do
    k=$((k + 1))
    eval "cfg=\${CFG_$(echo "$lv" | tr 'a-z' 'A-Z'):-}"
    echo "--------------------------------------------------------------"
    echo "level $lv   key $k"
    if [ -z "$cfg" ]; then
        echo "  SKIPPED: CFG_$(echo "$lv" | tr 'a-z' 'A-Z') is unset."
        continue
    fi

    # (a) does the configuration row go in at all?
    out=$(psql -X -q -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
               -v tbl="$TBL" -v cfg="$cfg" -c "$SET_RULE" 2>&1)
    if [ $? -eq 0 ]; then
        echo "  configured."
    else
        echo "$out" | sed 's/^/      /'
        echo "  REFUSED WHEN WRITTEN - the guardrail, and the level never"
        echo "  reached a commit. This is the loud outcome."
        continue
    fi

    # (b) one write, with a timeout so a wait is a code and not a hang
    out=$(psql -X -q -A -t -v ON_ERROR_STOP=1 -h "$HOME_NODE" \
               -c "set statement_timeout = $TIMEOUT_MS" \
               -c "insert into $TBL (id, n) values ($k, $k)" 2>&1)
    rc=$?
    if [ $rc -eq 0 ]; then
        echo "  committed."
    else
        echo "  write did NOT commit:"
        echo "$out" | sed 's/^/      /'
        case "$out" in
            *57014*) echo "  57014 - it waited. The cap did not apply here," ;;
            *) echo "  a refusal at commit rather than at configure time," ;;
        esac
        echo "  which is the outcome levels.py cannot predict."
        continue
    fi

    # (c) who holds it when the client has been answered, and who later
    printf '  at commit:  '
    census "$k"
    sleep "$SETTLE"
    printf '  after %ss:   ' "$SETTLE"
    census "$k"
done

say "3. what to read out of it"
cat <<'TXT'
The holders count at commit is the number the chapter is about. On a
one-owner table levels.py says it is 1 for every level that commits, and
the second census is where the other copies turn up - by the asynchronous
apply, after the client was answered.

So the two lines per level are the finding, and the gap between them is
the window. If they are equal, nothing arrived afterwards. If the first
is 1 and the second is 6, the level bought nothing and the apply did all
of it.

Three things worth more than the numbers:

  * Which levels were REFUSED WHEN WRITTEN. levels.py part 2 predicts half
    and all, and predicts that nodes3 - the same promise spelled with a
    written count - is accepted instead. If this run refuses nodes3 too,
    that part of the chapter is wrong and this file is how you would know.

  * Whether a capped commit says anything. Chapter 19 says the cap warns.
    Nothing in this script can see a warning, so check the server log for
    the configured table name after a capped level.

  * 57014 anywhere. A wait means the write asked for acknowledgements the
    party could not supply and the cap did not save it, which is chapter
    19's own account of what fixing only the visible half of its defect
    would have produced.
TXT

say "4. what this file cannot show"
cat <<'TXT'
* The ring. There is no call named in this book that returns which node
  owns a key, so the census asks every node and counts the answers rather
  than checking the answer against the owner. ex/p1/21-ring-move is the
  ring with no cluster at all.

* Why a level was refused. The error is the error; whether the refusal
  came from the commit-mode guardrail or from something else about the
  configuration row is not in it.

* The window, as a duration. SETTLE is a wait chosen by hand, and two
  censuses are two readings rather than a measurement. Nothing here times
  the apply.

* Whether the second census is complete. A node that is behind answers 0
  and a node that is down answers x, and the difference matters: x is a
  node that was not asked, not a node without the row.

* And it leaves the table in place of the configuration rows it wrote.
  Drop the table and remove its yt_config row before the next run, or the
  rule from this run resolves against the next one.
TXT
echo ""
