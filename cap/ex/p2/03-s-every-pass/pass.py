#!/usr/bin/env python3
"""An S file runs on every pass, and the row records the outcome.

A model of the schema half of one migrate and of nothing else, written from
the shipped code:

  the schema deploy, sge/src/lib.rs deploy_all_schemas - no history is read

    if let Some((file, ysv)) = &files.schemas.get(ver) {
        ... deploy every schema's tables, the security declarations, the
            foreign keys, the data load, each setting do_persist when it
            changed something ...
        if !do_persist {
            error!(log, "{}", tr!("lib.rollback"));
            let _ = t.rollback().await;
        } else { ... commit ... }
        if do_persist {
            stl.instance('S', &ver.s, &cfg.get("source_dir"), file)
               .persist(err.clone(), Some(lt), clog_t).await
        }

  the script deploy, sge/src/dbm_log.rs StatementLog::deploy - the history is
  read, and it is what decides

    let key = format!("{}{}", self.source_type, self.version);
    if let Some((_sl_file, checks)) = logs.get(&key) {
        if self.checksum == *checks { return Ok(0); }
        else if self.source_type == 'V' || self.source_type == 'P' { ... }
    };

  the row, sge/src/dbm_log.rs StatementLog::persist_into

    select id from <table> where
      (source_type <> 'D' and target = $1 and source_type = $2 and version = $3)
      OR (source_type = 'D' and source = $4)

    found: update ... checksum = $5, ... executed_on = current_timestamp,
                      times = times + 1 where id = $10
    none:  insert ... (times defaults to 1)

  and the loader's map, sge/src/dbm_files.rs - a schema file's key is its
  parsed version alone

    pub(crate) type SchemaTableMap =
        BTreeMap<FileVersion, (String, OrderedHashMap<Schema>)>;

    impl PartialEq for FileVersion {
        fn eq(&self, other: &Self) -> bool { self.v == other.v }
    }

    semver_parse("")  -> Version::new(0, 0, 0)

There is no database here, no sge and no YAML parser. What this file can be
evidence for is what those four quotations imply together: that a schema file
is applied whatever the history holds, that the row is written only when
something changed, that the checksum it carries is overwritten and never read
back, and that nothing anywhere holds the declaration a pass replaced. What it
cannot be evidence for is that the product's code is this code; the citations
above are, and the README says which of them a test covers.
"""

import hashlib
import base64
import sys


def checksum(text):
    """base64(md5(bytes)), the encoding sge stores for a script's file."""
    return base64.b64encode(hashlib.md5(text.encode("utf-8")).digest()).decode()


# -- the history table, and the two statements that touch it ---------------
class History:
    """sge_history, reduced to the columns this example reads."""

    def __init__(self):
        self.rows = []
        self.next_id = 1
        self.clock = 0

    def persist(self, target, source_type, version, source, digest, ok=True):
        """persist_into: look the key up, update in place or insert."""
        self.clock += 1
        for r in self.rows:
            found = (r["source_type"] != "D" and r["target"] == target
                     and r["source_type"] == source_type
                     and r["version"] == version)
            if found:
                r["checksum"] = digest          # overwritten, not compared
                r["source"] = source
                r["ok"] = ok
                r["times"] += 1
                r["executed_on"] = self.clock
                return ("updated", r["id"])
        self.rows.append({
            "id": self.next_id, "target": target, "source_type": source_type,
            "version": version, "source": source, "checksum": digest,
            "ok": ok, "times": 1,
            "created_on": self.clock, "executed_on": self.clock,
        })
        self.next_id += 1
        return ("inserted", self.rows[-1]["id"])

    def already_deployed(self, target):
        """load_all: source_type||version -> (file, checksum), ok rows only.

        This is what the script half consults. The schema half never calls it.
        """
        return {"{}{}".format(r["source_type"], r["version"]):
                (r["source"], r["checksum"])
                for r in self.rows if r["target"] == target and r["ok"]}

    def show(self, note):
        print("    {}".format(note))
        # crt and exe are created_on and executed_on, as pass numbers
        print("    id type ver   source             ok times checksum"
              "                 crt exe")
        for r in self.rows:
            print("    {:<2} {:<4} {:<5} {:<18} {:<2} {:<5} {:<24} {:<3} {}"
                  .format(r["id"], r["source_type"], r["version"], r["source"],
                          "t" if r["ok"] else "f", r["times"], r["checksum"],
                          r["created_on"], r["executed_on"]))
        print("    rows in all: {}".format(len(self.rows)))


