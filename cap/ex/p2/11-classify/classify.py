#!/usr/bin/env python3
# 11-classify/classify.py - the two safe categories, the five breaking shapes
# and the sixth case, as a decision procedure over one schema.
#
# Simulated: a self-contained enumeration. No database, no cluster, no network,
# no arguments, standard library only. It models the RULE AS STATED, so it is
# evidence about the rule's own consequences and never about the product's code.
#
# The rule it models, in the three sentences the sources state it in:
#
#   1. Reading. A change is backward compatible when old code runs unchanged
#      against the new schema: a nullable column added, a table, an index or a
#      view added, a type widened, an optional function parameter added.
#      Neither that nor schema-adaptive code deployed first means it is not a
#      roll.                 (yt-cluster/sge_worker.md section 6, sge/README.md)
#   2. Replication. A row carries every column of the node it was written on,
#      and a member never drops a column it does not have, so once a node has a
#      new column a write there fails until every member has it. A write from a
#      node that has not migrated names only shared columns and commits.
#                      (sge_worker.md section 6, decided 2026-10-12, strict)
#   3. Data files. The NULL escaping that lets a CSV tell an absent string from
#      an empty one is applied only to a nullable text column, so a nullability
#      flip changes what an already shipped file means.
#                      (cap/p4old/07 section 1.1, sge/src/dbm_etl.rs)
#
# What the enumeration adds to reading those three sentences: the reading rule
# alone does not decide a roll, because a deploy order and the write rule each
# rule out cases the reading rule calls safe, and they rule out different ones.
#
# Where a source says nothing, this program prints "no source" rather than a
# guess. Those lines are the honest holes in the rule, not defects here.

A, B, N = "yes", "no", "no source"


class Change:
    def __init__(self, tag, stmt, question, old_on_new, new_on_old,
                 data_gate, write_effect, in_snapshot):
        self.tag = tag                  # the label used in every part below
        self.stmt = stmt                # the change, as DDL
        self.question = question        # the question a person has to answer
        self.old_on_new = old_on_new    # does code written before run after?
        self.new_on_old = new_on_old    # does code written after run before?
        self.data_gate = data_gate      # can the statement itself fail on rows?
        self.write_effect = write_effect  # a write from a migrated node, during
        self.in_snapshot = in_snapshot  # is it visible in an sge snapshot?


# One schema throughout, the one before.yaml holds:
#   app.orders (id bigserial primary key, customer_id bigint not null,
#               city varchar(50), region varchar(50), channel varchar(20),
#               total numeric(10,2), note text not null)
#   app.order_total(bigint) returns numeric
#
# Eleven changes over it, one column each where they can have one, so that the
# five breaking shapes can all be in one after.yaml without colliding.
CHANGES = [
    # --- the first list: backward compatible, category (1) ---
    Change("A1", "alter table app.orders add column city_id bigint",
           "none - old code never names a column it does not know",
           True, True, False, "refused (shipped)", True),
    Change("A2", "create table app.cities (id, name)",
           "none",
           True, True, False, N, True),
    Change("A3", "create index orders_customer_ix on app.orders (customer_id)",
           "none",
           True, True, False, "commits (derived)", True),
    Change("A4", "alter table app.orders alter column region type varchar(200)",
           "none for reading - but see part 2 and part 3",
           True, False, False, N, True),
    Change("A5", "create function app.order_total(bigint, boolean default false)",
           "none - the old call still resolves",
           True, True, False, N, False),
    # --- the second list: neither, the five shapes ---
    Change("B1", "alter table app.orders drop column city",
           "does any deployed code still read app.orders.city?",
           False, True, False, "commits (shipped, 1.18.86)", True),
    Change("B2", "alter table app.orders rename column region to region_name",
           "does any deployed code name either spelling of region?",
           False, False, False, "refused (shipped)", True),
    Change("B3", "alter table app.orders alter column channel set not null",
           "does any channel row hold NULL, or any writer omit it?",
           False, True, True, "commits (derived)", True),
    Change("B4", "alter table app.orders alter column total type numeric(8,2)",
           "does any total exceed six digits before the point?",
           False, True, True, N, True),
    Change("B5", "create or replace function app.order_total(bigint, boolean)",
           "does any deployed caller use the old signature?",
           False, False, False, N, False),
    # --- the sixth case: compatible by rule 1, and still wrong ---
    Change("C1", "alter table app.orders alter column note drop not null",
           "has any CSV data file for app.orders already shipped?",
           True, True, False, "commits (derived)", True),
]


def rule_1(c):
    """The reading rule, and nothing else."""
    return "category (1)" if c.old_on_new else "not compatible"


def orders(c):
    """Which deploy orders leave every live pair of schema and code working.

    During the window the pairs that exist at once are, per order:
      db first  : (old schema, old code) and (new schema, old code)
      app first : (old schema, old code) and (old schema, new code)
      together  : all four
    (old, old) and (new, new) work by construction; the other two are the
    change's own two reading answers.
    """
    out = []
    if c.old_on_new:
        out.append("db first")
    if c.new_on_old:
        out.append("app first")
    if c.old_on_new and c.new_on_old:
        out.append("together")
    return out


def head(n, title):
    print()
    print("== part %d - %s" % (n, title))
    print()


