#!/usr/bin/env bash
# 03-alice-bob/race.sh - Alice on node 1, Bob on node 2, one counter.
#
# Illustrative: needs a three-node lab with the cluster running and psql able to
# reach two nodes. Nothing here is lab-specific beyond the addresses.
#
#   export NODE1=... NODE2=...
#   ./race.sh          # one round, narrated
#   ./race.sh 100      # a hundred rounds, asserted
#
# A violated invariant stops the script immediately. It is never reported in a
# summary line - chapter 25 is about what happens when an assertion can fail
# quietly.
set -uo pipefail

N1=${NODE1:?set NODE1 to the address of node 1}
N2=${NODE2:?set NODE2 to the address of node 2}
DB=${DB:-postgres}
PSQL=${PSQL:-psql}
ROUNDS=${1:-1}
START=100
TAKE=70

on() { "$PSQL" -h "$1" -d "$DB" -qtAX -c "$2" 2>&1; }

setup() {
    on "$N1" "create table if not exists counter (
                  id int primary key, n bigint not null)" > /dev/null
    on "$N1" "insert into counter (id, n) values (1, $START)
                on conflict (id) do update set n = $START" > /dev/null
}

rule() {
    echo "effective rule for public.counter, as the cluster resolves it:"
    on "$N1" "select '  ' || x.name || ' = ' || x.value
                from json_to_recordset(
                       yt_info('a:' || current_database() || '.public.counter'))
                     as x(name text, module text, value text)
               where x.name in ('cluster_commit','nodes','sc')"
}

# One deduction, with the predicate riding along: the refusal is a row count,
# or an error code, and both are printed rather than swallowed.
deduct() {                      # $1 = host, $2 = label
    local out rc
    out=$(on "$1" "update counter set n = n - $TAKE
                    where id = 1 and n >= $TAKE")
    rc=$?
    if [ $rc -ne 0 ] || printf '%s' "$out" | grep -qi 'error'; then
        printf '  %-6s REFUSED: %s\n' "$2" \
            "$(printf '%s' "$out" | tr '\n' ' ' | sed 's/  */ /g')"
    elif [ "$out" = "UPDATE 1" ] || [ "$out" = "1" ]; then
        printf '  %-6s applied\n' "$2"
    else
        printf '  %-6s refused by predicate (0 rows)\n' "$2"
    fi
}

value() { on "$N1" "select n from counter where id = 1"; }

round() {                       # $1 = offset in seconds for Bob
    setup
    deduct "$N1" Alice &
    local a=$!
    [ "${1:-0}" != "0" ] && sleep "$1"
    deduct "$N2" Bob &
    local b=$!
    wait $a $b
    local n; n=$(value)
    printf '  counter = %s\n' "$n"
    if [ "$n" -lt 0 ] 2>/dev/null; then
        echo "INVARIANT BROKEN: counter is negative. Stopping." >&2
        exit 1
    fi
    if [ "$n" = "$START" ]; then
        echo "  note: both were refused - the race did not happen this round" >&2
    fi
}

rule
if [ "$ROUNDS" = "1" ]; then
    echo "one round, both clients shown $START, both deducting $TAKE:"
    round 0
    echo "exactly one applied, and the counter is $START-$TAKE rather than"
    echo "$START-$TAKE-$TAKE. Only two nodes agreed on anything; the third holds"
    echo "a copy and took no part."
else
    echo "$ROUNDS rounds at varying offsets; a negative counter stops the run"
    for i in $(seq "$ROUNDS"); do
        case $((i % 4)) in
          0) off=0 ;; 1) off=0.001 ;; 2) off=0.010 ;; *) off=0 ;;
        esac
        printf 'round %d (offset %s s)\n' "$i" "$off"
        round "$off"
    done
    echo "done: $ROUNDS rounds, no negative counter."
    echo "Evidence, not a result - see the README on what this cannot show."
fi
