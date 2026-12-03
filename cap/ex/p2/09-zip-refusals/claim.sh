#!/bin/sh
# 09-zip-refusals - the fourth refusal, on a machine that has a /proc to ask.
#
# The first three refusals are about what is inside an archive and archives.py
# shows them. This one is about two runs: the directory an archive unpacks
# into is this run's own, and one already there belongs to another run.
#
# Run on: Linux, or anything with /proc. The whole behaviour turns on it:
# where there is no /proc every process is taken to be alive, so a directory
# is never removed on a guess - which means this script shows nothing at all
# on a machine without one, and archives.py says so where it meets the same
# wall.
#
# Needs: the `sge` binary at 2.6.0 or later, python3 to build the archive, a
# PostgreSQL to connect to (sge opens the history database before it reads a
# file, so none of the four runs below happens without one), and the four
# connection lines filled in at the top of the config it writes.
#
#   sh claim.sh
#
# It was NOT run for the book. No output of it is shown.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
out=$here/out
rm -rf "$out"
mkdir -p "$out/tmp"

[ -e /proc/self ] || {
	echo "no /proc here: alive() answers true for every pid, so nothing below"
	echo "can be shown. That is the shipped behaviour, not a defect of this"
	echo "script - a directory is never removed on a guess."
	exit 1
}

cat > "$out/sge.cfg" <<'EOF'
db_host=
db_name=
db_user=
source_dir=/nowhere/that/exists/
source_zip=./out/scripts.zip
source_zip_tmp=./out/tmp
EOF
echo "fill in the four connection lines in $out/sge.cfg, then run this again"
[ -s "$out/sge.cfg" ] || exit 1
grep -q '^db_host=.\+' "$out/sge.cfg" || exit 0

python3 - "$out/scripts.zip" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as z:
    info = zipfile.ZipInfo("V1_0__a.sql", date_time=(1980, 1, 1, 0, 0, 0))
    info.external_attr = 0o100644 << 16
    info.create_system = 3
    z.writestr(info, b"select 1;")
PY

say() { printf '\n== %s\n' "$1"; }

say "1. a sound archive, nothing in the way"
sge -c "$out/sge.cfg" migrate
printf '   out/tmp after it: '
ls -A "$out/tmp" || true
printf '   (empty: the directory goes with the run, completed or failed)\n'

say "2. a directory another live run holds"
mkdir -p "$out/tmp/scripts.zip"
echo $$ > "$out/tmp/scripts.zip.pid"            # this shell: running
set +e
sge -c "$out/sge.cfg" migrate
printf '   exit %d - expect SGE-E609, naming the pid\n' "$?"
set -e
[ -d "$out/tmp/scripts.zip" ] \
	&& printf '   the other run'"'"'s directory is still there: correct\n'

say "3. a directory a run that is gone left behind"
# a pid no process has. 4194304 is one past the usual pid_max; if something
# does hold it, this step is inconclusive rather than wrong.
dead=4194304
[ -e /proc/$dead ] && { echo "   pid $dead is in use: pick another"; exit 1; }
echo $dead > "$out/tmp/scripts.zip.pid"
sge -c "$out/sge.cfg" migrate
printf '   out/tmp after it: '
ls -A "$out/tmp" || true
printf '   (cleared, unpacked again, and removed when the run ended)\n'

say "4. a directory with no pid file beside it"
mkdir -p "$out/tmp/scripts.zip"
rm -f "$out/tmp/scripts.zip.pid"
set +e
sge -c "$out/sge.cfg" migrate
printf '   exit %d - expect SGE-E610, which tells the operator to remove it\n' "$?"
set -e

say "done"
printf 'rm -rf %s to clean up\n' "$out"
