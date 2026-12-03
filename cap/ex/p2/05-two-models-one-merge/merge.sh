#!/bin/sh
# 05-two-models-one-merge/merge.sh - two developers, one table, a column each,
# merged as text. Self-contained: diff and diff3 over the files in yaml/ and
# sql/, no database, no sge, no git, no network, no arguments.
#
#   sh merge.sh
#
# It performs real three-way merges with `diff3 -m` and prints what came back.
# diff3 is not git's merge driver; it is the classic three-way merge and it is
# what is available without a repository. No `git merge` was run.
#
# Every case says what it expected and whether that is what happened, so a
# reader can see at once if this machine's diff3 behaves differently.
set -u

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); echo "    ok: $*"; }
bad() { FAIL=$((FAIL + 1)); echo "    UNEXPECTED: $*"; }

rule() { echo "========================================================================"; }
head2() { echo; rule; echo "$1"; rule; echo; }

# added <base> <branch> - the lines diff reports as added. One column entry,
# three lines; diff anchors the hunk where it likes, so the `- column:` line it
# prints may be the one the entry pushed down rather than the one it brought.
added() {
	diff "$1" "$2" | sed -n 's/^> /      /p'
}

# merge <alice> <base> <john> <what we expect: clean|conflict>
merge() {
	a=$1; b=$2; j=$3; want=$4
	out=$(diff3 -m "$a" "$b" "$j" 2>&1)
	rc=$?
	if echo "$out" | grep -q '^<<<<<<<'; then got=conflict; else got=clean; fi
	echo "    diff3 -m $a $b $j   (exit $rc)"
	echo "$out" | sed -n '/^<<<<<<</,/^>>>>>>>/p' | sed 's/^/      /'
	if [ "$got" = "$want" ]; then
		ok "$got, as expected"
	else
		bad "expected $want, got $got"
	fi
	if [ "$got" = clean ]; then
		echo "    the merged column list:"
		echo "$out" | sed -n 's/^                name: /      /p'
	fi
}

head2 "The base, which is in the database already"
echo "  yaml/base.yaml is a byte copy of sge/docs/S1_0__schema.yaml."
echo "  test_schema.test_table holds id and tr; test_ref_table holds id"
echo "  and test. Two developers each want one more column."

head2 "THE TWO BRANCHES, CHECKED AGAINST THE REPOSITORY"
echo "  sge/docs/ ships the two developer files as two branches: alise"
echo "  adds name varchar(60) after id, john adds code varchar(3) at the"
echo "  end of the same table. Three files here are byte copies of them -"
echo "  yaml/base.yaml of the base, yaml/alise.yaml of alise's branch,"
echo "  yaml/john-end.yaml of john's - so CASE C below is the repository's"
echo "  own pair, and case E2 of sge/e2e/run.sh merges and applies exactly"
echo "  those three files in CI. The other branch files are variations"
echo "  written here: john.yaml moves john's column to the front, and the"
echo "  two clash files change its name and its type."
echo
if [ -n "${SGE_SRC:-}" ]; then
	for pair in base.yaml:S1_0__schema.yaml \
	            alise.yaml:S1_0__schema_alise.yaml \
	            john-end.yaml:S1_0__schema_john.yaml; do
		mine="yaml/${pair%%:*}"; theirs="$SGE_SRC/docs/${pair##*:}"
		if diff -q "$mine" "$theirs" >/dev/null 2>&1; then
			ok "$mine is a byte copy of sge/docs/${pair##*:}"
		else
			bad "$mine differs from sge/docs/${pair##*:}"
			diff "$mine" "$theirs" | sed 's/^/      /'
		fi
	done
else
	echo "    SGE_SRC unset: the three diffs against sge/docs/ were skipped."
fi

head2 "CASE A - a column each, in two different tables"
echo "  Alice edits test_table, John edits test_ref_table."
echo
echo "    alise.yaml adds"; added yaml/base.yaml yaml/alise.yaml
echo "    john-ref.yaml adds"; added yaml/base.yaml yaml/john-ref.yaml
echo
merge yaml/alise.yaml yaml/base.yaml yaml/john-ref.yaml clean

head2 "CASE B - a column each, in the same table, at the same place"
echo "  Both put their column directly after test_table.id - which is what"
echo "  anyone does who is adding a column to the front of a list. This is"
echo "  the comparison the author's own article labels a merge conflict."
echo
echo "    alise.yaml adds"; added yaml/base.yaml yaml/alise.yaml
echo "    john.yaml adds"; added yaml/base.yaml yaml/john.yaml
echo
merge yaml/alise.yaml yaml/base.yaml yaml/john.yaml conflict
echo
echo "  yaml/merged.yaml is one resolution of that hunk - alise's column,"
echo "  then john's, both after id. Its column list:"
mb=$(sed -n 's/^                name: //p' yaml/merged.yaml | tr '\n' ',' |
	sed 's/,$//')