print("classify.py - one schema, eleven candidate changes, three rules")
print("app.orders (id, customer_id, city varchar(50), region varchar(50),")
print("            channel varchar(20), total numeric(10,2), note text not null)")
print("app.order_total(bigint) returns numeric")

head(1, "rule 1 alone: is old code still right? and the question behind it")
print("%-4s %-18s %s" % ("", "rule 1", "the question a person has to answer"))
for c in CHANGES:
    print("%-4s %-18s %s" % (c.tag, rule_1(c), c.question))
print()
print("%d of %d are category (1) by rule 1." %
      (sum(1 for c in CHANGES if c.old_on_new), len(CHANGES)))
print("The five that are not are exactly B1 to B5. No question is asked of a")
print("category (1) change, which is why the list is worth having: it is the")
print("set of changes that need no fact about the application's code.")

head(2, "rule 1 plus a deploy order: which orders survive the window")
print("%-4s %-11s %-11s %-9s %s" %
      ("", "old on new", "new on old", "data gate", "orders that work"))
for c in CHANGES:
    o = orders(c)
    print("%-4s %-11s %-11s %-9s %s" %
          (c.tag, A if c.old_on_new else B, A if c.new_on_old else B,
           A if c.data_gate else B, ", ".join(o) if o else "NONE"))
print()
none = [c.tag for c in CHANGES if not orders(c)]
only_app = [c.tag for c in CHANGES if orders(c) == ["app first"]]
only_db = [c.tag for c in CHANGES if orders(c) == ["db first"]]
gated = [c.tag for c in CHANGES if c.data_gate]
print("No order at all: %s - a rename in place and a signature changed in" %
      ", ".join(none))
print("place. Both halves are wrong at the same moment, and these are the two")
print("the chapter's symmetry is strictly true of.")
print("App first only: %s - which is the contract step of expand and contract,"
      % ", ".join(only_app))
print("reached by deploying the code that stops using the column first.")
print("Db first only: %s - a widening, where the new code's longer value is"
      % ", ".join(only_db))
print("what the old schema refuses. The compatible list has a direction too.")
print("Needs the rows handled before the statement can run at all: %s." %
      ", ".join(gated))

head(3, "rule 2, the cluster's own: a write from a node that has migrated")
print("%-4s %-18s %s" % ("", "rule 1", "a write from a migrated node, mid-roll"))
for c in CHANGES:
    print("%-4s %-18s %s" % (c.tag, rule_1(c), c.write_effect))
print()
safe1 = [c for c in CHANGES if c.old_on_new]
ref = [c.tag for c in safe1 if c.write_effect.startswith("refused")]
unk = [c.tag for c in safe1 if c.write_effect == N]
print("Of the %d changes rule 1 calls safe, %s has its writes refused for the"
      % (len(safe1), ", ".join(ref)))
print("length of the roll - a nullable column the application never sets. That")
print("is the whole of rule 2: it does not care what the code does.")
print("No source gives the answer for %s, so none is printed." % ", ".join(unk))
print("A write from a node that has NOT migrated commits in every row above,")
print("and reaches the migrated nodes, where the DEFAULT fills. The asymmetry")
print("is the mechanism, not a transient.")

head(4, "what a snapshot diff can see of each")
inv = [c.tag for c in CHANGES if not c.in_snapshot]
for c in CHANGES:
    print("%-4s %-9s %s" % (c.tag, "visible" if c.in_snapshot else "INVISIBLE",
                            c.stmt))
print()
print("Invisible to any diff of two snapshots: %s." % ", ".join(inv))
print("A snapshot holds no function, so the fifth shape - a signature changed")
print("in place - is outside anything a diff can judge, and so is the")
print("compatible function change beside it. One of the five is a person's")
print("business whatever the tool does.")

head(5, "the sixth case: category (1), and the file's meaning moves")
c1 = next(c for c in CHANGES if c.tag == "C1")
print("C1  %s" % c1.stmt)
print("    rule 1: %s   orders that work: %s" %
      (rule_1(c1), ", ".join(orders(c1))))
print("    rule 3: the word NULL in a shipped CSV for app.orders")
print("            before the change loads as the literal word NULL")
print("            after  the change loads as SQL NULL, an absent value")
print("    and a file whose checksum has not changed is never loaded again, so")
print("    two nodes that loaded it either side of the flip keep different")
print("    values and no later run reconciles them.")
print()
print("C1 passes rule 1, passes every deploy order, and passes rule 2. Three")
print("rules say yes and the data is still wrong. That is the limit of")
print("classifying a change by its schema.")

head(6, "self-check")
ok = True


def check(cond, what):
    global ok
    ok = ok and cond
    print("  %-4s %s" % ("ok" if cond else "FAIL", what))


check([c.tag for c in CHANGES if not c.old_on_new] ==
      ["B1", "B2", "B3", "B4", "B5"],
      "rule 1 picks out exactly the five named shapes")
check(none == ["B2", "B5"],
      "a rename and a signature change are the shapes no order rescues")
check(inv == ["A5", "B5"], "a snapshot sees neither function change")
check(orders(c1) == ["db first", "app first", "together"],
      "the sixth case is rescued by every order and still wrong")
check(any(c.old_on_new and c.write_effect.startswith("refused") for c in CHANGES),
      "rule 2 refuses a write for a change rule 1 calls safe")
print()
print("all checks passed" if ok else "A CHECK FAILED - read it before the table")
