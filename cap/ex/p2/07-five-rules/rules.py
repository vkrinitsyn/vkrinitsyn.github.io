#!/usr/bin/env python3
"""07-five-rules - the five --etl rules and the directory they look in, as a
model of the shipped decision rather than as a run of it.

Self-contained: no database, no files read or written, no arguments.

    python3 rules.py

What it is a port of, line for line:

  sge/src/dbm_etl.rs  Etl::from            the four branches that fix the data
                                           directory from --snapshot_to and
                                           --source_dir
  sge/src/dbm_etl.rs  Etl::find            whether a table is named in
                                           --snapshot_data
  sge/src/dbm_etl.rs  Etl::deploy_all      the per-table decision, the two
                                           early returns, and the fact that
                                           every file is collected before any
                                           of them is loaded
  sge/src/dbm_etl.rs  EtlComposer::new     update = do_force_update AND the
                                           schema-qualified name is listed
  sge/src/dbm_etl.rs  EtlComposer::deploy  clean = update, for the DELETE
  sge/src/dbm_etl.rs  DataFileVersion      version, then weight, then name
  sge/src/dbm_etl.rs  pseudo_weight        the count of the declaration's own
                                           foreign-key columns
  sge/src/dbm_files.rs  parse_type         the version in a D<n>__ prefix, and
                                           version 0 for a name without one

It models a mechanism. It is evidence about the shape of the decision table in
the author's ETL article, never about the crate's code: where the two disagree,
the crate is right and this file is to be corrected against it.

Part 1 runs the article's own three layouts against the article's own
invocations and says, cell by cell, what the shipped decision is.
Part 2 is the gate behind most of the divergences.
Part 3 is the order the files load in.
"""

ARTICLE = "cap/p4old/07-etl-extract-transform-load.md"


# ---------------------------------------------------------------- the model --

def norm(path):
    """One spelling per path, so that ./x and x are one file."""
    return path[2:] if path.startswith("./") else path


class Tbl:
    """A table declaration, as much of one as the load path reads."""

    def __init__(self, schema, name, data_file, fks=0, template=False):
        self.schema = schema
        self.name = name
        self.data_file = data_file
        self.fks = fks
        self.template = template

    @property
    def qualified(self):
        return "%s.%s" % (self.schema, self.name)


class Scope:
    """--snapshot_data, parsed as Etl::from parses it: a name with a dot keeps
    its schema, a name without one matches that table in any schema."""

    def __init__(self, text=None):
        self.text = text
        self.entries = []          # (schema or None, table)
        self.keys = {}             # get_name() -> schema or None
        for part in (text.split(",") if text else []):
            name = part.split(":")[0]
            bits = name.split(".")
            schema = bits[0] if len(bits) > 1 else None
            self.entries.append((schema, bits[-1]))
            self.keys[name if schema else bits[-1]] = schema

    def is_empty(self):
        return not self.entries

    def find(self, schema, table):
        """Etl::find: the schema-qualified name, else the bare name but only
        where the entry carried no schema of its own."""
        if "%s.%s" % (schema, table) in self.keys:
            return True
        if table in self.keys:
            return self.keys[table] is None
        return False

    def holds_qualified(self, qualified):
        """What EtlComposer::new asks of the same list: get("schema.table")."""
        return qualified in self.keys


def etl_dir(snapshot_to, source_dir, dirs):
    """Etl::from's four branches, in order. `dirs` is the set of paths that
    exist as directories, because the first branch is Path::new(f).is_dir()
    and a name that is not there falls through to the one after it."""
    if snapshot_to is None:
        d = source_dir if source_dir is not None else "./"
    elif snapshot_to in dirs:
        d = snapshot_to
    elif "/" in snapshot_to:
        d = snapshot_to[:snapshot_to.rfind("/")]
    else:
        d = "./"
    return d if d.endswith("/") else d + "/"


def parse_version(data_file):
    """dbm_files::parse_type, then semver_parse: the text between the first
    character and "__", underscores read as dots. No "__" at all is version 0
    with an empty version string - and DataFileVersion::new prints the parse
    error and carries on."""
    base = data_file.rsplit("/", 1)[-1]
    if not base.lower().endswith(".csv"):
        return (0, 0, 0), "", False
    if "__" not in base:
        return (0, 0, 0), "", True
    raw = base[1:base.find("__")].replace("_", ".")
    if raw == "":
        return (0, 0, 0), "", False
    bits = [int(x) if x.isdigit() else 0 for x in raw.split(".")]
    while len(bits) < 3:
        bits.append(0)
    return tuple(bits[:3]), raw, False


