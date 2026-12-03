#!/usr/bin/env python3
# 15-version-check: what "lowest" has to mean, and what it means by accident.
#
# `rppd_function.min_schema_version` is a varchar(80). No rppd code parses it
# (rd_fn.rs: it is in neither of the loader's two column lists), so whatever
# compares it is the deploy's own, and the deploy's first chance to get it
# wrong is to compare two version strings as strings.
#
# This program is a port of ONE function, sge's `semver_parse`
# (sge/src/dbm_files.rs), which is how sge itself reads a script's version:
#
#     if input is empty            -> 0.0.0
#     fd = first '.', ld = last '.'  (0 when there is none)
#     fd <  ld                     -> as written
#     fd == 0                      -> "<input>.0.0"
#     otherwise                    -> "<input>.0"
#     then semver::Version::parse, and an error is an error
#
# It is evidence about the ARGUMENT - that an ordering has to be chosen - and
# never about rppd's code, which performs no comparison at all. Where this
# port and the crate disagree, the crate is right and this file is to be
# corrected against it.
#
# No database, no arguments, nothing written:  python3 order.py

import itertools


# ---------------------------------------------------------------- the grammar

class Bad(Exception):
    pass


def semver_parse(text):
    """sge/src/dbm_files.rs::semver_parse, ported. Returns the expanded
    string and a precedence key."""
    if text == "":
        return "0.0.0", key("0.0.0")
    fd = text.find(".")
    ld = text.rfind(".")
    fd = 0 if fd < 0 else fd
    ld = 0 if ld < 0 else ld
    if fd < ld:
        grown = text
    elif fd == 0:
        grown = "{}.0.0".format(text)
    else:
        grown = "{}.0".format(text)
    return grown, key(grown)


def key(grown):
    """semver precedence for the expanded string: three numbers, then a
    pre-release, which is BELOW the same three numbers with none."""
    core, _, rest = grown.partition("+")
    core, _, pre = core.partition("-")
    parts = core.split(".")
    if len(parts) != 3:
        raise Bad("not three numbers: {}".format(grown))
    nums = []
    for p in parts:
        if not p.isdigit():
            raise Bad("not a number: {}".format(p if p else "<empty>"))
        nums.append(int(p))
    if pre == "":
        return (tuple(nums), 1, ())
    ids = []
    for p in pre.split("."):
        ids.append((0, int(p), "") if p.isdigit() else (1, 0, p))
    return (tuple(nums), 0, tuple(ids))


def shown(text):
    try:
        grown, k = semver_parse(text)
        return grown, k, None
    except Bad as e:
        return None, None, str(e)


# ------------------------------------------------------------------- printing

def rule(title):
    print("=" * 74)
    print(title)
    print("=" * 74)


SPELLINGS = ["", "3", "1.4", "1.4.0", "1.4.2", "10", "1.10", "1.9",
             "2.0.0-rc.1", "2.0.0", "1.4.2.1", "x.y", ".5", "v1.4"]

rule("Part 1 - what sge's rule makes of a version string")
print("""
A port of semver_parse, on the spellings a varchar(80) can hold. `grown`
is what the short form expands to; `key` is the precedence that orders it.
""")
print("  {:<12} {:<12} {}".format("written", "grown", "key or the error"))
for s in SPELLINGS:
    grown, k, err = shown(s)
    label = '""' if s == "" else s
    if err:
        print("  {:<12} {:<12} ERROR {}".format(label, grown or "-", err))
    else:
        core, pre, ids = k
        tail = "" if pre else "  pre-release, so below {}".format(
            ".".join(str(n) for n in core))
        print("  {:<12} {:<12} {}{}".format(
            label, grown, ".".join(str(n) for n in core), tail))
print("""
  Four of these are not versions, and sge says so rather than guessing:
  an error from semver_parse ends the migration where sge reads it. A
  deploy comparing min_schema_version has to decide the same four cases
  for itself, because nothing decides them for it.
""")

