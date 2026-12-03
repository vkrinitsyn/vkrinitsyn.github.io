#!/usr/bin/env python3
"""The checksum, and what clearing one does - per script type.

A model, not the product. Two things are checked here:

PART 1  the digest sge records for a script is the base64 of its MD5, and the
        four values asserted in sge/src/dbm_log.rs's test
        a_script_checksum_is_the_base64_md5_of_its_bytes are reproduced from
        Python's hashlib - which is what that test says it is pinned to. If a
        line of part 1 says MISMATCH, either this file or that test is wrong.

PART 2  the branch sge/src/dbm_log.rs::StatementLog::deploy takes when the
        history already holds a row for a script, written out as a table. The
        branch itself is three lines of Rust; the point of writing it as a
        table is that the answer depends on the script's TYPE, and the practice
        built on it is sold without that qualifier.

PART 3  the operator practice - clear the checksum, let the next migrate
        re-deploy - and the type where it silently does nothing.

Nothing here connects to a database, runs psql or reads sge's code at run time.
The rules in part 2 are transcribed from that function by hand.
"""

import base64
import hashlib

# the four digests pinned in sge/src/dbm_log.rs, test
# a_script_checksum_is_the_base64_md5_of_its_bytes
PINNED = [
    ("an empty file", b"", "1B2M2Y8AsgTpgAmY7PhCfg=="),
    ("select 1; and a newline", b"select 1;\n", "BkL3/eWtxebpRk2UNMGIew=="),
    ("exactly two 1 KiB buffers", bytes(range(256)) * 8, "FXapTWyzNN0SbLHCfxng8g=="),
    ("two buffers and a part", bytes(range(256)) * 9, "E2ZUZ2tK7X7V3//4rVjvNg=="),
]

SKIP = "skipped, nothing run"
RUN = "run again"
REFUSE = "SGE-E305, the run stops"


def digest(data):
    """base64 of the MD5 digest, as hash_md5() in sge/src/dbm_log.rs."""
    return base64.b64encode(hashlib.md5(data).digest()).decode()


def deploy(source_type, row, file_digest, checksum_setting):
    """What deploy() does with a script the history already has a row for.

    `row` is the history row: None when there is none, or a dict with its
    `ok` and `checksum`. Transcribed from StatementLog::deploy and
    StatementLog::load_all in sge/src/dbm_log.rs:

      - load_all reads rows `where target = $1 and ok`, so a row whose run
        failed is not in the map at all and the script is simply run;
      - a NULL checksum is read as the empty string, so a cleared checksum is
        a differing checksum rather than a missing row;
      - equal checksums return Ok(0) - the skip - for every type;
      - a differing checksum returns an error for V and P when the `checksum`
        setting is on and Ok(0) when it is off;
      - every other type falls through the branch and is deployed.
    """
    if row is None or not row["ok"]:
        return RUN, "no row the run can see"
    if row["checksum"] == file_digest:
        return SKIP, "checksums equal"
    if source_type in ("V", "P"):
        if checksum_setting:
            return REFUSE, "immutable, and the bytes changed"
        return SKIP, "immutable, and the setting is off"
    return RUN, "mutable: a moved checksum is the trigger"


def rule(width=74):
    print("-" * width)


def part1():
    print()
    print("=" * 74)
    print("PART 1 - the digest, against the four values the test pins")
    print("=" * 74)
    print()
    print("  %-26s %8s  %-26s %s" % ("file", "bytes", "base64 of its MD5", "pinned"))
    rule()
    bad = 0
    for name, data, want in PINNED:
        got = digest(data)
        same = got == want
        if not same:
            bad += 1
        print("  %-26s %8d  %-26s %s" % (name, len(data), got, "ok" if same else "MISMATCH"))
    rule()
    print()
    print("  Four for four. The digest is not the product's own invention and")
    print("  not a CRC: it is MD5, base64-encoded, over the file's bytes, so")
    print("  any language with an md5 can compute what a history row should")
    print("  hold. The test says it is pinned to Python's hashlib precisely so")
    print("  that a change of MD5 crate cannot make every applied script read")
    print("  as modified.")
    return bad


