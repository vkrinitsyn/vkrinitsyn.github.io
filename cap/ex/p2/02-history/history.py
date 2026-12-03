#!/usr/bin/env python3
"""One row per target, type and version - the key, and what follows from it.

A model of sge_history and of the two statements that touch it, written from
the shipped code and from nothing else:

  the lookup, dbm_log.rs StatementLog::persist_into

    select id from <table> where
      (source_type <> 'D' and target = $1 and source_type = $2 and version = $3)
      OR (source_type = 'D' and source = $4)

    a row found: update ... times = times + 1 where id = <id>
    no row:      insert ...                   (times defaults to 1)

  the already-deployed set, dbm_log.rs StatementLog::load_all

    select version from <table>
     where target = $1 and source_type = 'S' and source = 'baseline' for update

    select source_type||version, source, checksum, source_type from <table>
     where target = $1 and ok and coalesce(msg, '') not like 'yt:%'

    keyed source_type||version, except a D row, which is keyed by source

There is no database here and no sge here. What this file can be evidence for
is what that key implies - that the table does not grow with re-deploys, that
a version below the top is not refused, that two labels do not collide, and
that nothing in the table says which database a label was pointed at. What it
cannot be evidence for is that the product's code is these statements; the
citations above are, and the README names the tests that run them.
"""

HISTORY_COLUMNS = [
    "id", "source", "target", "source_type", "version", "checksum",
    "script_tag", "catalog", "executed_on", "executed_by", "created_on",
    "ok", "msg", "took_sec", "times", "size", "scheduled_on",
]


class History:
    """The table, and only the statements the tool issues against it."""

    def __init__(self):
        self.rows = []
        self.next_id = 1
        self.clock = 0

    # -- the baseline row, and the lock taken on it ----------------------
    def prepare(self, target):
        """`sge prepare`: the table's own declaration, and one row about it."""
        self.persist(target, "S", "baseline", "baseline", checksum="")

    def lock(self, target):
        """Rows the lock select matches. No row is no lock, and no error."""
        return [r for r in self.rows if r["target"] == target
                and r["source_type"] == "S" and r["source"] == "baseline"]

    # -- the already-deployed set a run reads back ------------------------
    def applied(self, target):
        out = {}
        for r in self.rows:
            if r["target"] != target or not r["ok"]:
                continue
            if (r["msg"] or "").startswith("yt:"):
                continue
            key = r["source"] if r["source_type"] == "D" else \
                r["source_type"] + r["version"]
            out[key] = (r["source"], r["checksum"])
        return out

    # -- insert or update, by the key ------------------------------------
    def find(self, target, source_type, version, source):
        for r in self.rows:
            if r["source_type"] != "D" and r["target"] == target \
                    and r["source_type"] == source_type \
                    and r["version"] == version:
                return r
            if r["source_type"] == "D" and source_type == "D" \
                    and r["source"] == source:
                return r
        return None

    def persist(self, target, source_type, source, version, checksum="",
                ok=True, msg="", catalog="", took_sec=0, size=0):
        self.clock += 1
        row = self.find(target, source_type, version, source)
        if row is not None:
            # the update's own set list: target, version and created_on are
            # not in it, so an update never moves a row to another label
            row.update(ok=ok, msg=msg, took_sec=took_sec, checksum=checksum,
                       catalog=catalog, source=source, size=size,
                       executed_on=self.clock, times=row["times"] + 1)
            return "update", row
        row = dict.fromkeys(HISTORY_COLUMNS)
        row.update(id=self.next_id, source=source, target=target,
                   source_type=source_type, version=version,
                   checksum=checksum, script_tag="", catalog=catalog,
                   executed_on=self.clock, executed_by="", created_on=self.clock,
                   ok=ok, msg=msg, took_sec=took_sec, times=1, size=size,
                   scheduled_on=None)
        self.next_id += 1
        self.rows.append(row)
        return "insert", row


# ---------------------------------------------------------------------------
# a scripts directory: (type, version, file, bytes)
# ---------------------------------------------------------------------------

