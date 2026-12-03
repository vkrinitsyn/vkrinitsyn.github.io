#!/usr/bin/env python3
# 07-clean - what --etl=clean generates, and what a dry run's plan counts.
#
# A self-contained program: no database, no network, no files written, no
# arguments. It is a port of a dozen functions and one match arm read out of the
# shipped crate:
#
#   sge/src/dbm_etl.rs   unesc_null, is_str_escapable, escp_append,
#                        EtlComposer::{new, build, values_all, values_nopk,
#                        values_inpk, insert_statement_pk,
#                        insert_statement_nopk, build_sequence}, and the clean
#                        branch of EtlComposer::deploy
#   sge/src/dbm_digest.rs   the Step::Keyed arm of take_steps
#
# Being a port, it is evidence about the shape of the argument and never about
# the crate's code. Where the two disagree the crate is right and this file is
# to be corrected against it. To make that checkable rather than asserted, every
# part ends by reproducing the strings two CI tests assert and saying whether it
# matched: the_databases_columns_shape_the_statements in dbm_etl.rs, and
# a_data_files_rows_are_counted_by_key in dbm_digest.rs.

# --------------------------------------------------------------------------
# the composer, ported
# --------------------------------------------------------------------------

NULL, NULL1, NULL2 = "NULL", "\\NULL", "\\\\NULL"
IS_NULL, SETE_NULL = " IS NULL", " = NULL"


def unesc_null(v):
    """None means a SQL NULL. dbm_etl.rs: unesc_null."""
    if v == NULL:
        return None
    if v == NULL1:
        return NULL
    if v == NULL2:
        return NULL1
    return v


def is_str_escapable(t):
    """A substring test on the DECLARED type, and nothing else."""
    t = t.lower()
    return "text" in t or "char" in t


def escp_append(sql, value, with_field):
    if with_field:
        sql.append("=")
    sql.append("'" + value.replace("'", "''") + "'")


class Column:
    def __init__(self, name, type_, pk=False, nullable=True, default=None):
        self.name, self.type, self.pk = name, type_, pk
        self.nullable, self.default = nullable, default


