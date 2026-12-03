#!/usr/bin/env python3
# 06-single-transaction - the marker scanner, as a model.
#
# A port of one function of sge, and of nothing else:
#
#   sge/src/dbm_log.rs   find_single_transaction
#
# It has no database, no psql and no part of the product in it.
#
#   python3 scan.py             # needs nothing, takes no arguments
#
# PART 1 is the port's own fidelity check: the ten answers two tests of sge
# assert, re-run through the port. Those answers are the authority here -
# `cargo test` runs both in sge's CI - and if any line of part 1 says BAD, the
# port is wrong and nothing below it is worth reading.
#
# PARTS 2 and 3 are the cases no test covers: the three spellings, a marker
# after a statement, and the line-length rule that decides whether a line is
# scanned at all. They are evidence about an argument, not about sge's code.

import os

MARKER = "--single-transaction="


def find_single_transaction(blob):
    """dbm_log.rs find_single_transaction, over the bytes of a file.

    `blob` is None for a file that cannot be opened, which the Rust answers
    with its default of true.

    NOTE the Rust mixes a CHARACTER index from chars().enumerate() with BYTE
    lengths from l.len() and byte slices from l.find(..); this model indexes
    by character throughout. The two agree on any ASCII line, which is every
    line below and every line of a SQL script in practice."""
    if blob is None:
        return True
    single = None
    for raw in blob.split(b"\n"):
        try:
            line = raw.decode("utf-8")
        except UnicodeDecodeError:
            # reader.lines() yields Err, and the Rust breaks out of the file
            break
        line = line.rstrip("\r")
        prev = " "
        for i, c in enumerate(line):
            if c != " ":
                if i + len(MARKER) + 4 > len(line):
                    break
                if c == "-" and prev == "-":
                    x = line.find(MARKER)
                    if x >= 0:
                        x = x + len(MARKER) + 5
                        if x <= len(line):
                            cm = line[x - 5:] if x == len(line) else line[x - 5:x]
                            single = (cm != "false")
                        else:
                            single = True
                    break
                if prev == " " and c.isalpha():
                    # a line of SQL: this LINE is abandoned, the FILE is not
                    single = None
                    break
            prev = c
        if single is not None:
            break
    return True if single is None else single


def tx(answer):
    return "--single-transaction" if answer else "no transaction"


def part(n, title):
    print()
    print("=" * 70)
    print("PART %d - %s" % (n, title))
    print("=" * 70)
    print()


# ------------------------------------------------- the asserted answers
# From sge/src/dbm_log.rs, the test
# `the_single_transaction_comment_is_read_from_the_head_of_a_script`, whose
# doc comment reads: "[tx] the `--single-transaction=` comment a script may
# open with: read up to the first SQL line; a value that is not `false`, or
# none, means true". Seven cases, in the test's order.
UNIT = [
    ("end.sql", b"-- --single-transaction=false\nselect 1;\n", False, ""),
    ("mid.sql", b"-- --single-transaction=false, for the copy below\nselect 1;\n",
     False, "only the five characters after = are compared"),
    ("short.sql", b"-- --single-transaction=no\nselect 1;\n", True,
     "=no is not =false, so the transaction is KEPT"),
    ("sql.sql", b"select id from some_long_table_name;\n", True, ""),
    ("binary.sql", b"-- a header comment line\n\xff\xfe not text\n", True,
     "a line that is not UTF-8 ends the scan"),
    ("none.sql", b"", True, ""),
    ("missing.sql", None, True, "a file that cannot be opened"),
]