def migrate(h, target, scripts, failing=(), catalog=""):
    """One `sge migrate`, in the order a version is applied in.

    Returns the list of (what, type, version, file) the run decided. `what`
    is `ran`, `failed`, `skipped`, `refused`, or - for a schema file, which
    is parsed and compared on every run whatever happens - `compared`, which
    is a run of the S path that found nothing to change and so wrote no row.
    """
    h.lock(target)                       # no row matched is no lock, and no error
    applied = h.applied(target)
    decided = []
    order = {"P": 0, "S": 1, "V": 2, "R": 3, "D": 4}
    by_version = {}
    for s in scripts:
        by_version.setdefault(s[1], []).append(s)
    for version in sorted(by_version, key=semver):
        for source_type, _v, file, body in sorted(
                by_version[version], key=lambda s: order[s[0]]):
            digest = checksum_of(body)
            key = file if source_type == "D" else source_type + version
            seen = applied.get(key)
            if source_type == "S":
                # [shipped] the S path does not consult the checksum: a row is
                # written when something changed, or when the deploy failed
                changed = seen is None or seen[1] != digest
                if changed:
                    h.persist(target, "S", file, version, digest,
                              catalog=catalog, size=len(body))
                    decided.append(("ran", source_type, version, file))
                else:
                    decided.append(("compared", source_type, version, file))
                continue
            if seen is not None and seen[1] == digest:
                decided.append(("skipped", source_type, version, file))
                continue
            if seen is not None and source_type in ("P", "V"):
                decided.append(("refused", source_type, version, file))
                continue
            ok = file not in failing
            h.persist(target, source_type, file, version, digest, ok=ok,
                      msg="" if ok else "psql: ERROR: relation does not exist",
                      catalog=catalog, size=len(body))
            decided.append(("ran" if ok else "failed", source_type, version, file))
    return decided


def semver(v):
    parts = [int(p) for p in v.split(".")] if v != "baseline" else [0]
    while len(parts) < 3:
        parts.append(0)
    return tuple(parts)


def checksum_of(body):
    """Stands in for base64(md5(bytes)). Equal bytes, equal value: that is
    the whole of what the real one is asked. See ex/p2/02-checksum."""
    import hashlib
    import base64
    return base64.b64encode(hashlib.md5(body.encode()).digest()).decode()


# ---------------------------------------------------------------------------
# printing
# ---------------------------------------------------------------------------

W = 74


def banner(title):
    print()
    print("=" * W)
    print(title)
    print("=" * W)
    print()


def show(h, note=(), target=None, source_type=None):
    """The table, or the rows of one target or one type. Filtering is only
    to keep this readable; `rows in all` is always the whole table."""
    for line in note:
        print("  " + line)
    rows = [r for r in h.rows
            if (target is None or r["target"] == target)
            and (source_type is None or r["source_type"] == source_type)]
    if target is not None:
        print("    rows where target = %s:" % ("''" if target == "" else repr(target)))
    if source_type is not None:
        print("    rows where source_type = '%s':" % source_type)
    print("    %-3s %-7s %-4s %-9s %-21s %-3s %s" %
          ("id", "target", "type", "version", "source", "ok", "times"))
    for r in rows:
        print(("    %-3d %-7s %-4s %-9s %-21s %-3s %d" %
              (r["id"], "''" if r["target"] == "" else r["target"],
               r["source_type"], r["version"], r["source"],
               "t" if r["ok"] else "f", r["times"])).rstrip())
    if len(rows) != len(h.rows):
        print("    rows shown: %d, rows in all: %d" % (len(rows), len(h.rows)))
    else:
        print("    rows in all: %d" % len(h.rows))
    print()


RUNS = []


def decisions(decided):
    RUNS.append(decided)
    for what, source_type, version, file in decided:
        print("      %-9s %s %-5s %s" % (what, source_type, version, file))
    print()


V10 = ("V", "1.0", "V1_0__orders.sql", "create table orders(id serial);")
P10 = ("P", "1.0", "P1_0__prepare.sql", "create extension if not exists x;")
S10 = ("S", "1.0", "S1_0__schema.yaml", "database: [one table]")
R10_first = ("R", "1.0", "R1_0__sp.sql", "create or replace function f() v1")
R10_second = ("R", "1.0", "R1_0__sp.sql", "create or replace function f() v2")
V11_broken = ("V", "1.1", "V1_1__index.sql", "create index on nosuchtable(id);")
V11_fixed = ("V", "1.1", "V1_1__index.sql", "create index on orders(id);")
V105 = ("V", "1.0.5", "V1_0_5__backfill.sql", "update orders set id = id;")
D1 = ("D", "1", "D1__orders.csv", "id,name\n1,first\n")

h = History()
h.prepare("")

banner("PART 1 - one row per target, type and version")

print("  Three runs of one directory. The second changes nothing; the third")
print("  edits the repeatable's bytes.")
print()
print("    run 1, four types at version 1.0")
decisions(migrate(h, "", [P10, S10, V10, R10_first]))
show(h)
rows_after_first = len(h.rows)

print("    run 2, the same four files, unchanged")
decisions(migrate(h, "", [P10, S10, V10, R10_first]))
show(h, ["nothing was written. The schema file was parsed and compared, as it",
         "is on every run, and wrote no row because it changed nothing:"])
assert len(h.rows) == rows_after_first, "a re-deploy added a row"
assert all(r["times"] == 1 for r in h.rows), "a re-deploy counted a run"

print("    run 3, the repeatable's bytes changed")
decisions(migrate(h, "", [P10, S10, V10, R10_second]))
show(h, ["one row updated in place, times climbing:"])
rr = [r for r in h.rows if r["source_type"] == "R"]
assert len(rr) == 1 and rr[0]["times"] == 2, "the repeatable did not keep one row"
assert len(h.rows) == rows_after_first, "the table grew on a re-deploy"