rule("Part 2 - the same strings in byte order")
print("""
Byte order is what a deploy gets without choosing: Python's `<` on two
strings, `C` collation in PostgreSQL, `sort` in a shell. Another
collation can order these differently again, which is the point: the
column's type supplies an answer and it is not the schema's answer.
""")
ok = [s for s in SPELLINGS if shown(s)[2] is None and s != ""]
by_semver = sorted(ok, key=lambda s: shown(s)[1])
by_bytes = sorted(ok)
print("  by sge's rule : {}".format("  ".join(by_semver)))
print("  by byte order : {}".format("  ".join(by_bytes)))
print()
disagree = [(a, b) for a, b in itertools.combinations(ok, 2)
            if (shown(a)[1] < shown(b)[1]) != (a < b)
            and shown(a)[1] != shown(b)[1]]
print("  pairs the two orders disagree about: {} of {}".format(
    len(disagree), len(list(itertools.combinations(ok, 2)))))
for a, b in disagree:
    lo = a if shown(a)[1] < shown(b)[1] else b
    print("    {:<12} vs {:<12} sge: {:<12} lower; bytes: {}"
          .format(a, b, lo, min(a, b)))

rule("Part 3 - the gate, run both ways")
print("""
The quantity a gate honouring rppd.yaml's contract needs is "what the
WHOLE cluster has deployed", and the lowest of the nodes is the only
reading of it that is safe: a body must not run on the node that is
furthest behind. Five nodes mid-roll, and one function's declared
minimum, decided by each ordering.
""")
NODES = {"n1": "1.10", "n2": "1.9", "n3": "1.4", "n4": "2.0.0-rc.1",
         "n5": "1.4.2"}
print("  the nodes:")
for n in sorted(NODES):
    grown, k, _ = shown(NODES[n])
    print("    {}  sge_history's highest version: {:<12} -> {}".format(
        n, NODES[n], grown))
lowest_semver = min(NODES.values(), key=lambda s: shown(s)[1])
lowest_bytes = min(NODES.values())
print()
print("  lowest by sge's rule : {}".format(lowest_semver))
print("  lowest by byte order : {}".format(lowest_bytes))
print("""
  They are not the same node. A deploy that took the byte-order answer
  would believe the cluster is further ahead than it is.
""")
print("  {:<22} {:<10} {:<10}".format(
    "min_schema_version", "sge rule", "bytes").rstrip())
for want in ["1.4", "1.4.2", "1.9", "1.10", "2.0.0"]:
    wk = shown(want)[1]
    by_s = "install" if shown(lowest_semver)[1] >= wk else "refuse"
    by_b = "install" if lowest_bytes >= want else "refuse"
    note = "<- differ" if by_s != by_b else ""
    print("  {:<22} {:<10} {:<10} {}".format(want, by_s, by_b, note).rstrip())
print("""
  Two of the five rows differ, and they differ in both directions. At
  1.10 byte order installs a body onto a cluster whose lowest node is at
  1.4 - the failure the declaration exists to prevent. At 1.4 it refuses
  a body every node could run, which is the failure that gets the gate
  switched off.
""")

rule("Part 4 - and R is not ordered at all")
print("""
schema_git_tag is the other half, and required_version says which half
applies: V, R, B or NULL (rppd/README.md, "What a function requires of
the schema"). A tag is identity, not ordering, because a repeatable R
script runs again whenever its content changes and its content can
change inside one version - so no version number says which R ran. The
only comparison a tag admits is equality.
""")
DECLARED_TAG = "v1.4-r7"
TAGS = {"n1": "v1.4-r7", "n2": "v1.4-r7", "n3": "v1.4-r6",
        "n4": "v1.4-r7", "n5": "v1.4-r7"}
for n in sorted(TAGS):
    print("    {}  sge_history's script_tag: {:<10} {}".format(
        n, TAGS[n], "same" if TAGS[n] == DECLARED_TAG else "DIFFERS"))
agreed = len(set(TAGS.values())) == 1
print()
print("  declared schema_git_tag : {}".format(DECLARED_TAG))
print("  every node agrees       : {}".format("yes" if agreed else "no"))
print("""
  required_version = 'R' : refuse - one node ran a different R
  required_version = 'V' : the Part 3 answer, which says nothing of r6
  required_version = 'B' : refuse, because R refuses
  required_version NULL  : install, which is what every row holds today

  There is no "lowest tag" line to print here, and that absence is the
  whole reason the declaration has two columns instead of one.
""")
