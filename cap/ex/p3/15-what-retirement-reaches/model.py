"""What retirement reaches, and what it does not: a model, not the store.

A self-contained model with its own names: four members a, b, c and d of a
store, each with its own key pair, two secrets, and the cluster's rows. It
retires d in one transaction, pauses c, rotates a value, re-approves d, and
says at each step what each member can open, what it has already read, and
whether its peer calls are answered. "Sealed under v2" is a label, not
cryptography; a member opens an envelope when it holds the version the
envelope names.
"""

import copy

MEMBERS = ["a", "b", "c", "d"]
DOORS = {"join request", "enrollment", "anonymous ping"}
RK = "the recovery key"


def R(kind, v, who=None):
    return f"v{v} {kind}" + (f" for {who}" if who else "")


def parse(k):
    parts = k.split(" ", 2)
    if len(parts) < 2 or not parts[0][1:].isdigit() or not k.startswith("v"):
        return None
    kind, _, who = parts[1].partition(" ") if len(parts) == 2 else (parts[1], "", parts[2][4:])
    return kind, int(parts[0][1:]), who or None


def APR(m):
    return f"approval record of {m}"


def PUB(m):
    return f"kept public key of {m}"


def SEC(name):
    return f"secret {name}"


class Store:
    def __init__(self):
        self.current = 1
        self.rows = {}
        for m in MEMBERS:
            self.rows[APR(m)] = f"fp-{m}"
            self.rows[PUB(m)] = f"key-{m}"
            self.rows[R("wrap", 1, m)] = "ok"
            self.rows[R("certificate", 1, m)] = f"key-{m}"
        self.rows[R("wrap", 1, RK)] = "ok"
        self.rows[R("canary", 1)] = "ok"
        self.rows[R("CA", 1)] = "ok"
        self.rows[SEC("db_password")] = (1, "old-db-password")
        self.rows[SEC("api_token")] = (1, "old-api-token")
        self.revoked = set()
        self.paused = set()
        self.rotation_due = False
        self.held = {m: set() for m in MEMBERS}   # versions a member has opened
        self.read = {m: set() for m in MEMBERS}   # plain values it has read, ever
        self.key = {m: f"key-{m}" for m in MEMBERS}
        self.accepted = {}
        self.apply()

    def apply(self):
        for m in MEMBERS:
            if m in self.paused:
                continue
            for k, s in self.rows.items():
                p = parse(k)
                if p and p[0] == "wrap" and p[2] == m and s == "ok":
                    self.held[m].add(p[1])
            for v in list(self.held[m]):
                if R("canary", v) not in self.rows:
                    self.held[m].discard(v)          # a retired version, dropped
            for k, (ver, val) in self.secrets():
                if ver in self.held[m]:
                    self.read[m].add(f"{k}={val}")

    def secrets(self):
        return [(k[7:], v) for k, v in sorted(self.rows.items()) if k.startswith("secret ")]

    def opens(self, m, name):
        ver, val = self.rows[SEC(name)]
        return f"{name}={val}" if ver in self.held[m] else f"{name}: v{ver} not held here"

    def peer_call(self, m, call):
        if call in DOORS:
            return "answered - a door open without a certificate"
        if self.key[m] in self.revoked:
            return "refused - its key is on the revocation list"
        if self.rows.get(R("certificate", self.current, m)) != self.key[m]:
            return "refused - no valid certificate"
        return "answered"

    def retire(self, m):
        deletes = sorted([APR(m), PUB(m)] +
                         [k for k in self.rows if (p := parse(k)) and p[0] in ("wrap", "certificate")
                          and p[2] == m])
        for k in deletes:
            self.rows.pop(k)
        self.revoked.add(self.key[m])
        v = self.current + 1
        tx = {}
        for o in MEMBERS:
            if APR(o) in self.rows:        # every approved member, paused or not
                tx[R("wrap", v, o)] = "ok"
                tx[R("certificate", v, o)] = self.rows[PUB(o)]
        tx.update({R("wrap", v, RK): "ok", R("canary", v): "ok", R("CA", v): "ok",
                   "the version number": v})
        self.rows.update(tx)
        self.current = v
        self.apply()
        return deletes, sorted(tx), v

    def retire_old(self, v):
        for k, (ver, val) in self.secrets():
            self.rows[SEC(k)] = (self.current, val)       # re-sealed
        for k in [k for k in self.rows if (p := parse(k)) and p[1] == v
                  and k != R("wrap", v, RK)]:
            self.rows.pop(k)
        self.apply()


