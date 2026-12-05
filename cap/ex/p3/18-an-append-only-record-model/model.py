"""An append-only record of who, what and when, written by a proxy.

A model of the argument of chapter 3.18, with its own names. It has no
server, no database and no network. One table with eight columns - an id, a
time, who, through what, the action, the subject, the rows and a detail -
none of which holds a value of the column it names. Grants decide who may try
a statement; two triggers, one per row and one per statement, both calling one
function, refuse an update, a delete and a truncate whatever the grants say.
A proxy that knows the person's account writes the rows; the database sees
only the role the proxy signed in as.
"""

import uuid

COLUMNS = ["id", "at", "who", "via", "action", "subject", "rows", "detail"]


class Refused(Exception):
    pass


class AuditTable:
    """The model's audit table: grants first, then the triggers."""

    def __init__(self):
        self.rows = []
        self.grants = {}                       # role -> set of privileges
        self.row_triggers = {"update", "delete"}
        self.statement_triggers = {"truncate"}
        self.clock = 0

    def grant(self, role, *privs):
        self.grants.setdefault(role, set()).update(privs)

    def _privilege(self, role, op):
        if op not in self.grants.get(role, set()):
            raise Refused(f"permission denied: {role} has no {op.upper()} on the audit table")

    def _append_only(self, op):
        # the one function both triggers call
        raise Refused(f"refused by the append-only trigger: {op.upper()} on the audit table")

    def insert(self, role, **values):
        self._privilege(role, "insert")
        self.clock += 1
        row = {"id": str(uuid.uuid4())[:8], "at": f"t{self.clock}"}
        row.update({c: values.get(c, "") for c in COLUMNS[2:]})
        self.rows.append(row)
        return row

    def select(self, role):
        self._privilege(role, "select")
        return [dict(r) for r in self.rows]

    def update(self, role, where, **values):
        self._privilege(role, "update")
        for r in self.rows:
            if where(r) and "update" in self.row_triggers:
                self._append_only("update")       # the row trigger fires per row
            if where(r):
                r.update(values)

    def delete(self, role, where):
        self._privilege(role, "delete")
        for r in list(self.rows):
            if where(r) and "delete" in self.row_triggers:
                self._append_only("delete")
            if where(r):
                self.rows.remove(r)

    def truncate(self, role):
        self._privilege(role, "truncate")
        if "truncate" in self.statement_triggers:
            self._append_only("truncate")         # no row trigger sees a truncate
        self.rows.clear()


class SealedTable:
    """A table with one sealed column; the model's seal is a stand-in."""

    def __init__(self):
        self.cells = {}

    def put(self, key, sealed):
        self.cells[key] = sealed

    def get(self, key):
        return self.cells[key]


def seal(v):
    return "sealed:" + "".join(chr(ord(c) + 1) for c in str(v))


def unseal(s):
    return "".join(chr(ord(c) - 1) for c in s[len("sealed:"):])


class Proxy:
    """Knows the account behind a session; signs in to the node as a role."""

    LOGIN = "proxy_audit"

    def __init__(self, audit, table, subject):
        self.audit = audit
        self.table = table
        self.subject = subject
        self.log = []
        self.statement_trail = []   # what a trail of statements would keep

    def session(self, account, mode):
        role = "grp_payroll" if mode == "lsr" else "proxy_rls"
        return {"account": account, "mode": mode, "db_role": role}

    def _record(self, **rec):
        self.log.append(" ".join(f"{k}={v}" for k, v in rec.items()))   # log first
        return self.audit.insert(self.LOGIN, via="proxy", **rec)

    def read(self, s, key, allowed=True):
        if not allowed:
            self._record(who=s["account"], action="refuse", subject=self.subject,
                         rows=f"id={key}", detail="level below the column's")
            return None
        value = unseal(self.table.get(key))       # open only in memory
        self._record(who=s["account"], action="decrypt", subject=self.subject,
                     rows=f"id={key}")
        return value

    def write(self, s, key, value):
        self.statement_trail.append(
            f"{s['db_role']}: update staff set salary = {value} where id = {key}")
        self.table.put(key, seal(value))
        self._record(who=s["account"], action="encrypt", subject=self.subject,
                     rows=f"id={key}")

    def batch(self, job, requester, first, last):
        self._record(who=requester, action="apply", subject=self.subject,
                     rows=f"{last - first + 1}: {first} .. {last}", detail=f"job {job}")


def show(rows):
    for r in rows:
        print("   " + "  ".join(f"{c}={r[c]}" for c in COLUMNS[1:] if r[c] != ""))


def main():
    audit = AuditTable()
    audit.grant("proxy_audit", "insert")
    audit.grant("auditor", "select")
    staff = SealedTable()
    subject = "hr.public.staff.salary"
    staff.put(42, seal(91500))
    staff.put(43, seal(88000))
    proxy = Proxy(audit, staff, subject)

    print("== one table, eight columns")
    print("   " + ", ".join(COLUMNS))

    print()
    print("== the proxy writes the rows, naming the account, not the database role")
    ann = proxy.session("acct-7f3a", "lsr")
    bob = proxy.session("acct-19c0", "rls")
    for s in (ann, bob):
        print(f"   {s['account']} in {s['mode']}: the node sees {s['db_role']}")
    v = proxy.read(ann, 42)
    print(f"   acct-7f3a reads id=42: the client gets {v}")
    proxy.write(bob, 43, 90250)
    print("   acct-19c0 writes id=43")
    proxy.read(bob, 42, allowed=False)
    print("   acct-19c0 reads id=42 below the column's level: refused")
    proxy.batch("1733312345678901", "acct-7f3a", 1, 500)
    print("   job 1733312345678901, asked for by acct-7f3a, one batch of 500 rows")
    print("   run under the job's own login, job_runner; the row names the requester")
    show(audit.select("auditor"))

    print()
    print("== no value in any column")
    plain = ["91500", "90250", "88000"]
    cells = [str(r[c]) for r in audit.rows for c in COLUMNS]
    found = [p for p in plain if any(p in c for c in cells)]
    print(f"   values looked for: {', '.join(plain)}; found in the audit table: {len(found)}")
    roles = {"grp_payroll", "proxy_rls", "proxy_audit", "job_runner"}
    named = {r["who"] for r in audit.rows}
    print(f"   who names: {', '.join(sorted(named))}; a database role among them: "
          f"{'yes' if named & roles else 'no'}")
    print("   a trail of statements, for the same write, would keep:")
    for line in proxy.statement_trail:
        print(f"     {line}")

    print()
    print("== append-only: grants decide who may try, the triggers refuse")
    n = len(audit.rows)
    tries = [
        ("auditor", "update", lambda: audit.update("auditor", lambda r: True, who="x")),
        ("probe", "update", lambda: audit.update("probe", lambda r: True, who="x")),
        ("probe", "delete", lambda: audit.delete("probe", lambda r: True)),
        ("probe", "truncate", lambda: audit.truncate("probe")),
    ]
    for role, op, f in tries:
        if role == "probe" and op == "update":
            audit.grant("probe", "select", "update", "delete", "truncate")
            print("   grant select, update, delete, truncate to probe")
        try:
            f()
            print(f"   {role} {op}: done")
        except Refused as e:
            print(f"   {role} {op}: {e}")
    after = audit.select("probe")
    same = after == [dict(r) for r in audit.rows] and len(after) == n
    print(f"   rows before {n}, after {len(after)}; every row unchanged: {'yes' if same else 'no'}")

    print()
    print("== the proxy's log, written before each row")
    for line in proxy.log:
        print(f"   {line}")


if __name__ == "__main__":
    main()
