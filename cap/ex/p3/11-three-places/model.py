"""One decision, three places to enforce it - a model with its own names.

A subject may act on some departments, and holds a level of the name "tier".
One declaration per table says where a row's department and tier are. The
same condition is then enforced three ways: by an application that asks, by
a policy on the table that the database applies to every read, and by a
proxy that rewrites each statement it is sent. No database, no proxy, no
product code: plain Python, deterministic output.
"""

# ---- the declarations and the rows -------------------------------------

# table -> (department path, tier path); a path is a list of hops, each
# (column on this table, next table) and a final column
DECL = {
    "crates": {"dept": ["dept"], "tier": ["tier"]},
    "labels": {"dept": [("crate_id", "crates"), "dept"]},   # no tier of its own
    "bins":   {"dept": [("parent_id", "bins"), "dept"]},    # a tree
}
ROWS = {
    "crates": [
        {"id": 1, "dept": "north", "tier": 1},
        {"id": 2, "dept": "north", "tier": 3},
        {"id": 3, "dept": "south", "tier": 1},
        {"id": 4, "dept": "north", "tier": None},     # no tier: read as 0
    ],
    "labels": [
        {"id": 10, "crate_id": 1},
        {"id": 11, "crate_id": 2},
        {"id": 12, "crate_id": 3},
    ],
    "bins": [{"id": 20, "parent_id": 20, "dept": "north"}],
}
VIEWS = {"crate_list": "crates"}   # a view that reads a covered table

# a subject: the ids per action, the actions held on every department, levels
ANA = {"ids": {"select": {"north"}}, "every": set(), "tier": 2}
REV = {"ids": {"select": set()}, "every": {"select"}, "tier": 2}


# ---- the one decision ------------------------------------------------------

def decide(subject, action, dept, tier):
    """The evaluator's yes or no, with its reason."""
    if subject is None:
        return False, "no subject"
    if subject["tier"] < 1:
        return False, "no tier"
    if (tier or 0) > subject["tier"]:
        return False, f"tier {tier or 0} above {subject['tier']}"
    if action in subject["every"]:
        return True, "every department"
    if dept in subject["ids"].get(action, set()):
        return True, f"department {dept}"
    return False, f"department {dept} not granted"


def end_of_path(table, row, name):
    """Follow a declared path to its last column; None when it reaches nothing."""
    path = DECL[table].get(name)
    if path is None:
        return None, []
    hops = []
    cur_table, cur = table, row
    for step in path[:-1]:
        col, nxt = step
        cur = next((r for r in ROWS[nxt] if r["id"] == cur[col]), None)
        if cur is None:
            return None, hops
        cur_table = nxt
        hops.append(cur_table)
    return cur.get(path[-1]), hops


def condition(subject, action, table, row, depth=0):
    """The one condition, built from the declaration. A hop through another
    covered table needs that table's own row to be readable (a hidden parent
    denies); a tree's path is followed once."""
    dept, hops = end_of_path(table, row, "dept")
    own_tier = row.get("tier") if "tier" in DECL[table] else None
    if subject is None or subject["tier"] < 1 and "tier" in DECL[table]:
        return False
    if "tier" in DECL[table] and (own_tier or 0) > subject["tier"]:
        return False
    if action not in subject["every"] and dept not in subject["ids"].get(action, set()):
        return False
    for hop in hops:
        if hop == table or depth > 0:
            continue                      # a tree: its own path once
        parent = parent_row(table, row)
        if parent is not None and not condition(subject, "select", hop, parent, depth + 1):
            return False
    return True


def parent_row(table, row):
    col, nxt = DECL[table]["dept"][0]
    return next((r for r in ROWS[nxt] if r["id"] == row[col]), None)


def cond_text(table, action):
    """The same condition as SQL-ish text, one part per line, for both places."""
    d = DECL[table]
    dept = f"every('dept','{action}') OR {{end}} IN ids('dept','{action}')"
    first = d["dept"][0]
    if isinstance(first, tuple):
        col, nxt = first
        parts = [f"EXISTS (SELECT 1 FROM {nxt} p WHERE p.id = {table}.{col}",
                 "        AND (" + dept.format(end="p.dept") + "))"]
    else:
        parts = ["(" + dept.format(end=f"{table}.dept") + ")"]
    if "tier" in d:
        parts.append("AND coalesce(tier, 0) <= level('tier')")
    return parts


# ---- place one: the application asks ---------------------------------------

def app_reads(subject, table, asks):
    out = []
    for r in ROWS[table]:
        if not asks:
            out.append(r["id"])
            continue
        ok, _ = decide(subject, "select", r.get("dept"), r.get("tier"))
        if ok:
            out.append(r["id"])
    return out


