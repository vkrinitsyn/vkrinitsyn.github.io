#!/bin/sh
# 08-diff-verdict/unit - sge diff three times over, with NO DATABASE.
#
# `sge diff` reads two files and asks no server: diff_compares_two_snapshot_
# files in sge/src/main.rs says so and asserts it, so this is the one script
# in ex/p2/08-* that needs nothing but the binary. It still was NOT RUN for
# the book - the authoring machine has no sge binary at all - so no output is
# shown here; what README.md quotes instead are the assertions of the eight
# tests in sge/src/dbm_rollout_test.rs over these same three documents.
#
# Requires: the sge binary at 2.6.0 or later, and nothing else. No database,
# no connection, no config file, no cluster.
set -eu

SGE="${SGE:-sge}"
OUT=./out

rm -rf "$OUT"
mkdir -p "$OUT"

say() { echo; echo "\$ $*"; }

d() { # d <before> <after> <where to put the diff file>
    # the document goes to standard output and the verdict to standard error,
    # so they are separated here rather than read together
    "$SGE" --diff_before="$1" --diff_after="$2" diff > "$3" 2> "$3.log" \
        || echo "   (sge ended non-zero: read $3.log)"
    echo "   the log, which is where the verdict is:"
    sed 's/^/     /' "$3.log"
    echo "   the document, first lines:"
    head -12 "$3" | sed 's/^/     /'
}

# ---- 1 a compatible change ---------------------------------------------
say "$SGE --diff_before=before.yaml --diff_after=compatible.yaml diff"
d before.yaml compatible.yaml "$OUT/compatible.diff.yaml"
echo "   Expect it to open exactly:"
echo "     from:"
echo "       version: \"1.1\""
echo "     to:"
echo "       version: \"1.2\""
echo "     compatible: true"
echo "     added:"
echo "   and the added list to be note, state, tag - in that order, each"
echo "   with its default and its nullability. Those five lines are"
echo "   asserted byte for byte by the_diff_file_is_written_and_read_back_"
echo "   and_its_patch_makes_the_one_after."

# ---- 2 an incompatible change ------------------------------------------
say "$SGE --diff_before=before.yaml --diff_after=incompatible.yaml diff"
d before.yaml incompatible.yaml "$OUT/incompatible.diff.yaml"
echo "   Expect compatible: false, ten lines under incompatible:, NO from:"
echo "   and NO to: - incompatible.yaml carries no mark - and exactly one"
echo "   column under added:, kode, which is the new half of the rename."

say "sed -n '/^incompatible:/,/^added:/p' $OUT/incompatible.diff.yaml"
sed -n '/^incompatible:/,/^added:/p' "$OUT/incompatible.diff.yaml" | sed 's/^/     /'

# ---- 3 nothing changed -------------------------------------------------
say "$SGE --diff_before=before.yaml --diff_after=before.yaml diff"
d before.yaml before.yaml "$OUT/same.diff.yaml"
echo "   Expect compatible: true, no incompatible:, no added:, and an empty"
echo "   patch. The marks are the same file's, so from: and to: agree."

# ---- 4 the patch, and the refusals -------------------------------------
# The patch is diff-doc-rs's, of the snapshot before by name, and applying it
# to the one before gives the one after. Checking that here needs diff-doc-rs
# rather than sge, which is why the test does it and this script only says
# where the key is:
say "sed -n '/^patch:/,\$p' $OUT/compatible.diff.yaml | head -20"
sed -n '/^patch:/,$p' "$OUT/compatible.diff.yaml" | head -20 | sed 's/^/     /'
echo "   Each hunk is a path (p: a list of {n: name} steps) and what is done"
echo "   there (v:). The first should be app / tables / t, because the hunks"
echo "   are sorted by their path's parent and then by name - so that the"
echo "   same two snapshots give the same file every time."

# the three refusals, each its own code
say "$SGE --diff_before=before.yaml diff            # no --diff_after"
"$SGE" --diff_before=before.yaml diff && echo "   UNEXPECTED: it ran" \
    || echo "   expect SGE-E714, naming diff_after"

say "$SGE --diff_before=before.yaml --diff_after=$OUT/none.yaml diff"
"$SGE" --diff_before=before.yaml --diff_after="$OUT/none.yaml" diff \
    && echo "   UNEXPECTED: it ran" || echo "   expect SGE-E715, naming the file"

say "printf 'tables: []\\n' > $OUT/not.yaml; sge diff with it as before"
printf 'tables: []\n' > "$OUT/not.yaml"
"$SGE" --diff_before="$OUT/not.yaml" --diff_after=before.yaml diff \
    && echo "   UNEXPECTED: it ran" \
    || echo "   expect SGE-E711, saying which of the two is not a snapshot"

echo
echo "Clean up: rm -rf $OUT"
