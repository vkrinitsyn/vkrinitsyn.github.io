#!/bin/sh
# 14-local-socket-cost/syscalls.sh - counting the eleven.
#
# Illustrative: needs a node of your own with the extension installed, and
# root or the same user as the PostgreSQL backend. Nothing here was run for
# the book. No host, key or path from anybody's cluster appears in this file.
#
# The chapter reports "about eleven syscalls per call ... a reuse-check
# preamble that asks the socket's own name twice and polls it twice, and a
# split send for HTTP/2 headers and then data". That is a countable claim, and
# counting it needs nothing but strace and one backend.
#
# The measurement the chapter made is with propagation switched OFF, so that
# only the local path runs. That matters: with propagation on, the trace is
# full of network sockets and the four local calls are hard to pick out.
#
# Usage:
#   export PGHOST=... PGDATABASE=... PGUSER=...
#   ./syscalls.sh
#
# The step that turns propagation off is the operator tool's and is left as a
# prompt rather than invented.

set -eu

: "${PGDATABASE:?set PGDATABASE}"

command -v strace >/dev/null 2>&1 || {
    echo "strace not found. On a Mac, dtruss is the equivalent and needs"
    echo "SIP disabled; this script assumes Linux."
    exit 1
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fifo="$work/in"
mkfifo "$fifo"

cat <<'MSG'
================================================================
Turn propagation OFF on this node first, with the operator tool,
so that only the local path runs. The chapter's figures are taken
in that state and the trace is much harder to read without it.
================================================================
MSG
printf 'Press Return when propagation is off. '
read -r _ignored

echo "=== a backend to watch ==="
( psql -X -v ON_ERROR_STOP=0 -f "$fifo" ) > "$work/client.log" 2>&1 &
client=$!
exec 3>"$fifo"
tell() { printf '%s\n' "$*" >&3; }

tell "create table if not exists sysprobe (id serial primary key, note text);"
tell "select pg_backend_pid();"
sleep 2
pid=$(grep -A2 pg_backend_pid "$work/client.log" \
      | grep -Eo '[0-9]+' | tail -1)
: "${pid:?could not read the backend pid from psql output}"
echo "backend pid: $pid"

echo
echo "=== attaching strace, then one transaction with one write ==="
# -f to follow threads, -c for the summary, and a count only: the argument
# values would include row contents, and this example has no business
# printing those.
strace -f -c -p "$pid" -o "$work/strace.txt" &
tracer=$!
sleep 1

tell "begin;"
tell "insert into sysprobe (note) values ('one write, four local calls');"
tell "commit;"
sleep 3

kill -INT "$tracer" 2>/dev/null || true
wait "$tracer" 2>/dev/null || true
exec 3>&-
wait "$client" || true

echo
echo "=== the syscall summary for that one transaction ==="
cat "$work/strace.txt"

cat <<'MSG'

What to read in it:

  * Total calls, divided by four. The chapter's claim is four local gRPC
    calls per transaction at about eleven syscalls each, so the order of
    magnitude to expect is forty-odd syscalls attributable to the extension,
    on top of whatever PostgreSQL does for an insert and a commit. Run the
    same transaction against a table the cluster is NOT configured for and
    subtract: that difference is the attributable part, and it is a much
    better number than the total.
  * getsockname or getpeername appearing twice per call, and poll or ppoll
    twice per call. That is the reuse-check preamble named in the chapter,
    and it is the specific thing a reader can confirm or fail to confirm.
  * sendto or sendmsg appearing TWICE per call rather than once. That is the
    split send - HTTP/2 headers, then data - and it is half the argument for
    why gRPC over HTTP/2 is a heavy way to talk to a daemon on the same
    machine.
  * The time column, with care. strace -c measures time IN syscalls, and
    share.py's part 2 is the reason to be careful: at 415 us per call and
    eleven syscalls, about 37 us per syscall, the syscalls cannot be where
    the time goes. If strace's total syscall time is a small fraction of the
    four calls' 1.7 ms, that confirms it, and the rest is libcurl's own work.

For a per-call breakdown rather than a summary, drop -c and read the trace
directly: the four calls appear as four repeats of the same short sequence.
Do that on a scratch database, because the full trace includes statement text.
MSG