banner("PART 2 - a failed row is retried, and updated in place")

print("    run 4, a versioned script at 1.1 that fails")
decisions(migrate(h, "", [V11_broken], failing={"V1_1__index.sql"}))
show(h)
print("    the already-deployed set the next run reads:")
print("      " + ", ".join(sorted(h.applied(""))))
print("    V1.1 is not in it: the query selects on ok.")
print()
assert "V1.1" not in h.applied(""), "a failed script read as deployed"

print("    run 5, the same script, fixed")
decisions(migrate(h, "", [V11_fixed]))
show(h, ["one row for V1.1 still, ok now true and times at 2:"])
v11 = [r for r in h.rows if r["source_type"] == "V" and r["version"] == "1.1"]
assert len(v11) == 1 and v11[0]["ok"] and v11[0]["times"] == 2

banner("PART 3 - a version below the top is found absent, and runs")

print("  1.0 and 1.1 are applied. 1.0.5 arrives between them.")
print()
print("    run 6")
decisions(migrate(h, "", [V105]))
show(h)
print("  The lookup is target, type and version. It holds no maximum, so")
print("  there is nothing for an out-of-order version to be below. The")
print("  behaviour is unconditional: no setting turns it off, and none")
print("  turns it on.")
print()
assert any(r["version"] == "1.0.5" for r in h.rows), "the middle version did not run"

banner("PART 4 - two labels in one table, and one of them wrong")

print("  The same scripts, run again under --db_target=dev. The lookup has")
print("  target in it, so nothing is found and everything runs again.")
print()
h.prepare("dev")
print("    run 7, --db_target=dev")
decisions(migrate(h, "dev", [P10, S10, V10, R10_second], catalog="orders"))
show(h, target="dev")
print("  Two independent sets of rows, and two independent locks: the lock")
print("  select carries target, so these two runs would not have waited for")
print("  one another even against the same database.")
print("      rows the lock matches for target '':    %d" % len(h.lock("")))
print("      rows the lock matches for target 'dev': %d" % len(h.lock("dev")))
print("      rows the lock matches for target 'qa':  %d  <- no row, no lock" %
      len(h.lock("qa")))
print()
assert len(h.lock("qa")) == 0

print("  And the label is a label. There is no column here for the database")
print("  a run connected to - not in the seventeen - which is why run 8 is")
print("  indistinguishable from run 7 repeated. It is the dev label pointed")
print("  at a different database, and this model cannot represent that")
print("  difference for the same reason the real table cannot: nothing in")
print("  the key, and nothing in the row, is the database.")
print()
print("    run 8, --db_target=dev, pointed somewhere else")
decisions(migrate(h, "dev", [P10, S10, V10, R10_second], catalog="orders"))
show(h, ["no row was added and nothing changed, and on the face of it nothing",
         "is amiss. The dev rows describe two databases and name neither:"],
     target="dev")

banner("PART 5 - a D row is keyed by its file name, and by nothing else")

print("  The CSV first, under the empty label.")
print()
print("    run 9, target ''")
decisions(migrate(h, "", [D1]))
show(h, source_type="D")

print("    run 10, the same CSV under target 'dev'")
decisions(migrate(h, "dev", [D1]))
show(h, ["no second row, and the one row still says target '':"],
     source_type="D")
d_rows = [r for r in h.rows if r["source_type"] == "D"]
assert len(d_rows) == 1, "a D file got a row per target"
assert d_rows[0]["target"] == "", "the update moved the row to the other label"
assert d_rows[0]["times"] == 2, "the second run did not update the row"
print("  The D branch of the lookup is `source_type = 'D' and source = $4`,")
print("  with no target in it, and the update does not set target. So the")
print("  dev label has no D row of its own, and never will: the set the dev")
print("  run reads back is filtered by target, so the CSV is absent there")
print("  every time and loaded again every time, while the row it updates")
print("  belongs to the other label.")
print()
print("      the dev run's already-deployed set:")
print("        " + ", ".join(sorted(h.applied("dev"))))
print("      D1__orders.csv in it: %s" % ("D1__orders.csv" in h.applied("dev")))
print()
assert "D1__orders.csv" not in h.applied("dev")

banner("what the table was asked, and what it answered")

print("  migrations run:                   %d" % len(RUNS))
print("  rows written in all:              %d" % len(h.rows))
print("  runs those rows account for:      %d" %
      sum(r["times"] for r in h.rows))
print()
print("  The third number is the second plus every re-run, which is what")
print("  `times` is for. One script keeps one row for the life of a target,")
print("  and the table is a statement of where the target is rather than a")
print("  journal of how it got there. The one thing it is not is a record of")
print("  which database each label was pointed at.")
print()
print("all assertions passed")