if [ "$mb" = "id,name,code,tr,id,test" ]; then
	ok "id,name,code,tr - the shipped pair comes out id,name,tr,code"
else
	bad "expected id,name,code,tr,id,test in yaml/merged.yaml, got $mb"
fi
echo "    Same two columns, a different order. The order is the whole of"
echo "    what the person resolving the conflict decided."

head2 "CASE C - a column each, in the same table, at opposite ends"
echo "  The same two columns. Alice's goes after id, John's after the last"
echo "  column of the same table. The declarations are the same; only the"
echo "  line numbers differ. These two files are the shipped pair."
echo
echo "    alise.yaml adds"; added yaml/base.yaml yaml/alise.yaml
echo "    john-end.yaml adds"; added yaml/base.yaml yaml/john-end.yaml
echo
merge yaml/alise.yaml yaml/base.yaml yaml/john-end.yaml clean
cc=$(diff3 -m yaml/alise.yaml yaml/base.yaml yaml/john-end.yaml 2>/dev/null |
	sed -n 's/^                name: //p' | tr '\n' ',' | sed 's/,$//')
if [ "$cc" = "id,name,tr,code,id,test" ]; then
	ok "test_table is id,name,tr,code - the list case E2 asserts after applying it"
else
	bad "expected id,name,tr,code,id,test across both tables, got $cc"
fi
echo "    Case E2 of sge/e2e/run.sh merges these same two files with"
echo "    git merge-file, deploys the result with sge and asserts that"
echo "    column list on a real database. Nothing here deploys anything."

head2 "CASE D - the same column name, two different types"
echo "  Alice's file is byte-identical to case B's: her change did not"
echo "  change. John declares the same name as text."
echo
echo "    alise-clash.yaml adds"; added yaml/base.yaml yaml/alise-clash.yaml
echo "    john-clash.yaml adds"; added yaml/base.yaml yaml/john-clash.yaml
echo
merge yaml/alise-clash.yaml yaml/base.yaml yaml/john-clash.yaml conflict
echo
echo "  Both types are in one hunk, on adjacent lines, in a file nobody can"
echo "  commit until somebody chooses. Whether the tool would have caught it"
echo "  is a separate question: a merge that put both into one table is a"
echo "  repeated column name, which the loader refuses by position -"
echo "  ex/p2/03-merge-clash/ has that refusal."

head2 "THE SAME TWO CHANGES AS TWO SCRIPTS"
echo "  sql/V1_1__schema_alise.sql and sql/V1_2__schema_john.sql:"
echo
for f in sql/V1_1__schema_alise.sql sql/V1_2__schema_john.sql; do
	echo "    $f"
	sed 's/^/      /' "$f"
done
echo
echo "  There is no common file, so there is nothing for a three-way merge"
echo "  to be three-way about. Each branch adds a file the other does not"
echo "  have; a merge takes both and reports nothing."
echo
echo "    diff of the two, which is the whole of what a reviewer can hold"
echo "    side by side:"
diff sql/V1_1__schema_alise.sql sql/V1_2__schema_john.sql | sed 's/^/      /'
if diff -q sql/V1_1__schema_alise.sql sql/V1_2__schema_john.sql >/dev/null; then
	bad "the two scripts are identical, which they should not be"
else
	ok "two files, no overlap, no conflict possible"
fi
echo
echo "  And the clash, written the same way:"
echo
for f in sql/V1_1__schema_alise.sql sql/V1_2__schema_john_clash.sql; do
	echo "    $f"
	sed 's/^/      /' "$f"
done
echo
echo "    both declare a column called name. As text they do not overlap:"
if diff -q sql/V1_1__schema_alise.sql sql/V1_2__schema_john_clash.sql >/dev/null; then
	bad "the clash pair are identical, which they should not be"
else
	ok "no text conflict - the clash is invisible until the second script runs"
fi

head2 "WHAT CAME OUT OF IT"
echo "  the declaration, one file:"
echo "    - two tables                 merged, silently"
echo "    - one table, same place      CONFLICT, resolved by a human"
echo "    - one table, opposite ends   merged, silently - the shipped pair"
echo "    - the same name twice        CONFLICT, both types in one hunk"
echo
echo "  two scripts, two files:"
echo "    - every case above           no conflict, ever"
echo
echo "  So the declarative half does not catch a clash because it is"
echo "  declarative. It catches it because both authors are editing the"
echo "  same lines of the same file, and it catches it in a merge rather"
echo "  than in a deployment. Where in the file they are editing decides"
echo "  whether anything is caught at all - cases B and C are the same two"
echo "  columns and only one of them stops."
echo
if [ "$FAIL" -eq 0 ]; then
	echo "all $PASS checks as expected"
else
	echo "$PASS as expected, $FAIL NOT - read those cases before quoting any of this"
fi
