#!/usr/bin/env python3
# 08-snapshot-data-round-trip - where a snapshot writes a CSV, what it records
# in the schema file beside it, and where the next migration then looks.
#
# A PORT, not the product. Four decisions are read out of sge/src/dbm_etl.rs and
# rewritten here so that the pairs can be printed:
#
#   Etl::from        the four branches that pick the data directory
#   Etl::dump_to     the generated file name, with the directory in front of it
#   find_set/sets    t.data_file = Some(dump_to)    - the whole path, assigned
#   Etl::deploy_all  let file = format!("{}{}", self.dir, data_file)
#
# No database, no sge binary, nothing written outside this program's own memory.
# Where this disagrees with the crate, the crate is right and this file is to be
# corrected against it.
#
# Run: python3 paths.py          (python paths.py on Windows)

import posixpath


# ---------------------------------------------------------------- Etl::from --
def data_dir(snapshot_to=None, source_dir=None, dirs=()):
    """The data directory, as Etl::from picks it. `dirs` is the set of paths
    that exist as directories, because the first branch asks is_dir()."""
    if snapshot_to is None:
        d = source_dir if source_dir is not None else "./"
        schema_dump = None
    else:
        if snapshot_to.rstrip("/") in [x.rstrip("/") for x in dirs]:
            d = snapshot_to
        else:
            x = snapshot_to.rfind("/")
            d = "./" if x < 0 else snapshot_to[:x]
        schema_dump = snapshot_to
    return (d if d.endswith("/") else d + "/"), schema_dump


# ------------------------------------------------------------ Etl::dump_to ---
def dump_to(d, ftype, ver=None, there=()):
    """The generated file name: the highest D<n> in the directory ending in the
    same suffix, plus one - or --snapshot_version, each '.' an '_'. The
    directory is part of the returned name."""
    i = 0
    for name in there:
        if len(name) > 1 and name[0] == "D" and name.endswith(ftype):
            prefix = name.split("__")[0]
            try:
                n = int(prefix[1:])
            except ValueError:
                continue
            if -32768 <= n <= 32767 and n > i:
                i = n
    num = str(i + 1) if ver is None else ver.replace(".", "_")
    sep = "" if d.endswith("/") else "/"
    return "{}{}D{}__{}".format(d, sep, num, ftype)


# -------------------------------------------------------- Etl::deploy_all ----
def looked_for(d, data_file):
    """What the loader opens: its own directory, then whatever the schema file
    says - which is already a path when sge wrote that schema file."""
    return "{}{}".format(d, data_file)


def same(a, b):
    return posixpath.normpath(a) == posixpath.normpath(b)


# --------------------------------------------------------------- the cases ---
def line(label, value):
    print("  {:<26} {}".format(label, value))


def case(title, snap, load, schema="app", table="t", db="app", ver=None,
         dirs=(), there=()):
    """One snapshot invocation and one migration invocation, end to end."""
    print()
    print("  " + title)
    sd, _ = data_dir(dirs=dirs, **snap)
    csv = dump_to(sd, "{}_{}.csv".format(schema, table), ver, there)
    yml = dump_to(sd, "{}.yaml".format(db), ver, there)
    line("snapshot's data dir", sd)
    line("the CSV written", csv)
    line("the schema file written", yml)
    line("data_file recorded in it", csv)
    ld, _ = data_dir(dirs=dirs, **load)
    opened = looked_for(ld, csv)
    line("the load's data dir", ld)
    line("the path it opens", opened)
    found = same(opened, csv)
    line("the CSV is there", "yes" if found else "NO - SGE-E412")
    line("a bare name would open", looked_for(ld, posixpath.basename(csv)))
    return found


def args(**kw):
    return kw


print("=" * 78)
print("Part 1 - one snapshot, one migration, five ways round")
print("=" * 78)
print("""Each case is `sge snapshot` with the options on the first line, then
`sge migrate` with the options on the second, reading the schema
file the snapshot just wrote. `data_file` is what the snapshot
records; the path it opens is dir + data_file, both sides' own.""")

