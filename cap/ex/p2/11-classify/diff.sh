#!/bin/sh
# 11-classify/diff.sh - the hand classification's other half: the same changes
# put through `sge diff`, so the tool's verdict and the checklist can be read
# side by side.
#
# NOT RUN. The authoring machine has no `sge` binary and no PostgreSQL, so no
# output of this script is shown anywhere in this directory. classify.py is the
# half that was run, and its output is in the README.
#
# Two ways in, and they answer different questions.
#
# Phase 1 is offline and needs nothing but the binary: `sge diff` reads two
# files and asks no server, so the three snapshots in this directory can be
# compared as they are. That is the quickest way to see what the verdict says
# about each shape.
#
# Phase 2 is the way a CI produces a diff for a real change: snapshot a staging
# database, migrate it, snapshot it again, diff the two. The commands are the
# four of sge/README.md, *A migration's diff file (2.6)*, in that order.
#
# Requires: the `sge` binary at 2.6.0 or later. Phase 1 needs no database at
# all. Phase 2 needs a staging PostgreSQL reachable by staging.cfg, the
# migration under $SRC, and a user who may apply it. No cluster: the verdict is
# taken from two files, not from nodes.
#
# Environment:
#   SGE    the sge binary, default `sge` on the path
#   CFG    phase 2's config file, default staging.cfg (not in this directory:
#          it holds a password)
#   SRC    phase 2's migration directory
#   OUT    where the diff files are written, default ./out

set -u

SGE="${SGE:-sge}"
OUT="${OUT:-./out}"
mkdir -p "$OUT"

say() { echo ""; echo "=== $*"; }

say "1. offline: the three snapshots in this directory, compared as files"
echo "  no database is opened by either of these two commands"

echo "  1a. the five compatible shapes (A1 to A4 and C1 of classify.py)"
"$SGE" --diff_before=before.yaml --diff_after=after-compatible.yaml diff \
    > "$OUT/compatible.yaml"
echo "     written to $OUT/compatible.yaml; the verdict also goes to stderr"

echo "  1b. the four breaking shapes (B1 to B4 of classify.py)"
"$SGE" --diff_before=before.yaml --diff_after=after-breaking.yaml diff \
    > "$OUT/breaking.yaml"
echo "     written to $OUT/breaking.yaml"

echo ""
echo '  Read the compatible: line and the incompatible: lines of each, and'
echo "  compare them with part 1 and part 4 of classify.py. The checklist and"
echo "  the tool should agree on eight of the nine shapes in these two files."
echo "  Neither file can hold the ninth, which is the function signature."

if [ -z "${SRC:-}" ]; then
    echo ""
    echo "SRC is not set, so phase 2 is skipped. Phase 2 needs a staging"
    echo "database and a migration to apply to it; phase 1 above needed"
    echo "neither, and is the whole of what this directory can be read for"
    echo "without one."
    exit 0
fi

CFG="${CFG:-staging.cfg}"

say "2. on a staging database: snapshot, migrate, snapshot, diff"
echo "  the four commands of sge/README.md, in order"
"$SGE" -c "$CFG" --snapshot_to="$OUT/staging-before.yaml" snapshot
"$SGE" -c "$CFG" --source_dir="$SRC" migrate
"$SGE" -c "$CFG" --snapshot_to="$OUT/staging-after.yaml" snapshot
"$SGE" --diff_before="$OUT/staging-before.yaml" \
       --diff_after="$OUT/staging-after.yaml" diff > "$OUT/staging.yaml"

say "3. what to do with $OUT/staging.yaml"
echo "  It is the file a roll would carry, and the verdict in it is about the"
echo "  schema only. The questions in part 1 of classify.py's output are still"
echo "  a person's to answer, and nothing in this file answers one of them."