class Composer:
    """EtlComposer. `listed` is etl_cmd.tables.get("schema.table").is_some()."""

    def __init__(self, schema, table, columns, header, rule, listed,
                 do_force_update=True):
        self.schema, self.name = schema, table
        self.table = "{}.{}".format(schema, table)
        self.rule, self.listed = rule, listed
        self.headers = list(header)
        self.pk_defaults = {}
        pks, null_clmn, null_str, str_clmn = set(), set(), set(), set()
        for c in columns:
            if c.pk:
                pks.add(c.name)
                # add_sequence: a serial takes its default from the declaration,
                # anything else from the database's own column default
                if c.name not in self.pk_defaults:
                    if c.type.endswith("serial"):
                        self.pk_defaults[c.name] = "nextval('{}.{}_{}_seq')".format(
                            schema, table, c.name)
                    elif c.default is not None:
                        self.pk_defaults[c.name] = c.default
            if c.nullable:
                null_clmn.add(c.name)
                if is_str_escapable(c.type):
                    null_str.add(c.name)
            if is_str_escapable(c.type):
                str_clmn.add(c.name)
        self.hidx_pks, self.hidx_null_str = set(), set()
        self.hidx_null_clmn, self.hidx_str = set(), set()
        pk_list = []
        for i, cn in enumerate(self.headers):
            if cn in pks:
                self.hidx_pks.add(i)
                pk_list.append(cn)
            if cn in null_clmn:
                self.hidx_null_clmn.add(i)
            if cn in null_str:
                self.hidx_null_str.add(i)
            if cn in str_clmn:
                self.hidx_str.add(i)
        self.columns_lst = ", ".join(self.headers)
        self.columns_pklst = ", ".join(pk_list)
        # the one line the whole gate turns on: the rule's own decision ANDed
        # with a lookup that wants the schema-qualified name
        self.update = do_force_update and listed

    def build(self, record, sql, idx, with_field, is_null):
        if sql:
            sql.append(" AND " if is_null else ", ")
        if with_field:
            sql.append(self.headers[idx])
        if idx in self.hidx_null_str:
            v = unesc_null(record[idx])
            if v is None:
                sql.append(IS_NULL if is_null else
                           (SETE_NULL if with_field else NULL))
            else:
                escp_append(sql, v, with_field)
        elif idx in self.hidx_str:
            escp_append(sql, record[idx], with_field)
        elif idx in self.hidx_null_clmn and record[idx] == "":
            sql.append(IS_NULL if is_null else
                       (SETE_NULL if with_field else NULL))
        else:
            if with_field:
                sql.append("=")
            sql.append(record[idx])

    def joined(self, idxs, with_field, is_null):
        sql = []
        for i in idxs:
            self.build(record=self._r, sql=sql, idx=i, with_field=with_field,
                       is_null=is_null)
        return "".join(sql)

    def _all(self):
        return range(len(self.headers))

    def conditions_all(self, record):
        self._r = record
        return self.joined(self._all(), True, True)

    def values_all(self, record):
        self._r = record
        return self.joined(self._all(), False, False)

    def values_nopk(self, record):
        self._r = record
        return self.joined([i for i in self._all() if i not in self.hidx_pks],
                           True, False)

    def values_inpk(self, record, keep):
        """The keys a clean keeps, accumulated row by row as the file is read."""
        self._r = record
        sql = self.joined(sorted(self.hidx_pks), False, False)
        if len(self.hidx_pks) > 1:
            sql = "(" + sql + ")"
        keep.append(sql)

    def insert_statement_pk(self, record):
        return "INSERT INTO {} ({}) VALUES ({}) ON CONFLICT ({}) DO {} {}".format(
            self.table, self.columns_lst, self.values_all(record),
            self.columns_pklst,
            "UPDATE SET" if self.update else "NOTHING",
            self.values_nopk(record) if self.update else "")

    def insert_statement_nopk(self, record):
        return ("INSERT INTO {} ({}) SELECT {} WHERE "
                "(SELECT COUNT(*) FROM {} WHERE {}) = 0").format(
            self.table, self.columns_lst, self.values_all(record),
            self.table, self.conditions_all(record))

    def build_sequence(self, pk, default):
        if not default.startswith("nextval"):
            return None
        names = default.split("'")
        if len(names) <= 2:
            return None
        seq = names[1] if "." in names[1] else "{}.{}".format(self.schema,
                                                              names[1])
        return "SELECT setval('{}', coalesce(max({}), 0)) + 1 FROM {}".format(
            seq, pk, self.table)

    def deploy(self, rows):
        """EtlComposer::deploy, as far as the statements it would hand over."""
        out, keep, warnings = [], [], []
        clean = self.update if self.rule == "clean" else False
        for r in rows:
            if not self.hidx_pks:
                if clean:
                    warnings.append(
                        "WARN  ETL: --etl=clean is not allowed for table {}:"
                        " it has no primary key".format(self.table))
                out.append(self.insert_statement_nopk(r))
            else:
                if clean:
                    self.values_inpk(r, keep)
                out.append(self.insert_statement_pk(r))
        delete = None
        if keep:
            lb, rb = ("(", ")") if len(self.hidx_pks) > 1 else (" ", " ")
            delete = "DELETE FROM {} WHERE {}{}{} NOT IN ({})".format(
                self.table, lb, self.columns_pklst, rb, ", ".join(keep))
        seqs = [s for s in (self.build_sequence(pk, d)
                            for pk, d in sorted(self.pk_defaults.items()))
                if s]
        return out, delete, seqs, warnings, ", ".join(keep)


# --------------------------------------------------------------------------
# the plan's arithmetic, ported from the Step::Keyed arm of take_steps
# --------------------------------------------------------------------------

def plan_counts(rows, matched, update, deleted, setval, answers):
    """A Change, as take_steps records one: (inserts, updates, deletes,
    uncounted, ddl). `answers` maps a question to a number; a question the
    database was not asked is absent, and absent means an uncounted statement
    rather than a row count of zero. answers["there"] is whether the table is
    in the database - absent means that too was not answered."""
    there = answers.get("there")

    def total(qs):
        n = 0
        for q in qs:
            if q not in answers:
                return None
            n += answers[q]
        return n

    m = total(matched) if there is True else None
    if there is False:
        ins, upd = rows, 0            # a table the database has not: all new
    elif m is not None:
        ins, upd = rows - min(m, rows), (min(m, rows) if update else 0)
    else:
        ins, upd = None, (None if update else 0)
    counts, uncounted, ddl = {"insert": 0, "update": 0, "delete": 0}, [], []
    for name, n in (("insert", ins), ("update", upd)):
        if n is None:
            uncounted.append((name, rows))
        else:
            counts[name] += n
    if deleted and there is not False:
        d = total(deleted) if there is True else None
        if d is None:
            uncounted.append(("delete", 1))
        else:
            counts["delete"] += d
    # the sequences set after the rows: when one loads, as migrate sets them -
    # and an unanswered count is not a zero, so it does not rule them out
    if setval and (ins != 0 or upd != 0):
        ddl.append("sequence setval")
    return (counts["insert"], counts["update"], counts["delete"], uncounted,
            ddl)


# --------------------------------------------------------------------------
# the output
# --------------------------------------------------------------------------