# From sge/src/dbm_log.rs, the test `v_test`, which asserts the scanner's
# answer for three fixture files of the repository. Their bytes are
# transcribed here from sge/tests/test_scen/case1/.
FIXTURES = [
    ("P1_1__data.sql", b"--single-transaction=false\n\nselect 'pre';\n", False,
     "a P file carries the marker - the SCANNER is not restricted to V"),
    ("V1_1__sample_ddl.sql",
     b"--test\n-- test --single-transaction=false\n\n"
     b"insert into test_schema.test_table (test) values (NULL);\n", False,
     "the marker is on line TWO, not line one"),
    ("R1_1__data.sql",
     b"--test\n-- test --single-transaction=true\n-- --test\n"
     b"-- -- test --single-transaction=false\nselect 'RR';", True,
     "two markers disagree: the FIRST one found decides"),
]

bad = 0

part(1, "the answers sge's own tests assert, through the port")

print("  seven cases from")
print("  the_single_transaction_comment_is_read_from_the_head_of_a_script")
print()
for name, blob, want, note in UNIT:
    got = find_single_transaction(blob)
    mark = "ok" if got == want else "BAD"
    if got != want:
        bad += 1
    print("   %-4s %-20s %s" % (mark, name, tx(got)))
    if note:
        print("        %s" % note)
print()
print("  three repository fixtures from v_test")
print("  (sge/tests/test_scen/case1/, bytes transcribed)")
print()
for name, blob, want, note in FIXTURES:
    got = find_single_transaction(blob)
    mark = "ok" if got == want else "BAD"
    if got != want:
        bad += 1
    print("   %-4s %-20s %s" % (mark, name, tx(got)))
    if note:
        print("        %s" % note)
print()
print("  %d of %d answers agree with what CI asserts."
      % (len(UNIT) + len(FIXTURES) - bad, len(UNIT) + len(FIXTURES)))

part(2, "every spelling tried, and the five that quietly do nothing")

SPELLINGS = [
    ("--single-transaction=false", "the transaction is given up"),
    ("-- single-transaction=false", "no match: the space breaks the literal"),
    ("--single-transaction=FALSE", "no match on the value"),
    ("--single-transaction=no", "no match on the value"),
    ("--single-transaction=off", "no match on the value"),
    ("--single-transaction=0", "no match on the value"),
    ("--single-transaction=falsely", "MATCH: the first five are 'false'"),
]
print("  Each written as the whole of a comment line, on its own line, with")
print("  a statement under it. The match is on the 21 characters")
print("  `--single-transaction=` followed by exactly the five characters")
print("  `false`; everything else means true.")
print()
print("  %-32s %s" % ("written", "effect"))
print("  " + "-" * 64)
for text, note in SPELLINGS:
    blob = ("-- %s\nselect 1;\n" % text).encode("utf-8")
    print("  %-32s %s" % (text, tx(find_single_transaction(blob))))
    print("  %-32s   %s" % ("", note))
print()
print("  `=no` is the one of these with a test behind it, pinning it to")
print("  true - so the behaviour is TESTED while documented nowhere. And")
print("  the author's own article recommends `--version_transaction=no`,")
print("  which works only because that KEY is compared for equality with")
print("  `single` rather than for inequality with `false`.")

part(3, "where in the file the marker may be, which is not what is written")

CASES = [
    ("line 1", b"-- --single-transaction=false\nselect 1;\n"),
    ("line 2, line 1 a short comment",
     b"--test\n-- test --single-transaction=false\nselect 1;\n"),
    ("line 2, line 1 a long comment",
     b"-- a header long enough to be scanned\n"
     b"-- --single-transaction=false\nselect 1;\n"),
    ("line 4, AFTER a statement",
     b"-- a header long enough to be scanned\ncreate table t (id int);\n"
     b"\n-- --single-transaction=false\ninsert into t values (1);\n"),
    ("line 40, after many statements",
     b"-- a header long enough to be scanned\n"
     + b"insert into t values (1);\n" * 38
     + b"-- --single-transaction=false\nselect 1;\n"),
    ("in the middle of a line of SQL",
     b"insert into t values (1); -- --single-transaction=false\n"),
    ("no marker anywhere", b"create table t (id int);\nselect 1;\n"),
    ("a comment MENTIONING the marker",
     b"-- a header long enough to be scanned\n"
     b"-- do not write --single-transaction=false here, it is read\n"
     b"select 1;\n"),
]
for label, blob in CASES:
    print("  %-34s %s" % (label, tx(find_single_transaction(blob))))