# -- the database, reduced to the columns a declaration names --------------
class Db:
    def __init__(self):
        self.columns = {}        # table -> [column names, in order]

    def apply(self, declared):
        """The append-only diff: a declared column the table lacks is added.

        Returns the columns added, which is what sets do_persist. A column the
        database has and the declaration does not name is left alone, and a
        column both have is no change - which is the whole of what this model
        needs from the generator.
        """
        added = []
        for table, cols in declared.items():
            have = self.columns.setdefault(table, [])
            for c in cols:
                if c not in have:
                    have.append(c)
                    added.append("{}.{}".format(table, c))
        return added

    def show(self):
        for table in sorted(self.columns):
            print("      {:<16} {}".format(table,
                                           ", ".join(self.columns[table])))


# -- the schema half of one migrate ---------------------------------------
def deploy_schema(db, history, target, version, file_name, body, declared):
    """deploy_all_schemas for one S file.

    The history is not a parameter of the decision. It is passed in only to
    be written to, and only if something changed.
    """
    print("      the already-deployed set exists and says: {}"
          .format(sorted(history.already_deployed(target)) or "nothing"))
    print("      the schema path does not look at it.")
    added = db.apply(declared)
    do_persist = len(added) > 0
    if not do_persist:
        print("      nothing changed -> ROLLBACK, and no row is written")
        return added
    print("      changed: {}".format(", ".join(added)))
    what, row_id = history.persist(target, "S", version, file_name,
                                   checksum(body))
    print("      something changed -> COMMIT, and the row is {} (id {})"
          .format(what, row_id))
    return added


# -- the script half, for the contrast ------------------------------------
def deploy_script(history, target, source_type, version, file_name, body):
    """StatementLog::deploy: the history decides whether the body runs."""
    key = "{}{}".format(source_type, version)
    known = history.already_deployed(target).get(key)
    digest = checksum(body)
    if known and known[1] == digest:
        print("      {} {}: the recorded checksum matches - not run again"
              .format(source_type, version))
        return False
    if known and source_type in ("V", "P"):
        print("      {} {}: the file changed since it ran. checksum=false, so"
              " it is passed over".format(source_type, version))
        return False
    print("      {} {}: run".format(source_type, version))
    history.persist(target, source_type, version, file_name, digest)
    return True


# -- the loader's map ------------------------------------------------------
def semver_parse(part):
    """dbm_files.rs semver_parse, for the shapes an S name produces."""
    if part == "":
        return (0, 0, 0)
    nums = [int(n) for n in part.replace("_", ".").split(".")]
    while len(nums) < 3:
        nums.append(0)
    return tuple(nums[:3])


def load_schemas(names):
    """The BTreeMap keyed by FileVersion, which compares the version alone.

    std's insert replaces the value and keeps the key, so the map ends up
    holding the first file's version string beside the last file's content.
    The order is fs::read_dir's and is not specified.
    """
    keys = {}       # parsed version -> the key string first inserted
    value = {}      # parsed version -> the file last inserted
    for name in names:
        part = name[1:name.index("__")]
        v = semver_parse(part)
        if v not in keys:
            keys[v] = part.replace("_", ".")
        value[v] = name
    return [(v, keys[v], value[v]) for v in sorted(keys)]


# -- the report -----------------------------------------------------------
V1 = """database:
  - schema:
    schemaName: app
    tables:
      - table:
          tableName: orders
          columns:
            - column: {name: id, type: serial}
            - column: {name: total, type: numeric(12,2)}
"""

V1_EDITED = V1.replace(
    "            - column: {name: total, type: numeric(12,2)}\n",
    "            - column: {name: total, type: numeric(12,2)}\n"
    "            - column: {name: note, type: text}\n")

DECLARED_1 = {"app.orders": ["id", "total"]}
DECLARED_2 = {"app.orders": ["id", "total", "note"]}


def rule(title):
    print()
    print("=" * 74)
    print(title)
    print("=" * 74)