def show(s, title, members=MEMBERS):
    print(f"-- {title}")
    for m in members:
        tag = "(paused)" if m in s.paused else ""
        held = "+".join("v" + str(v) for v in sorted(s.held[m])) or "none"
        print(f"   {m} {tag:8s} holds {held:6s} opens {'; '.join(s.opens(m, k) for k, _ in s.secrets())}")


def main():
    s = Store()
    show(s, "the start: v1, two secrets, four members")

    print("\n== a hand-edited deletion of d's approval record (on a copy)")
    h = copy.deepcopy(s)
    h.rows.pop(APR("d"))
    h.rotation_due = True
    print(f"   version still v{h.current}; d's wrap still there: {R('wrap', 1, 'd') in h.rows}; "
          f"the key view says a rotation is due: {h.rotation_due}")

    print("\n== c paused for maintenance")
    s.paused.add("c")
    print(f"   c's approval record kept: {APR('c') in s.rows}; its versions kept: "
          f"{'+'.join('v' + str(v) for v in sorted(s.held['c']))}")

    print("\n== the retiring command for d, one transaction")
    deletes, writes, v = s.retire("d")
    print(f"   deleted: {', '.join(deletes)}")
    print(f"   written: {', '.join(writes)}")
    print(f"   listed as revoked: {', '.join(sorted(s.revoked))}")
    print("   printed: d can still open every envelope it already has;")
    print("            protecting the older values means changing them")
    s.rows[SEC("report_key")] = (s.current, "new-report-key")
    s.apply()
    show(s, f"after it, with a value put under v{v}")

    print("\n== d's peer calls, with TLS required")
    for call in ("a data call", "join request", "enrollment", "anonymous ping"):
        print(f"   {call:15s} {s.peer_call('d', call)}")
    print("   enrollment leaves d a pending entry, and nothing more until an operator approves")

    print("\n== c resumes")
    s.paused.discard("c")
    s.apply()
    print(f"   c holds v{s.current}, from the wrap written while it was paused: "
          f"{s.current in s.held['c']}; re-armed with no operator")

    print("\n== v1 retired once the pass is done (the timing is the other example's)")
    s.retire_old(1)
    show(s, "after v1 retires, the members", ["a", "b", "c"])
    print(f"   d, retired, has already read: {', '.join(sorted(s.read['d']))}")
    print("   no row the cluster writes or deletes takes that back")

    print("\n== a value's rotation of db_password")
    s.accepted["db_password"] = {"old-db-password", "new-db-password"}
    s.rows[SEC("db_password")] = (s.current, "new-db-password")
    s.apply()
    print(f"   while it rotates the check accepts the old value: {'old-db-password' in s.accepted['db_password']}"
          f", and the new: {'new-db-password' in s.accepted['db_password']}")
    s.accepted["db_password"] = {"new-db-password"}
    print(f"   after the discard, d's copy is accepted: {'old-db-password' in s.accepted['db_password']}")
    print("   api_token was not rotated: d's copy of it is still the value in use")

    print("\n== d approved again, with the key it still has")
    s.rows[APR("d")] = "fp-d"
    s.rows[PUB("d")] = "key-d"
    s.rows[R("wrap", s.current, "d")] = "ok"
    s.rows[R("certificate", s.current, "d")] = "key-d"
    s.revoked.discard("key-d")
    s.apply()
    print(f"   a new approval record; wraps of live versions only: "
          f"{', '.join(k for k in sorted(s.rows) if (p := parse(k)) and p[0] == 'wrap' and p[2] == 'd')}")
    print(f"   its key on the revocation list: {'key-d' in s.revoked}; a data call: {s.peer_call('d', 'a data call')}")
    print(f"   d opens: {'; '.join(s.opens('d', k) for k, _ in s.secrets())}")


if __name__ == "__main__":
    main()