def order_key(data_file, fks):
    """DataFileVersion::order: version, then weight, then the base name."""
    version, _text, _noisy = parse_version(data_file)
    return version, fks, data_file.rsplit("/", 1)[-1]


def deploy_all(tables, rule, scope, data_dir, present, history=()):
    """Etl::deploy_all with EtlComposer::new's gate folded in.

    Returns (per-table outcome, the note the pass ended on). The shipped
    function's two loops are kept apart on purpose: every file is collected
    first and only then is any of them loaded, so a return out of the
    collecting loop drops the files already collected."""
    present = set(norm(p) for p in present)
    collected = []                      # (table, deploy_update)
    outcome = {t.qualified: "not reached" for t in tables}
    note = "ok"

    for t in tables:
        if t.template or t.data_file is None:
            outcome[t.qualified] = "no data file"
            continue
        path = norm(data_dir + t.data_file)

        if rule == "ignore":
            if path not in present:
                # warn etl.ignore_missing, then return Ok(false): the pass
                # ends, with no error and with nothing loaded
                outcome[t.qualified] = "ignored"
                note = "no file %s: the pass ends at %s" % (path, t.name)
                break
            deploy_update = False
        elif rule == "skip":
            if scope.is_empty():
                # info etl.skipped_all, then return Ok(false)
                outcome[t.qualified] = "skipped"
                note = "skipped at %s, and every other file with it" % t.name
                break
            elif scope.find(t.schema, t.name):
                outcome[t.qualified] = "skipped"
                continue
            else:
                deploy_update = False
        elif rule in ("clean", "force"):
            if scope.is_empty():
                deploy_update = True
            else:
                deploy_update = scope.find(t.schema, t.name)
        else:
            deploy_update = False

        if path not in present:
            # File::open(...)? - SGE-E412, and the migration fails here
            outcome[t.qualified] = "FAIL"
            note = "SGE-E412 cannot read the file %s" % path
            break

        if t.data_file.rsplit("/", 1)[-1] in history:
            outcome[t.qualified] = "unchanged"
            continue

        collected.append((t, deploy_update))

    if note != "ok":
        for t, _u in collected:
            outcome[t.qualified] = "dropped"
        return outcome, note

    collected.sort(key=lambda c: order_key(c[0].data_file, c[0].fks))
    for t, deploy_update in collected:
        # EtlComposer::new: update = do_force_update && tables.get(schema.table)
        update = deploy_update and scope.holds_qualified(t.qualified)
        if rule == "clean" and update:
            outcome[t.qualified] = "clean"
        elif rule in ("clean", "force") and update:
            outcome[t.qualified] = "force"
        else:
            outcome[t.qualified] = "apply"
    return outcome, note


# What a reader of the article's grid is being told, and nothing finer: the
# file loaded under this rule, the file not loaded, or the migration failed.
def canonical(outcome):
    return outcome if outcome in ("clean", "force", "apply", "FAIL") \
        else "not loaded"


# ------------------------------------------------- Part 1, the article's grid -

RULES = ["clean", "force", "apply", "ignore", "skip"]

# Each layout: the files that exist, the paths that exist as directories, and
# the invocations the article's own column headings give.
LAYOUTS = [
    dict(
        title="Case 1",
        subtitle="the YAML and both CSVs in one directory",
        files=["table_a.csv", "table_b.csv"],
        dirs={"./", ".", "src", "csv"},
        columns=[
            ("--snapshot_data not set",
             dict(snapshot_to=None, source_dir=None, scope=None)),
            ("--snapshot_data=table_a",
             dict(snapshot_to=None, source_dir=None, scope="table_a")),
        ],
    ),
    dict(
        title="Case 2",
        subtitle="the YAML moved to src/, the CSVs left where they were",
        files=["table_a.csv", "table_b.csv"],
        dirs={"./", ".", "src", "csv"},
        columns=[
            ("--source_dir=src --snapshot_data=table_a",
             dict(snapshot_to=None, source_dir="src", scope="table_a")),
            ("--source_dir=src --snapshot_to=.",
             dict(snapshot_to=".", source_dir="src", scope=None)),
        ],
    ),
    dict(
        title="Case 3",
        subtitle="table_a.csv moved to csv/, table_b.csv left where it was",
        files=["csv/table_a.csv", "table_b.csv"],
        dirs={"./", ".", "csv"},
        columns=[
            ("--snapshot_to=data",
             dict(snapshot_to="data", source_dir=None, scope=None)),
            ("--snapshot_to=csv --snapshot_data=table_a",
             dict(snapshot_to="csv", source_dir=None, scope="table_a")),
        ],
    ),
]

