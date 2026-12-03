#!/bin/sh
# 09-row-check - two ways to put a different archive on one node, and only one
# of them makes its row differ.
#
# Experiment 1 is W11f and W11g: a different archive planted at the path the
# operator named, on a node that is not the origin. The rows do NOT differ,
# and that is the finding. Nothing reads that path on a node that is not the
# origin; the archive travels from the origin, and it lands at
# <fs_dir>/sge-zip/<md5>/<name>, which is somewhere else entirely.
#
# Experiment 2 has no test behind it in either repository, and it is the only
# way found to make the three columns disagree: run sge by hand on one node,
# from an archive of its own, outside the roll. That is a thing an operator
# can actually do at three in the morning, and the query in row_check.sql is
# what catches it.
#
# Run on: a machine with shell access to the nodes. Experiment 2 writes to one
# node's database.
#
# Needs: psql, python3 to build the two archives, the `sge` binary on the node
# used for experiment 2, and the node addresses in the environment:
#
#   export ORIGIN=host1 PEER=host2
#   export NODES="host1 host2 host3 host4 host5 host6"
#   sh decoy.sh
#
# It was NOT run for the book. No output of it is shown.
set -eu

: "${ORIGIN:?set ORIGIN to the node the roll starts from}"
: "${PEER:?set PEER to a node that is not the origin}"
: "${NODES:?set NODES to the node addresses, space separated}"
here=$(cd "$(dirname "$0")" && pwd)
out=$here/out
zpath=${ZPATH:-/tmp/sge_wz/rel.zip}      # the path the operator will name
hist=${HIST:-public.sge_history}
T=${T:-sw_t}

rm -rf "$out"
mkdir -p "$out"

mkzip() { # mkzip <file> <name>=<sql>
	python3 -I - "$@" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED) as z:
    for a in sys.argv[2:]:
        n, s = a.split('=', 1)
        info = zipfile.ZipInfo(n, date_time=(1980, 1, 1, 0, 0, 0))
        info.external_attr = 0o100644 << 16
        info.create_system = 3
        z.writestr(info, s)
PY
}

say() { printf '\n== %s\n' "$1"; }

mkzip "$out/rel.zip"   "V21_0__y.sql=alter table $T add column y int;"
mkzip "$out/other.zip" "V21_0__wrong.sql=alter table $T add column wrong int;"
printf 'the archive on the origin  %s\n' "$(md5sum "$out/rel.zip" | cut -c1-32)"
printf 'the decoy on the peer      %s\n' "$(md5sum "$out/other.zip" | cut -c1-32)"

say "experiment 1 - the decoy at the operator's path on a peer (W11f, W11g)"
# the decoy first, so it is there before the roll is told anything
scp "$out/other.zip" "$PEER:$zpath"
scp "$out/rel.zip"   "$ORIGIN:$zpath"
psql -h "$ORIGIN" -c "begin;
	delete from public.yt_config where module='M';
	insert into public.yt_config (name, module, value) values
		('source_zip','M','$zpath');
	select yt_complete(true); commit;"
psql -h "$ORIGIN" -c "insert into $hist (source, source_type, version, msg)
	values ('roll', 'Y', '21.0', 'yt:roll')"
echo "  wait for yt:done on every node, then:"
echo "      sh rows.sh 21.0"
echo "  expect ONE value. The peer ran the origin's script, not the decoy:"
echo "      select count(*) filter (where column_name = 'y')"
echo "          || ':' || count(*) filter (where column_name = 'wrong')"
echo "        from information_schema.columns where table_name = '$T';"
echo "  on the peer, that is 1:0 - which is W11g, asserted exactly so."
echo "  And nothing is written at $zpath on a node that was not the origin,"
echo "  which is W11e: the peer's own file is still the decoy, untouched."

say "experiment 2 - one node migrated by hand, from its own archive"
echo "  No test in either repository produces this state. It is the negative"
echo "  case the query exists for, and it is derived rather than tested."
echo
echo "  On $PEER, outside the roll:"
echo "      sge -c sge.cfg --source_zip=$zpath migrate"
echo
echo "  sge writes its own rows with its own script_tag, and nothing"
echo "  overwrites checksum and size with an archive's - sge_note_archive is"
echo "  the worker's, and the worker was not involved. So the peer's row for"
echo "  the version it applied names a different archive, or names one in a"
echo "  different form, from every other node's."
echo
echo "      sh rows.sh <the version it applied>"
echo
echo "  expect MORE THAN ONE value, and the peer named."

say "cleaning up"
echo "  psql -h $PEER -c \"alter table $T drop column if exists wrong\""
echo "  for n in \$NODES; do ssh \$n rm -f $zpath; done"
echo "  rm -rf $out"