results = []
results.append(("1 both at the default", case(
    "snapshot: (no --snapshot_to)        migrate: (no option)",
    args(snapshot_to=None), args(snapshot_to=None))))

results.append(("2 a directory, loaded by --source_dir", case(
    "snapshot: --snapshot_to=out/        migrate: --source_dir=out",
    args(snapshot_to="out/"), args(source_dir="out"), dirs=("out/",))))

results.append(("3 a directory, loaded by --snapshot_to", case(
    "snapshot: --snapshot_to=out/        migrate: --snapshot_to=out/",
    args(snapshot_to="out/"), args(snapshot_to="out/"), dirs=("out/",))))

results.append(("4 a named file in a directory", case(
    "snapshot: --snapshot_to=out/s.yaml  migrate: --snapshot_to=out/s.yaml",
    args(snapshot_to="out/s.yaml"), args(snapshot_to="out/s.yaml"),
    dirs=("out/",))))

results.append(("5 the default spelled out", case(
    "snapshot: --snapshot_to=./          migrate: (no option)",
    args(snapshot_to="./"), args(snapshot_to=None), dirs=("./",))))

print()
print("-" * 78)
for name, ok in results:
    print("  {:<40} {}".format(name, "the round trip holds" if ok
                               else "the round trip breaks"))
print("""
  Only the two cases whose data directory is `./` hold, and they hold
  by accident: `./` + `./D1__app_t.csv` normalises to the same file.
  Name any other directory and the directory is in the path twice.""")

print()
print("=" * 78)
print("Part 2 - the model against a committed expectation")
print("=" * 78)
print("""sge's own integration test 4 takes a snapshot of its case2 database with
--snapshot_to=./tests/test_scen/case2/dump.yaml, --snapshot_data=
test_ref_table,test_table and --snapshot_version=2, and diffs the result
against the committed tests/test_scen/case2/test.result.dump.yaml. That
fixture's data_file lines are the one place in the repository where the
shipped spelling is written down. The model has to reproduce them.""")

cfg = dict(snapshot_to="./tests/test_scen/case2/dump.yaml")
d, _ = data_dir(dirs=(), **cfg)
print()
line("the data directory", d)
expected = [
    "./tests/test_scen/case2/D2__test_schema_test_ref_table.csv",
    "./tests/test_scen/case2/D2__test_schema_test_table.csv",
]
ok = True
for t in ("test_ref_table", "test_table"):
    got = dump_to(d, "test_schema_{}.csv".format(t), ver="2")
    hit = got in expected
    ok = ok and hit
    line("data_file, " + t, got)
    line("", "as committed" if hit else "DIFFERS")
print()
print("  the two hand-written inputs beside it, tests/test_scen/case2/")
print("  S1_2__schema.yaml, carry `data_file: D1__test.csv` and")
print("  `data_file: D1__test_ref.csv` - bare names, as the man page's")
print("  example and the --etl help both say they should be.")
print()
print("  model agrees with the fixture: " + ("yes" if ok else "NO"))

print()
print("=" * 78)
print("Part 3 - and what re-reading that fixture would open")
print("=" * 78)
print("""Nothing in CI migrates from a snapshot sge wrote. Test 4 re-migrates
case2 from its hand-written S1_2__schema.yaml, not from dump.yaml. Had it
re-read its own dump as a schema file, with the same --snapshot_to, the
loader would prepend the directory to a path that already has it:""")
print()
for f in expected:
    print("    reads   " + f)
    print("    opens   " + looked_for(d, f))
    print("    exists  " + ("yes" if same(looked_for(d, f), f) else "no"))
print("""
Two further things stand between a snapshot and a migration from it, and
neither is this bug:

  - a snapshot written into a directory is named D<n>__<database>.yaml,
    and migrate reads a schema file only if its name starts with S and
    parses as S<version>__<name> (sge/src/dbm_files.rs, load_dir). The
    file has to be renamed before it is a declaration at all.
  - the CSV's own name carries a D<n>__ prefix, which --etl reads as the
    load order rather than as a deployment version.""")