def main():
    db = Db()
    h = History()
    target = ""

    rule("PART 1 - pass one: the file arrives, and the row records it")
    print()
    print("    source_dir holds one file, S1_0__schema.yaml, version 1.0")
    print("    checksum of its bytes: {}".format(checksum(V1)))
    print()
    print("    pass 1")
    added = deploy_schema(db, h, target, "1.0", "S1_0__schema.yaml", V1,
                          DECLARED_1)
    assert added == ["app.orders.id", "app.orders.total"], added
    print()
    h.show("the history after pass 1:")
    print()
    print("    the table:")
    db.show()

    rule("PART 2 - pass two: the same file, and no row at all")
    print()
    print("    Nothing about the file or the database has changed. The file is")
    print("    parsed again, the catalog is read again, the diff is computed")
    print("    again, and it is empty.")
    print()
    print("    pass 2")
    added = deploy_schema(db, h, target, "1.0", "S1_0__schema.yaml", V1,
                          DECLARED_1)
    assert added == [], added
    print()
    h.show("the history after pass 2 - unchanged, every column of it:")
    assert len(h.rows) == 1 and h.rows[0]["times"] == 1, h.rows
    assert h.rows[0]["executed_on"] == 1, h.rows
    print()
    print("    executed_on still says pass 1. So the row is the last time the")
    print("    file changed the database, and not the last time it was read -")
    print("    and the absence of a row after a pass is no evidence either")
    print("    way, because a pass that found nothing to do writes none.")

    rule("PART 3 - the file edited in place, the number left alone")
    print()
    print("    A column is added to S1_0__schema.yaml. The file name does not")
    print("    change, so neither does the version.")
    print("    checksum of the new bytes: {}".format(checksum(V1_EDITED)))
    print()
    print("    pass 3")
    added = deploy_schema(db, h, target, "1.0", "S1_0__schema.yaml",
                          V1_EDITED, DECLARED_2)
    assert added == ["app.orders.note"], added
    print()
    h.show("the history after pass 3:")
    assert len(h.rows) == 1 and h.rows[0]["times"] == 2, h.rows
    assert h.rows[0]["checksum"] == checksum(V1_EDITED), h.rows
    print()
    print("    One row still. times at 2, executed_on at pass 3, and the")
    print("    checksum is the new file's. The old checksum is gone, and it")
    print("    was never compared with anything while it was there.")
    print()
    print("    Now try to answer, from the table above: what did version 1.0")
    print("    declare before pass 3? The row keeps a path, a version, a")
    print("    digest and an outcome. It does not keep the YAML. Nothing in")
    print("    this model holds the earlier declaration, and nothing in the")
    print("    product does either.")

    rule("PART 4 - the same history, read by the other half of the tool")
    print()
    print("    A V file and an R file at version 1.0, through the script path")
    print("    this time, with the history as pass 3 left it.")
    print()
    v_body = "create index orders_total_idx on app.orders (total);\n"
    r_body = "create or replace view v as select 1;\n"
    print("    first run of each:")
    assert deploy_script(h, target, "V", "1.0", "V1_0__index.sql", v_body)
    assert deploy_script(h, target, "R", "1.0", "R1_0__view.sql", r_body)
    print()
    print("    the same two files again, unchanged:")
    assert not deploy_script(h, target, "V", "1.0", "V1_0__index.sql", v_body)
    assert not deploy_script(h, target, "R", "1.0", "R1_0__view.sql", r_body)
    print()
    print("    the R file's body edited:")
    assert deploy_script(h, target, "R", "1.0", "R1_0__view.sql",
                         r_body + "-- a comment\n")
    print()
    print("    and the S file, for comparison, with nothing changed in it or")
    print("    in the database:")
    added = deploy_schema(db, h, target, "1.0", "S1_0__schema.yaml",
                          V1_EDITED, DECLARED_2)
    assert added == [], added
    print()
    h.show("the history now:")
    print()
    print("    Three rows, three different relationships with the history.")
    print("    The V row gates its file: matched, not run. The R row gates")
    print("    its file too, and a changed body makes it run - which is the")
    print("    rollback-like lever the third article grants a repeatable. The")
    print("    S row gates nothing: its file was applied on every pass above,")
    print("    including the ones that wrote no row, and its checksum has")
    print("    never been read back by anything.")

    rule("PART 5 - two S files whose versions parse equal are one file")
    print()
    print("    A directory with two schema files meant to be different:")
    names = ["S1__first.yaml", "S1_0__second.yaml", "S2__later.yaml"]
    for n in names:
        part = n[1:n.index("__")]
        print("      {:<20} version part {:<5} parses as {}"
              .format(n, repr(part), semver_parse(part)))
    print()
    print("    what the loader's map holds:")
    loaded = load_schemas(names)
    for v, key, file_name in loaded:
        print("      key {:<10} version string {:<6} file {}"
              .format(str(v), key, file_name))
    assert len(loaded) == 2, loaded
    assert loaded[0] == ((1, 0, 0), "1", "S1_0__second.yaml"), loaded[0]
    print()
    print("    Two of the three files are one key. The second read replaces")
    print("    the first, so S1__first.yaml is never deployed and nothing")
    print("    says so - there is no diagnostic for it, and the directory")
    print("    order that decided which one survived is fs::read_dir's.")
    print()
    print("    And the key that survived is the first file's version string,")
    print("    because the map keeps the key it already had and replaces only")
    print("    the value. So the history row would carry '1' while the file")
    print("    deployed is the one named 1_0. That last part is derived from")
    print("    the two types and wants confirming as intended or filing.")

    rule("what every pass did")
    print()
    print("    schema passes:                   4")
    print("    of those, applied the file:      4")
    print("    of those, wrote a row:           2")
    print("    rows for the schema file:        1   (times 2)")
    print("    times the S checksum was read:   0")
    print()
    print("    The file is applied on every pass whatever the history holds.")
    print("    The history records the outcome rather than gating the run.")
    print()
    print("all assertions passed")
    print()


if __name__ == "__main__":
    sys.exit(main())
