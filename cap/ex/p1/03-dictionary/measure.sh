#!/usr/bin/env bash
# 03-dictionary/measure.sh - four measurements, one table.
#
# Illustrative: needs a three-node lab with configure.sql already applied, and
# pgbench on the node it runs from.
#
#   export NODE1=... NODE2=... NODE3=...
#   ./measure.sh
#
# Optional: DB (default postgres), TX (default 1000), PGBENCH, PSQL.
#
# It prints the effective rules first, then the four numbers, then the ratio -
# which is the part that travels to other hardware. The absolute values do not.
set -uo pipefail

N1=${NODE1:?set NODE1 to the address of node 1}
DB=${DB:-postgres}
TX=${TX:-1000}
PGBENCH=${PGBENCH:-pgbench}
PSQL=${PSQL:-psql}
HERE="$(cd "$(dirname "$0")" && pwd)"

one() {                         # $1 = label, $2 = file, $3 = key
    local out lat tps
    out=$("$PGBENCH" -h "$N1" -d "$DB" -n -c 1 -j 1 -t "$TX" \
          -f "$HERE/$2" 2>&1) || { printf '%-22s FAILED\n' "$1"; return; }
    lat=$(printf '%s' "$out" | grep -oE 'latency average = [0-9.]+' | grep -oE '[0-9.]+')
    tps=$(printf '%s' "$out" | grep -oE 'tps = [0-9.]+' | grep -oE '[0-9.]+')
    printf '%-22s %10s ms %12s tps\n' "$1" "${lat:--}" "${tps:--}"
    printf '%s %s\n' "$3" "${lat:-0}" >> "$HERE/.last"
}

echo "the rules actually in force:"
"$PSQL" -h "$N1" -d "$DB" -qtAX -f "$HERE/configure.sql" 2>/dev/null \
  | grep -E 'cluster_commit|nodes|sc' | sed 's/^/  /' \
  || echo "  (run configure.sql first)"

: > "$HERE/.last"
echo ""
echo "four measurements, $TX transactions each, one client:"
one "ledger write (two)"      write-ledger.sql ledger
one "dictionary write (half)" write-dict.sql   dictionary
one "read of both"            read-both.sql   read

echo ""
awk '
  $1=="ledger"     {l=$2}
  $1=="dictionary" {d=$2}
  END {
    if (l>0 && d>0)
      printf "the ratio that travels: a dictionary write costs %.1fx a ledger write\n", d/l;
    else
      print "ratio unavailable - a measurement failed";
  }' "$HERE/.last"
rm -f "$HERE/.last"

cat <<'NOTE'

Now multiply by the rates your system actually has. A dictionary written once a
quarter at ten times the price of a ledger write is not an expensive workload;
it is an expensive statement that almost never runs. That arithmetic, not the
latency column, is what decides a per-table rule (chapter 17).

These numbers belong to this lab. Chapter 03 reports its own, with its rig and
conditions. Read them side by side; do not add them.
NOTE