def part2():
    print()
    print("=" * 74)
    print("PART 2 - the same four states, per script type")
    print("=" * 74)
    print()
    body = b"create or replace function f() returns int as $$ select 1 $$ language sql;\n"
    d = digest(body)
    states = [
        ("no row at all", None),
        ("row, ok, same checksum", {"ok": True, "checksum": d}),
        ("row, ok, checksum differs", {"ok": True, "checksum": "ZGlmZmVyZW50IGJ5dGVz"}),
        ("row, ok, checksum cleared", {"ok": True, "checksum": ""}),
        ("row, the run failed", {"ok": False, "checksum": d}),
    ]
    print("  %-26s %-14s %-24s %s" % ("the history row", "type", "checksum=false",
                                      "checksum=true"))
    rule(94)
    for label, row in states:
        for st, kind in (("R", "repeatable"), ("V", "versioned"), ("P", "pre-deploy")):
            off, _ = deploy(st, row, d, False)
            on, _ = deploy(st, row, d, True)
            shown = label if st == "R" else ""
            print("  %-26s %-14s %-24s %s" % (shown, "%s  %s" % (st, kind), off, on))
        rule(94)
    print()
    print("  Read the last column down. The setting changes one thing only:")
    print("  whether a changed immutable script stops the run or is passed")
    print("  over in silence. It changes nothing about a repeatable script,")
    print("  which re-runs on a moved checksum by design, and nothing about a")
    print("  row whose run failed, which is not read at all.")
    print()
    print("  The silent cell is the one worth staring at: V or P, the bytes")
    print("  changed, the setting off - nothing run, nothing said, and the")
    print("  history still carries the old digest. That is the default.")


def part3():
    print()
    print("=" * 74)
    print("PART 3 - clear the checksum, and the type it does nothing for")
    print("=" * 74)
    print()
    print("  The practice: a function's body has to go back to what it was, so")
    print("  the operator clears the checksum on its history row and lets the")
    print("  next migrate deploy whatever the file now holds.")
    print()
    new_body = b"create or replace function f() returns int as $$ select 2 $$ language sql;\n"
    d_new = digest(new_body)
    d_old = digest(b"create or replace function f() returns int as $$ select 1 $$ language sql;\n")
    for st, kind, setting in (("R", "repeatable", False), ("V", "versioned", False),
                              ("V", "versioned", True), ("P", "pre-deploy", False)):
        before = {"ok": True, "checksum": d_old}
        after = {"ok": True, "checksum": ""}
        b_out, _ = deploy(st, before, d_new, setting)
        a_out, why = deploy(st, after, d_new, setting)
        print("  %s %-11s checksum=%s" % (st, kind, str(setting).lower()))
        print("      before clearing:  %s" % b_out)
        print("      after clearing:   %-24s (%s)" % (a_out, why))
        print("      the practice:     %s" % (
            "works" if a_out == RUN else "does nothing the clearing caused"))
        print()
    print("  So the sentence 'clear the checksum and it re-deploys' is true of")
    print("  a repeatable script and false of a versioned or pre-deploy one.")
    print("  For those two the clearing is not a smaller version of the same")
    print("  thing: the row has to be removed, because what the row's presence")
    print("  decides is not its digest.")
    print()
    print("  Not covered: S, the declarative schema. By deploy()'s own branch")
    print("  every type that is not V or P falls through and is deployed, but")
    print("  whether a schema row reaches that branch at all is one of the")
    print("  chapter's open questions, so this file does not answer it.")


def assertions():
    d = digest(b"x")
    checks = [
        (deploy("R", {"ok": True, "checksum": "other"}, d, False)[0] == RUN,
         "a repeatable script with a moved checksum runs, setting off"),
        (deploy("R", {"ok": True, "checksum": "other"}, d, True)[0] == RUN,
         "and runs with the setting on: the setting is not about R"),
        (deploy("V", {"ok": True, "checksum": "other"}, d, False)[0] == SKIP,
         "a changed versioned script is passed over by default"),
        (deploy("V", {"ok": True, "checksum": "other"}, d, True)[0] == REFUSE,
         "and refused with the setting on"),
        (deploy("V", {"ok": True, "checksum": ""}, d, False)[0] == SKIP,
         "clearing a versioned row's checksum changes nothing"),
        (deploy("V", {"ok": False, "checksum": d}, d, True)[0] == RUN,
         "a row whose run failed is not read, so the script runs again"),
        (deploy("P", {"ok": True, "checksum": d}, d, True)[0] == SKIP,
         "an equal checksum is the only skip that holds with the setting on"),
        (all(digest(data) == want for _, data, want in PINNED),
         "the four pinned digests"),
    ]
    print()
    bad = [why for ok, why in checks if not ok]
    for why in bad:
        print("  ASSERTION FAILED: %s" % why)
    print("all assertions passed" if not bad else "%d assertions failed" % len(bad))
    return len(bad)


if __name__ == "__main__":
    failed = part1()
    part2()
    part3()
    failed += assertions()
    raise SystemExit(1 if failed else 0)
