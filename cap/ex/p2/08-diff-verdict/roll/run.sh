#!/bin/sh
# 08-diff-verdict/roll - a snapshot, a migration, a second snapshot and
# sge diff, three times over, against a real database.
#
# The files here are lifted verbatim from sge/e2e/roll/, which step D1 of
# sge/e2e/run.sh rolls across a three-node YT Cluster and a standalone
# PostgreSQL before comparing the snapshots with `sge diff`: three schema
# files, and beside S2 and S3 a one-statement V script each, which is where the
# marks in the diff file come from. What that step asserts is quoted in
# README.md, and it passed in run 46928947673 of 2026-12-02. This script is the
# same three migrations on ONE ordinary database, which is all the verdict
# needs: the verdict reads two files and knows nothing of nodes.
#
# NOT RUN for the book: the authoring machine has no PostgreSQL and no sge
# binary, so no output is shown for this script.
#
# Requires: the sge binary at 2.6.0 or later, a database you may create a
# table `t` in the public schema of, and the connection lines of sge.cfg. No
# cluster, no container runtime - and no pg_dump: this directory is the
# snapshot's verdict, not the whole-schema dump that chapter 14 needs.
set -eu

SGE="${SGE:-sge}"
SRC=./src
OUT=./out

rm -rf "$SRC" "$OUT"
mkdir -p "$SRC" "$OUT"

say() { echo; echo "\$ $*"; }

snap() { # snap <file>
    "$SGE" -c sge.cfg --snapshot_to="$1" snapshot
    echo "   first line: $(head -1 "$1")"
}

# ---- version 0: before anything ----------------------------------------
say "$SGE -c sge.cfg --snapshot_to=$OUT/snap0.yaml snapshot"
snap "$OUT/snap0.yaml"
echo "   No history yet, so no mark - and READ THE FIRST LINE OF EVERY"
echo "   SNAPSHOT BELOW TOO. A mark is read from successful V and R rows"
echo "   alone, so the snapshot after S1 has none either: S1 has no V script"
echo "   beside it. S2 and S3 do, which is the whole reason those two files"
echo "   are in sge/e2e/roll/, so snap2 and snap3 open with a mark of 2.1"
echo "   and 3.1 - and the snap2-to-snap3 diff is the one that carries both"
echo "   from: and to:, which is what step D1 asserts."

# ---- the three steps ---------------------------------------------------
# A step at a time, snapshotting after each: that is the shape of the thing,
# and the whole reason the before and after snapshots are FILES is that a
# migration happens between them.
for v in 1 2 3; do
    cp "S${v}__t.yaml" "$SRC/"
    # its V script, beside S2 and S3 and not beside S1: the version the
    # snapshot's mark names, copied in step with the schema file the way
    # sge/e2e/run.sh copies it
    if [ -f "V${v}_1__mark.sql" ]; then cp "V${v}_1__mark.sql" "$SRC/"; fi
    say "$SGE -c sge.cfg --source_dir=$SRC migrate      # S$v"
    "$SGE" -c sge.cfg --source_dir="$SRC" migrate
    say "$SGE -c sge.cfg --snapshot_to=$OUT/snap$v.yaml snapshot"
    snap "$OUT/snap$v.yaml"
done

# ---- the three verdicts ------------------------------------------------
verdict() { # verdict <before> <after> <name>
    say "$SGE --diff_before=$OUT/$1 --diff_after=$OUT/$2 diff"
    "$SGE" --diff_before="$OUT/$1" --diff_after="$OUT/$2" diff \
        > "$OUT/$3.yaml" 2> "$OUT/$3.log" || true
    echo "   the verdict, on standard error:"
    sed 's/^/     /' "$OUT/$3.log"
    echo "   the document:"
    sed 's/^/     /' "$OUT/$3.yaml"
}

# 1 -> 2: varchar(20) narrowed to varchar(10). INCOMPATIBLE
verdict snap1.yaml snap2.yaml "one-two"
echo "   Expect compatible: false and a line naming t.name - a type"
echo "   narrowed. On a cluster this is the change that may not be rolled"
echo "   node by node, which is why it is the e2e suite's first case."

# 2 -> 3: a nullable column added. COMPATIBLE
verdict snap2.yaml snap3.yaml "two-three"
echo "   Expect compatible: true, and note listed under added: with"
echo "   nullable: true and no default."

# 3 -> 3: nothing changed
verdict snap3.yaml snap3.yaml "three-three"
echo "   Expect compatible: true, an empty patch, nothing added. The same"
echo "   two snapshots must give the same file every time: run this twice"
echo "   and diff the two documents if that is in doubt."

# ---- and the one the rules are strict about ----------------------------
# S2 to S1 is the same change the other way: varchar(10) widened to
# varchar(20), which IS compatible. The pair is worth having because it is
# the clearest statement that the verdict has a direction.
verdict snap2.yaml snap1.yaml "two-one"
echo "   Expect compatible: true. The same two files, read the other way"
echo "   round, is the opposite verdict: widening a type is compatible and"
echo "   narrowing it is not."

echo
echo "Clean up: psql -c 'drop table public.t', delete this database's"
echo "sge_history rows for S1, S2, S3, V2_1 and V3_1, and rm -rf $SRC $OUT"