LINE = "=" * 78
RULE = "-" * 78
checks = []


def check(what, got, want):
    ok = got == want
    checks.append((what, ok))
    print("    {}: {}".format(what, "as the test asserts" if ok else "DIFFERS"))
    if not ok:
        print("      got:  {}".format(got))
        print("      want: {}".format(want))


def head(n, title):
    print("\n" + LINE)
    print("Part {} - {}".format(n, title))
    print(LINE)


# the book's own dictionary: dict.rate_card, a single-column key
RATE_CARD = [Column("id", "serial", pk=True, nullable=False),
             Column("band", "varchar(20)"),
             Column("rate", "int"),
             Column("note", "text")]
RATE_ROWS = [["1", "low", "5", ""],
             ["2", "mid", "12", "NULL"],
             ["3", "high", "20", "the top band"]]
RATE_HEAD = ["id", "band", "rate", "note"]

# the same file's second table: no primary key at all
NOTE = [Column("tag", "varchar(20)"), Column("body", "text")]
NOTE_ROWS = [["a", "first"], ["b", ""]]
NOTE_HEAD = ["tag", "body"]


def show(statements, delete, seqs, warnings):
    for w in warnings:
        print("  " + w)
    for s in statements:
        print("  " + s + ";")
    if delete:
        print("  " + delete + ";")
    else:
        print("  (no DELETE generated)")
    for s in seqs:
        print("  " + s + ";")


head(1, "a dictionary with a key, cleaned")
print("""
dict.rate_card: id serial primary key, band varchar(20), rate int, note text.
D1__rate_card.csv carries three rows and the table also holds a fourth, with
id = 9, that an operator added by hand. The rule is clean and the table is
named by its schema-qualified name in --snapshot_data.

The DELETE does not compute what to delete; it computes what to keep, row by
row as the file is read, and deletes the complement. Row 9 is not in the file,
so it is not in the list, so it goes - without appearing anywhere in the SQL.
""".strip())
print()
c = Composer("dict", "rate_card", RATE_CARD, RATE_HEAD, "clean", listed=True)
st, dl, sq, wn, keep = c.deploy(RATE_ROWS)
show(st, dl, sq, wn)
print("""
  Three things in that output are the chapter's claims:

  - note is a nullable text column, so the three spellings in the file mean
    three things: an empty field is the empty string, the word NULL is a SQL
    NULL, and anything else is itself. In the UPDATE SET list a SQL NULL is
    written note = NULL and a value note='...', which is the same branch
    reached twice with with_field set.
  - rate is an int, so its value is appended bare. So is id. The quoting test
    is a substring match for text or char on the declared type.
  - the single-column key is written bare in the NOT IN; a composite key is
    bracketed on both sides. Part 2 is the composite form.
""".rstrip())


head(2, "the composite key, against what CI asserts")
print("""
The product's own unit test builds a composer over app.items with the primary
key (id, code) and a two-row CSV, and asserts the statement text and the key
list. Reproducing both here is how this file is checked: if either line below
says DIFFERS, the port is wrong and nothing else in this directory should be
read until it is fixed.
""".strip())
print()
items = [Column("id", "integer", pk=True, nullable=False,
                default="nextval('items_id_seq'::regclass)"),
         Column("code", "character varying", pk=True, nullable=False),
         Column("name", "character varying", nullable=False),
         Column("note", "text")]
head4 = ["id", "code", "name", "note"]
ic = Composer("app", "items", items, head4, "clean", listed=True)
rows4 = [["1", "A", "O'Brien", ""], ["2", "B", "x", "NULL"]]
st, dl, sq, wn, keep = ic.deploy(rows4)
show(st, dl, sq, wn)
print()
check("the upsert for row 1", st[0],
      "INSERT INTO app.items (id, code, name, note) VALUES (1, 'A', 'O''Brien', '')"
      " ON CONFLICT (id, code) DO UPDATE SET name='O''Brien', note=''")
check("the keys a clean keeps", keep, "(1, 'A'), (2, 'B')")
check("the primary key column list", ic.columns_pklst, "id, code")
check("the sequence set after the rows", sq[0],
      "SELECT setval('app.items_id_seq', coalesce(max(id), 0)) + 1 FROM app.items")