# The article's cells, transcribed, in this model's three words. Its words map
# on as: "clean"/"force"/"apply" as written, and "applied" as apply; "migration
# fail" as FAIL; "won't proceed / fail", "ignore", "No any data load" and "No
# attempt to load any data files" all as not loaded.
L = "not loaded"
SAID = [
    [{"clean": ("clean", "clean"), "force": ("force", "force"),
      "apply": ("apply", "apply"), "ignore": ("apply", "apply"),
      "skip": (L, L)},
     {"clean": ("clean", "apply"), "force": ("force", "apply"),
      "apply": ("apply", "apply"), "ignore": ("apply", "apply"),
      "skip": (L, L)}],
    [{"clean": ("FAIL", L), "force": ("FAIL", L), "apply": ("FAIL", L),
      "ignore": (L, L), "skip": (L, L)},
     {"clean": ("clean", "clean"), "force": ("force", "force"),
      "apply": ("apply", "apply"), "ignore": (L, L), "skip": (L, L)}],
    [{"clean": ("FAIL", L), "force": ("FAIL", L), "apply": ("FAIL", L),
      "ignore": (L, L), "skip": (L, L)},
     {"clean": ("clean", "FAIL"), "force": ("force", "FAIL"),
      "apply": ("apply", "FAIL"), "ignore": ("apply", L),
      "skip": (L, L)}],
]

# Why a cell differs, chosen by the first mechanism that reaches it.
WHY = [
    ("the gate of Part 2",
     "clean and force need the schema-qualified name in --snapshot_data"),
    ("skip reads its list the other way round",
     "--etl=skip --snapshot_data=t skips t and APPLIES everything else"),
    ("collected, then dropped",
     "a file that cannot be read fails the pass before anything is loaded"),
    ("the article against itself",
     "with the file found, ignore is apply - as the article's own Case 1 says"),
]


def two_tables():
    return [Tbl("public", "table_a", "table_a.csv"),
            Tbl("public", "table_b", "table_b.csv")]


def reason(rule, said, got, note):
    if rule == "skip":
        return 1
    if rule == "ignore" and canonical(got[0]) == "apply":
        return 3
    if "SGE-E412" in note or "the pass ends" in note:
        return 2
    return 0


def part1():
    print("=" * 78)
    print("Part 1 - three layouts, five rules, two invocations each")
    print("=" * 78)
    print("The grid is the article's, %s section 5." % ARTICLE)
    print("`said` is its cell, transcribed into three words: the file loaded")
    print("under that rule, the file not loaded, or the migration failed.")
    print("`shipped` is the ported decision for the same invocation, in the")
    print("same three words, with the finer outcome in brackets. table_a is")
    print("declared before table_b, because deploy_all reads the list in")
    print("the order the YAML file declares.")
    differ = []
    for li, layout in enumerate(LAYOUTS):
        print()
        print("%s - %s" % (layout["title"], layout["subtitle"]))
        print("  the files that exist: " + "  ".join(layout["files"]))
        for ci, (heading, inv) in enumerate(layout["columns"]):
            data_dir = etl_dir(inv["snapshot_to"], inv["source_dir"],
                               layout["dirs"])
            scope = Scope(inv["scope"])
            print()
            print("  %s" % heading)
            print("  the data directory the four branches give: %s" % data_dir)
            print("  %-7s  %-24s  %s" % ("--etl", "said", "shipped"))
            for rule in RULES:
                outcome, note = deploy_all(two_tables(), rule, scope,
                                           data_dir, layout["files"])
                got = (outcome["public.table_a"], outcome["public.table_b"])
                canon = (canonical(got[0]), canonical(got[1]))
                said = SAID[li][ci][rule]
                same = canon == said
                shown = "%s / %s" % canon
                if canon != got:
                    shown += " [%s/%s]" % got
                print(("  %-7s  %-24s  %-24s %s" % (
                    rule, "%s / %s" % said, shown,
                    "" if same else "<- differs")).rstrip())
                if not same:
                    differ.append((li, heading, rule, said, got, canon, note,
                                   reason(rule, said, got, note)))
            print("  %-7s  %s" % ("", "the pass: " + note))
    print()
    print("-" * 78)
    print("%d of the %d cells differ, on four mechanisms:"
          % (len(differ), len(LAYOUTS) * 2 * len(RULES)))
    for w, (name, line) in enumerate(WHY):
        rows = [d for d in differ if d[7] == w]
        if not rows:
            continue
        print()
        print("  %s - %d cell%s" % (name, len(rows),
                                    "" if len(rows) == 1 else "s"))
        print("  %s" % line)
        for li, heading, rule, said, got, canon, note, _w in rows:
            print("    %s, %s, --etl=%s" % (LAYOUTS[li]["title"], heading, rule))
            print("      said:    %s / %s" % said)
            print("      shipped: %s / %s   (%s)" % (canon[0], canon[1], note))