print()
print("  The code's own documentation comment says the marker is 'read up")
print("  to the first SQL line', and the command-line help and the article")
print("  both say the FIRST line of the file. The loop says otherwise: a")
print("  line of SQL abandons that LINE and not the file, so the scan runs")
print("  to the end or to the first marker, whichever comes first. The")
print("  shipped example sge/examples/simple/V1_1__sample_ddl.sql puts the")
print("  marker on line 2, so even the documented position is not the one")
print("  in use. All of that is DERIVED from the loop, and nothing tests")
print("  the case it covers.")
print()
print("  One case is the exception that proves the rule: a marker on the")
print("  same line as a statement is NOT read, because the line is")
print("  abandoned at its first alphabetic character, which comes first. It")
print("  has to be a comment line of its own.")
print()
print("  And the last case is the trap that follows from all of the above:")
print("  a comment line that merely TALKS about the marker is a marker. A")
print("  script cannot document its own transaction behaviour, because the")
print("  documentation is read as the setting. The only safe place to")
print("  write about it is outside the file - which is why V1_3 of this")
print("  directory spells the literal on line 1 and nowhere else.")

part(4, "and the line that is too short to be scanned at all")

print("  Before anything else, each character's position i is tested:")
print("    if i + 21 + 4 > l.len() { break }")
print("  21 is the length of `--single-transaction=`, so a line is read at")
print("  position i only while 25 of its characters are still to come. A")
print("  comment line too short for that is passed over whole, in silence.")
print()
SHORT = [
    "--test",
    "-- short",
    "--single-transaction=fals",
    "--single-transaction=false",
    "  --single-transaction=false",
    "-- --single-transaction=false",
]
print("  %-32s %-7s %s" % ("the only comment line in the file", "length",
                           "effect"))
print("  " + "-" * 66)
for text in SHORT:
    blob = (text + "\nselect 1;\n").encode("utf-8")
    print("  %-32s %-7d %s" % (text, len(text),
                               tx(find_single_transaction(blob))))
print()
print("  `--single-transaction=false` on its own is 26 characters and it")
print("  works, because the match is tried at position 1 where 25")
print("  characters are still to come - the `+ 4` rather than `+ 5` in that")
print("  test is exactly the slack that allows it. The repository's own P")
print("  fixture is that line and nothing else.")
print()
print("  Cut one character off that line and it stops being scanned at")
print("  all, so a truncated marker on a bare line is not a marker with a")
print("  bad value - it is a line the scanner never looks at. Where the")
print("  line is long enough to be scanned but the value is cut short or")
print("  merely different, the two arms of the comparison answer:")
print()
for text in ["-- --single-transaction=fal", "-- --single-transaction=falsx"]:
    blob = (text + "\nselect 1;\n").encode("utf-8")
    print("  %-32s %-7d %s" % (text, len(text),
                               tx(find_single_transaction(blob))))
print()
print("    if x <= l.len() { Some(cm != \"false\") } else { Some(true) }")
print()
print("  Three routes to the same answer - the line not scanned, the value")
print("  not fitting, the value not matching - and all three are silent.")
print()
print("  Leading spaces, by contrast, are harmless: the search is absolute")
print("  while the test is relative, so the spaces lengthen the line as")
print("  much as they move the dashes. Those are the shapes a reader")
print("  is likely to guess wrong, and nothing in any document or message")
print("  mentions the rule at all.")
print()
print("  It is also why line 1 of the shipped example")
print("  sge/examples/simple/V1_1__sample_ddl.sql - the six characters")
print("  `--test` - costs nothing: it is too short to be read, so the")
print("  marker on line 2 is still the first one found.")