# ---- place two: policies on the table ----------------------------------------

class PolicyDatabase:
    """Row-level security, enabled and forced: every read of a declared table,
    however it was reached, applies the condition to what the connection was
    entered with. A connection entered with nothing matches no id."""

    def deploy_check(self):
        refused = []
        for t, d in DECL.items():
            first = d["dept"][0]
            if isinstance(first, tuple) and first[1] == t:
                refused.append(t)
        return refused

    def read(self, entered, relation):
        table = VIEWS.get(relation, relation)
        if table in self.deploy_check():
            return "not deployed under this mode"
        return [r["id"] for r in ROWS[table] if condition(entered, "select", table, r)]


# ---- place three: the proxy rewrites what it is sent -------------------------

class RewriteProxy:
    """The database holds no policy; the proxy adds the condition to a
    statement that names a covered table. What the statement does not name
    the proxy does not see. Covering a view is an entry of its own."""

    def __init__(self, covered_views=()):
        self.covered_views = set(covered_views)

    def send(self, subject, relation):
        if relation in DECL:
            return [r["id"] for r in ROWS[relation] if condition(subject, "select", relation, r)]
        if relation in self.covered_views:
            table = VIEWS[relation]
            return [r["id"] for r in ROWS[table] if condition(subject, "select", table, r)]
        table = VIEWS.get(relation, relation)
        return [r["id"] for r in ROWS[table]]   # not named: not seen


def plain_database(relation):
    """A database with no policy, read by a login whose grants allow the table."""
    table = VIEWS.get(relation, relation)
    return [r["id"] for r in ROWS[table]]


# ---- the run -----------------------------------------------------------------

def show(label, value):
    print(f"   {label:<54} {value}")


print("1. one declaration, one condition, written for both SQL-side places")
for t in ("crates", "labels"):
    print(f"   {t}, select:")
    for part in cond_text(t, "select"):
        print(f"     {part}")
    print(f"     as a policy:  ON {t} FOR SELECT USING (<it>)")
    print(f"     as a rewrite: FROM {t} WHERE (<it>) AND (<the client's WHERE>)")
print("   labels: crates' own conditions inside the EXISTS - the database applies")
print("   them to a policy that reads crates; the rewrite writes them in")

print("2. place one: the application asks the evaluator")
ok, why = decide(ANA, "select", "north", 3)
show("ana, select crate 2 (north, tier 3)", f"{ok} - {why}")
ok, why = decide(ANA, "select", "north", 1)
show("ana, select crate 1 (north, tier 1)", f"{ok} - {why}")
show("a call site that asks, reading crates", app_reads(ANA, "crates", True))
show("a call site that forgets to ask", app_reads(ANA, "crates", False))

pol = PolicyDatabase()
prx = RewriteProxy()
print("3. ana's rows, in both SQL-side places")
for rel in ("crates", "labels"):
    show(f"{rel}: policies / rewrite", f"{pol.read(ANA, rel)} / {prx.send(ANA, rel)}")
hid = 11 not in pol.read(ANA, "labels") and 11 not in prx.send(ANA, "labels")
show("label 11, of crate 2 above her tier, hidden in both", hid)
for rel in ("crates", "labels"):
    show(f"rev (select on every department), {rel}", f"{pol.read(REV, rel)} / {prx.send(REV, rel)}")
hid = 11 not in pol.read(REV, "labels") and 11 not in prx.send(REV, "labels")
show("rev: no department asked; label 11 still hidden", hid)

print("4. what each place cannot see")
show("a view over crates - policies", pol.read(ANA, "crate_list"))
show("a view over crates - rewrite, the view not covered", prx.send(ANA, "crate_list"))
show("a view over crates - rewrite, the view covered", RewriteProxy(["crate_list"]).send(ANA, "crate_list"))
show("a tree (bins) - policies", pol.read(ANA, "bins"))
show("a tree (bins) - rewrite", prx.send(ANA, "bins"))

print("5. a login that does not come through the enforcing place")
show("policies: connected, nothing entered", pol.read(None, "crates"))
show("rewrite mode: no policy, the login's grants decide", plain_database("crates"))

print("6. a statement refused inside an open transaction, then one more")
for name, refuser in (("policies", "database"), ("rewrite", "proxy")):
    session_open = refuser == "database"   # the proxy's own refusal ends it
    after = prx.send(ANA, "crates") if session_open else "no session"
    show(f"{name}: refused by the {refuser}; the next one", after)
