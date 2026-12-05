"""Two master key versions on a timeline: a model, not the store.

A self-contained model of the rotation the chapter describes, with its own
names: four nodes, a store of 120 sealed values, a publication in one
transaction, a re-seal pass in batches, a kill of the leader mid-pass, and the
old version retired last. It runs the same timeline twice: once by the
chapter's rules, once by an "eager" leader that re-seals as soon as it has
published and retires as soon as the pass ends. Nothing here is cryptography:
"sealed under v2" is a label, and "holds v2" means the node opened its wrap.
"""

NODES = ["n1", "n2", "n3", "n4"]
VALUES = 120
BATCH = 50          # the chapter's default batch
OVERLAP = 8         # in ticks of this model; the store's default is seconds
SLOW = "n4"         # its wrap of v2 does not open until the backlog rewrites it
REWRITE_AT = 4      # the tick at which the leader's backlog rewrites that wrap
KILL_AT = 5        # the leader dies during this tick's batch
RK = "the recovery key"


def W(v, who):
    return f"v{v} wrap for {who}"


def C(v):
    return f"v{v} canary"


def parse_wrap(k):
    if " wrap for " not in k:
        return None
    a, b = k.split(" wrap for ")
    return int(a[1:]), b


class Cluster:
    def __init__(self):
        self.rows = {}                      # replicated rows: name -> value
        self.current = 1
        self.leader = "n1"
        self.held = {n: {1} for n in NODES}  # versions each node has opened
        self.confirmed = {n: {1} for n in NODES}
        for n in NODES:
            self.rows[W(1, n)] = "ok"
        self.rows[W(1, RK)] = "ok"
        self.rows[C(1)] = "ok"
        for i in range(1, VALUES + 1):
            self.rows[f"value {i:03d}"] = 1   # the version the envelope names
        self.published_at = None
        self.retired = False
        self.reads = 0
        self.failed = 0
        self.log = []

    # one cluster transaction: every row, or none
    def commit(self, changes, deletes=()):
        for k, v in changes.items():
            self.rows[k] = v
        for k in deletes:
            self.rows.pop(k, None)

    def publish(self, t):
        v = self.current + 1
        tx = {W(v, n): ("missing" if n == SLOW else "ok") for n in NODES}
        tx[W(v, RK)] = "ok"
        tx[C(v)] = "ok"
        tx["the version number"] = v
        self.commit(tx)
        self.current = v
        self.published_at = t
        return sorted(tx)

    def apply(self):
        # every node opens every wrap addressed to it that opens
        for n in NODES:
            for k, s in self.rows.items():
                w = parse_wrap(k)
                if w and w[1] == n and s == "ok":
                    self.held[n].add(w[0])
            self.confirmed[n] = set(self.held[n])     # reported in its pings
            for k in list(self.held[n]):
                if C(k) not in self.rows:
                    self.held[n].discard(k)           # dropped on apply

    def old(self):
        return [k for k, v in self.rows.items() if k.startswith("value ") and v < self.current]

    def reseal_batch(self, killed=False):
        todo = sorted(self.old())[:BATCH]
        if killed:
            return 0                                  # the batch never committed
        self.commit({k: self.current for k in todo})
        return len(todo)

    def retire(self, v):
        dels = [k for k in self.rows if (w := parse_wrap(k)) and w[0] == v and w[1] != RK]
        dels.append(C(v))
        self.commit({}, dels)
        self.retired = True
        return sorted(dels)

    def read_round(self, t):
        for j, n in enumerate(NODES):
            for k in (f"value {(t * 7 + j * 31) % VALUES + 1:03d}", f"value {(t * 13 + j) % VALUES + 1:03d}"):
                if k not in self.rows:
                    continue
                self.reads += 1
                if self.rows[k] not in self.held[n]:
                    self.failed += 1
                    self.log.append(f"t={t:2d} {n} cannot open {k}: v{self.rows[k]} not held")


def run(rules):
    c = Cluster()
    print(f"== {'by the chapter' + chr(39) + 's rules' if rules else 'an eager leader'}")
    pass_started = False
    put_done = False
    for t in range(0, 11):
        notes = []
        if t == 1:
            rows = c.publish(t)
            notes.append(f"publish v2 in one transaction: {len(rows)} rows - 4 node wraps, "
                         f"{', '.join(r for r in rows if not (parse_wrap(r) and parse_wrap(r)[1] in NODES))}")
        if t == REWRITE_AT and c.rows.get(W(2, SLOW)) == "missing":
            c.commit({W(2, SLOW): "ok"})
            notes.append(f"the backlog rewrites {SLOW}'s wrap of v2")
        c.apply()
        if t >= 1 and not pass_started and c.old():
            who = [n for n in NODES if c.current in c.confirmed[n]]
            if rules and len(who) < len(NODES):
                notes.append(f"confirmed v2: {len(who)} of {len(NODES)} - the pass waits")
            else:
                pass_started = True
                notes.append("the pass begins" + ("" if rules else " (nobody asked who holds v2)"))
        if t == 6 and not put_done:
            c.commit({"value 121": c.current})
            put_done = True
            notes.append(f"a put lands, sealed under v{c.current}: the pass skips it")
        if pass_started and c.old():
            killed = rules and t == KILL_AT
            n = c.reseal_batch(killed)
            if killed:
                c.leader = "n2"
                notes.append("the leader dies in its batch: nothing of it committed")
                notes.append(f"n2 leads, finds envelopes older than v{c.current}, resumes the pass")
            else:
                notes.append(f"batch on {c.leader}: {n} re-sealed, {len(c.old())} left")
        c.apply()
        if pass_started and not c.old() and not c.retired:
            due = (t - c.published_at) >= OVERLAP
            if rules and not due:
                notes.append(f"no envelope names v1; the overlap has {OVERLAP - (t - c.published_at)} tick(s) to go")
            else:
                rows = c.retire(1)
                notes.append(f"v1 retired in one transaction, deleting {', '.join(rows)}")
                notes.append(f"{W(1, RK)} kept; every node drops v1 on apply")
                c.apply()
        c.read_round(t)
        held = " ".join(f"{n}:{'+'.join('v' + str(v) for v in sorted(c.held[n])) or 'none'}" for n in NODES)
        print(f"t={t:2d}  holds  {held}")
        for note in notes:
            print(f"            {note}")
    print(f"reads {c.reads}, failed {c.failed}")
    for line in c.log[:4]:
        print("  " + line)
    if len(c.log) > 4:
        print(f"  ... and {len(c.log) - 4} more")
    print()


def no_chain():
    print("== what a box that held v1 and every row can derive")
    for design, extra in (("the chapter's rule", []), ("a chain (v2 sealed under v1)", [("v1", "v2")])):
        sealed = [("v1", "every value"), ("v1", "v1 canary"), ("v1", "CA key of v1"),
                  ("n1", "v2"), ("n2", "v2"), ("n3", "v2"), ("n4", "v2"), ("recovery", "v2"),
                  ("v2", "v2 canary"), ("v2", "CA key of v2")] + extra
        known = {"v1", "every row"}
        grew = True
        while grew:
            grew = False
            for under, inside in sealed:
                if under in known and inside not in known:
                    known.add(inside)
                    grew = True
        print(f"{design:30s} -> derives v2: {'v2' in known}")


if __name__ == "__main__":
    run(rules=True)
    run(rules=False)
    no_chain()
