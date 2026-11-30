#!/bin/sh
# 08-concurrency-curve/sweep.sh - the sweep that produced the flat curve.
#
# Illustrative: written to be run on a cluster of your own, not on the book's.
# No host, key or path from any lab appears here - the connection comes from
# the standard PG* environment variables and nothing else.
#
# The chapter's finding, which this reproduces or refutes on your hardware:
#
#   the near side SCALES   - 378 -> 496.8 -> 577.8 tps from 1 to 8 clients
#   the far side is FLAT   - 250 / 280 / 263 tps per TFLOP, which is noise
#                            around a constant
#
# so the cost of crossing the line is not a 5.7x tax but 5.7x AND the loss of
# the ability to buy your way out with load.
#
# Usage:
#   export PGHOST=... PGPORT=... PGDATABASE=... PGUSER=...
#   export CFG_CHEAP=... CFG_HALF=...        # from the operator tool
#   ./sweep.sh                > near-and-far.csv
#   WORKLOAD=hot-row ./sweep.sh > hot.csv
#
# It writes one CSV to stdout, progress to stderr, and nothing anywhere else.

set -eu

here=$(dirname "$0")

CLIENTS=${CLIENTS:-"1 4 8"}
SECONDS_PER_RUN=${SECONDS_PER_RUN:-60}
REPEATS=${REPEATS:-3}
ROWS=${ROWS:-100000}
WORKLOAD=${WORKLOAD:-multi-row}

: "${CFG_CHEAP:?set CFG_CHEAP from the operator tool}"
: "${CFG_HALF:?set CFG_HALF from the operator tool}"

workload="$here/$WORKLOAD.sql"
[ -f "$workload" ] || { echo "no such workload: $workload" >&2; exit 2; }

say() { printf '%s\n' "$*" >&2; }

# ------------------------------------------------------------------- the table
say "preparing sweep_row with ${ROWS} rows"
psql -v ON_ERROR_STOP=1 -q -v rows="$ROWS" <<'SQL'
create table if not exists sweep_row (
    id      bigint primary key,
    n       bigint not null default 0,
    touched timestamptz
);
truncate sweep_row;
insert into sweep_row (id) select g from generate_series(1, :rows) g;
SQL

# -------------------------------------------------------------------- the sweep
printf 'workload,setting,clients,repeat,tps,latency_ms\n'

for setting in cheap half; do
  case "$setting" in
    cheap) value=$CFG_CHEAP ;;
    half)  value=$CFG_HALF ;;
  esac

  say ""
  say "=== setting: ${setting} ==="

  # Set it, then read the effective value back. A sweep run against an assumed
  # configuration measures nothing, and this is the one step that turns the
  # assumption into a fact on the record.
  psql -v ON_ERROR_STOP=1 -q -v value="$value" <<'SQL'
insert into public.yt_config (module, name, value)
     values ('A', '.' || current_database() || '.public.sweep_row', :'value')
on conflict (module, name) do update set value = excluded.value;
SQL

  say "effective value now:"
  psql -At -c "select x.name || '=' || x.value || ' (from ' || x.module || ')'
                 from json_to_recordset(
                        yt_info('a:' || current_database()
                                || '.public.sweep_row'))
                      as x(name text, module text, value text)
                order by x.name" >&2

  for clients in $CLIENTS; do
    r=1
    while [ "$r" -le "$REPEATS" ]; do
      say "  clients=${clients} repeat=${r}/${REPEATS} (${SECONDS_PER_RUN}s)"

      out=$(pgbench -n -f "$workload" \
                    -c "$clients" -j "$clients" \
                    -T "$SECONDS_PER_RUN" 2>&1) || true

      tps=$(printf '%s' "$out" | sed -n 's/^tps = \([0-9.]*\).*/\1/p')
      lat=$(printf '%s' "$out" \
            | sed -n 's/^latency average = \([0-9.]*\).*/\1/p')

      if [ -z "$tps" ]; then
        say "  pgbench produced no tps line - recording the run as failed:"
        printf '%s\n' "$out" >&2
        printf '%s,%s,%s,%s,,\n' "$WORKLOAD" "$setting" "$clients" "$r"
      else
        printf '%s,%s,%s,%s,%s,%s\n' \
               "$WORKLOAD" "$setting" "$clients" "$r" "$tps" "$lat"
      fi

      r=$((r + 1))
    done
  done
done

say ""
say "A failed run is written as a row with an empty tps rather than dropped."
say "A sweep that silently skips its slowest cells is a sweep that reports"
say "the wrong shape, and the shape is the entire result."
say ""
say "Read it as the chapter does: not the absolute numbers, which are your"
say "hardware, but the shape of each setting across the clients column."
say "Divide by your own peak_tflops to compare with the book - chapter 01 is"
say "why that normalisation exists."
say ""
say "Then run it again with WORKLOAD=hot-row. The near side scales on the"
say "multi-row workload and does not scale on the hot-row one, and saying"
say "only the first would be an overclaim."