part(5, "what the opt-out costs, which no repository source states")

print("  The scanner answers for any file. The EXECUTOR reads that answer")
print("  for a V file only:")
print()
print("    let single_transaction = if self.source_type == 'V' {")
print("        match cfg.get_opt(\"version_transaction\") {")
print("            Some(t) => t.as_str() == \"single\",")
print("            None => find_single_transaction(self.source.as_str()),")
print("        }")
print("    } else {")
print("        true")
print("    };")
print()
print("  (sge/src/dbm_log.rs, quoted.) Three readings follow from those")
print("  nine lines, and the first two are in no document:")
print()
print("    1  WHEN THE KEY IS SET IT DECIDES and the marker is not read -")
print("       `Some(t)` never reaches the scanner. Any value other than")
print("       `single` gives up the transaction, so a typo in the key is")
print("       an opt-out. DERIVED.")
print("    2  P, S, R and A files always get the transaction, whatever")
print("       their marker says. The P fixture of part 1 proves the")
print("       scanner answers for one; the executor never asks. SHIPPED.")
print("    3  A failed script runs again from its FIRST line, and it may")
print("       break earlier than the time before, because what ran before")
print("       the failure stayed committed. So a script that gives up its")
print("       transaction has to be re-runnable. That a failed script runs")
print("       again is TESTED; the cost is stated only in the author's")
print("       article, and that article's own example of how to be")
print("       re-runnable has the clause backwards - it adds IF NOT EXISTS")
print("       to a DROP, where PostgreSQL's clause is IF EXISTS.")

part(6, "this directory's own files, scanned")

here = os.path.dirname(os.path.abspath(__file__))
d = os.path.join(here, "each")
if os.path.isdir(d):
    for name in sorted(os.listdir(d)):
        if not name.endswith(".sql"):
            continue
        with open(os.path.join(d, name), "rb") as fh:
            blob = fh.read()
        print("  %-30s %s" % (name, tx(find_single_transaction(blob))))
    print()
    print("  A P file's answer is printed because the scanner gives one.")
    print("  The executor ignores it: only a V file's is read. That is the")
    print("  narrowing, and it is in the executor rather than the scanner.")
else:
    print("  each/ is not beside this file")

# ----------------------------------------------------------------- the gate
for name, blob, want, _ in UNIT + FIXTURES:
    assert find_single_transaction(blob) == want, name


def one(text):
    return find_single_transaction(("-- %s\nselect 1;\n" % text).encode())


assert one("--single-transaction=false") is False
assert one("-- single-transaction=false") is True
assert one("--single-transaction=FALSE") is True
assert one("--single-transaction=no") is True
assert one("--single-transaction=off") is True
assert one("--single-transaction=falsely") is False, "the first five characters"
assert find_single_transaction(
    b"-- a header long enough to be scanned\ncreate table t (id int);\n"
    b"\n-- --single-transaction=false\ninsert into t values (1);\n") is False, \
    "a marker after a statement is still read"
assert find_single_transaction(
    b"insert into t values (1); -- --single-transaction=false\n") is True, \
    "a marker on a line of SQL is not"
assert find_single_transaction(
    b"  --single-transaction=false\nselect 1;\n") is False, \
    "leading spaces are harmless: the search is absolute, the test relative"
assert find_single_transaction(
    b"-- a header long enough to be scanned\n"
    b"-- do not write --single-transaction=false here, it is read\n"
    b"select 1;\n") is False, "a comment ABOUT the marker is a marker"
assert find_single_transaction(
    b"--single-transaction=fals\nselect 1;\n") is True, \
    "25 characters: the line is never scanned at all"
assert find_single_transaction(
    b"-- --single-transaction=fals\nselect 1;\n") is True, \
    "scanned, found, and the value does not fit: the else arm"
assert bad == 0
print()
print("all assertions passed")