head(3, "the same file's table with no key")
print("""
dict.note has no primary key, and its CSV header therefore carries none. Two
things change, and only one of them is logged.

With no key column in the header each row becomes a guarded insert instead of
an upsert, and the guard is a full-row comparison: "the table does not have this
row" means every column in the file matches, not that a key does. So a row an
operator edited is no longer the file's row, and the insert puts the file's
version back beside it.

And the clean cannot be built at all - there is no key list to accumulate - so
no DELETE is emitted and a warning is logged instead. Note where the warning
sits: inside the loop over the file's rows, so it is logged once per row rather
than once per table.
""".strip())
print()
nc = Composer("dict", "note", NOTE, NOTE_HEAD, "clean", listed=True)
st, dl, sq, wn, keep = nc.deploy(NOTE_ROWS)
show(st, dl, sq, wn)
print("""
  So on this table --etl=clean deletes nothing and inserts what is missing,
  which is the apply rule with a warning. The operator asked for the
  destructive rule and got the mild one, and the only sign of it is a log line.
""".rstrip())


head(4, "the gate: --etl=clean on its own deletes nothing")
print("""
Two lines decide whether the clean branch runs. deploy_all asks Etl::find,
which accepts a bare table name as naming public.<table> and logs etl.rule_set
when it matches. EtlComposer::new then ANDs that with a lookup by
"schema.table", which does not accept a bare name:

    update: do_force_update && etl_cmd.tables.get(&table).is_some(),

and deploy reads `clean = update`. So the log line and the generated SQL can
disagree. The three spellings, with do_force_update true in all three:
""".strip())
print()
for spelling, listed in (("(not set)", False),
                         ("rate_card", False),
                         ("dict.rate_card", True)):
    g = Composer("dict", "rate_card", RATE_CARD, RATE_HEAD, "clean",
                 listed=listed)
    st, dl, sq, wn, keep = g.deploy(RATE_ROWS)
    print("  --snapshot_data={:<16} {:<14} {}".format(
        spelling,
        "DO UPDATE SET" if g.update else "DO NOTHING",
        "one DELETE" if dl else "no DELETE"))
print("""
  The first row is the one worth reading twice. With no --snapshot_data at all,
  deploy_all sets the rule for every table with a data file, because an empty
  list means all of them - and the composer then declines it, because an empty
  list holds no qualified name either. On its own, --etl=clean emits no DELETE.

  That contradicts the tool's own man page, which says --etl picks the rule
  "for the tables --snapshot_data lists or, without it, for all of them", and
  it contradicts the author's article, whose first column gives both tables the
  clean rule. What is tested is only that the conjunction is required: the CI
  test passes do_force_update true AND lists app.items, and asserts update with
  the comment "listed and forced". ex/p2/07-five-rules/ has the same gate over
  all thirty cells of the article's grid.
""".rstrip())


head(5, "what a dry run's plan counts, against what CI asserts")
print("""
A dry run does not skip the clean: the statement is built and handed to
execute(), which stores the text instead of running it. The plan view counts it
too, from the database's answers to its own questions - and where the database
did not answer, it reports the statements as uncounted rather than guessing a
row count. The six cases below are the six the CI test asserts.
""".strip())
print()
ALL_UNCOUNTED = [("insert", 5), ("update", 5), ("delete", 1)]
# Each case carries only what the test asserts about it, because a check
# against something the test is silent on would be a check against this file.
cases = [
    ("a table the database has not yet", True, ["d"], {"there": False},
     {"counts": (5, 0, 0), "ddl": ["sequence setval"]}),
    ("the table there, every question answered", True, ["d"],
     {"there": True, "m1": 1, "m2": 2, "d": 4},
     {"counts": (2, 3, 4), "uncounted": []}),
    ("the same, with a rule that does not update", False, [],
     {"there": True, "m1": 1, "m2": 2, "d": 4}, {"counts": (2, 0, 0)}),
    ("every key already there: nothing loads", False, [],
     {"there": True, "m1": 3, "m2": 2},
     {"counts": (0, 0, 0), "uncounted": [], "ddl": []}),
    ("no answers at all", True, ["d"], {},
     {"uncounted": ALL_UNCOUNTED}),
    ("the table there, the delete's own question not asked", True, ["gone"],
     {"there": True}, {"uncounted": ALL_UNCOUNTED}),
]
for title, upd, dele, answers, asserted in cases:
    ins, up, dl_, un, ddl = plan_counts(5, ["m1", "m2"], upd, dele, True,
                                        answers)
    print("  {}".format(title))
    print("    inserts {}  updates {}  deletes {}  uncounted {}  ddl {}".format(
        ins, up, dl_, un if un else "-", ddl if ddl else "-"))
    if "counts" in asserted:
        check("counts", (ins, up, dl_), asserted["counts"])
    if "uncounted" in asserted:
        check("uncounted", un, asserted["uncounted"])
    if "ddl" in asserted:
        check("ddl", ddl, asserted["ddl"])
    print()

print(RULE)
bad = [w for w, ok in checks if not ok]
print("{} of {} cross-checks against the CI assertions matched.".format(
    len(checks) - len(bad), len(checks)))
if bad:
    print("FAILED: " + ", ".join(bad))
print(RULE)