# ------------------------------------------- Part 2, the gate nobody states --

def part2():
    print()
    print("=" * 78)
    print("Part 2 - a schema-qualified name, or no rule at all")
    print("=" * 78)
    print("deploy_all decides whether a table is in --snapshot_data with")
    print("Etl::find, which accepts a bare name, and logs etl.rule_set when")
    print("it does. EtlComposer::new then ANDs that decision with")
    print("tables.get(\"schema.table\"), which does not accept a bare name.")
    print("So the log line and the generated statement can disagree.")
    print()
    print("  %-22s %-12s %-11s %-11s %s" % (
        "--snapshot_data", "find()", "qualified?", "composer", "the statement"))
    for text in [None, "table_a", "public.table_a", "other.table_a"]:
        scope = Scope(text)
        t = Tbl("public", "table_a", "table_a.csv")
        if scope.is_empty():
            found, found_s = True, "empty: all"
        else:
            found = scope.find(t.schema, t.name)
            found_s = "yes" if found else "no"
        qualified = scope.holds_qualified(t.qualified)
        outcome, _note = deploy_all([t], "clean", scope, "./", ["table_a.csv"])
        print("  %-22s %-12s %-11s %-11s %s" % (
            text or "(not set)", found_s, "yes" if qualified else "no",
            "update" if found and qualified else "no update",
            {"clean": "upsert, then DELETE", "force": "upsert",
             "apply": "ON CONFLICT DO NOTHING"}[outcome["public.table_a"]]))
    print()
    print("  Read the first row twice. With no --snapshot_data at all,")
    print("  deploy_all says the rule reaches every table with a data file -")
    print("  and the composer then declines it, because an empty list holds")
    print("  no qualified name either. On its own, --etl=clean emits no")
    print("  DELETE and --etl=force emits no UPDATE.")


# --------------------------------------------- Part 3, the order they load in -

def part3():
    print()
    print("=" * 78)
    print("Part 3 - version, then weight, then name")
    print("=" * 78)

    def show(title, files, expect=None, tail=None):
        got = [f for f, _w in sorted(files, key=lambda p: order_key(*p))]
        print()
        print("  %s" % title)
        for f, w in files:
            _v, text, noisy = parse_version(f)
            print("    %-20s version %-8s weight %d%s" % (
                f, text or "(none)", w,
                "   <- no __ in the name" if noisy else ""))
        print("    loads: %s" % " then ".join(got))
        if expect is not None:
            print("    %s" % ("as expected" if got == expect
                              else "NOT as expected: %s" % " then ".join(expect)))
        if tail:
            for line in tail:
                print("    %s" % line)

    show("the unit test's own list, data_files_load_by_version_then_by_"
         "their_foreign_keys",
         [("D2__a.csv", 0), ("D1__b.csv", 1), ("D1__c.csv", 0), ("D1__a.csv", 0)],
         ["D1__a.csv", "D1__c.csv", "D1__b.csv", "D2__a.csv"])
    show("examples/s2etl - one version, so the foreign key decides",
         [("D1__test.csv", 1), ("D1__test_ref.csv", 0)],
         ["D1__test_ref.csv", "D1__test.csv"])
    show("examples/s3etl - no foreign key, so the version decides",
         [("D2__test.csv", 0), ("D1__test_ref.csv", 0)],
         ["D1__test_ref.csv", "D2__test.csv"])
    show("the same two files with the foreign key left out of the YAML",
         [("D1__test.csv", 0), ("D1__test_ref.csv", 0)],
         ["D1__test.csv", "D1__test_ref.csv"],
         ["the child first, and the insert fails on the constraint: the",
          "weight is counted on the declaration's own columns, so a foreign",
          "key that is only in the database orders nothing"])
    show("examples/s1etl - a name with no version prefix",
         [("test.csv", 0)],
         None,
         ["version 0, and the history row's version column is written empty"])


if __name__ == "__main__":
    part1()
    part2()
    part3()
    print()
