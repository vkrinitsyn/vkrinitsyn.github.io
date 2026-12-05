"""Three tables with three contracts, and the one place a record decides.

A model of the argument of chapter 3.18, with its own names, nodes and
ticks. It has no server, no database and no network. Each node has an audit
table and a job table, which are replicated, and an alert table, which is
not. An audit row never changes; a job row's state moves and its history
grows a line per transition; an alert row is set resolved once and stays.
The leader decides an apply is done only from the compaction rows in the
replicated audit table, compared with the members it knows.
"""

NODES = ["n1", "n2", "n3", "n4"]


class Node:
    def __init__(self, name):
        self.name = name
        self.up = True
        self.audit = []      # replicated, append-only
        self.jobs = {}       # replicated, a working table
        self.alerts = []     # node-local


class Cluster:
    def __init__(self):
        self.nodes = {n: Node(n) for n in NODES}
        self.tick = 0

    def live(self):
        return [n for n in self.nodes.values() if n.up]

    def write_audit(self, on, **row):
        row = dict(row, at=f"t{self.tick}", written_on=on)
        for n in self.live():                       # replicated to every live node
            n.audit.append(dict(row))

    def write_job(self, job):
        for n in self.live():
            n.jobs[job["id"]] = {**job, "history": list(job["history"])}

    def file_alert(self, on, source, subject):
        n = self.nodes[on]
        n.alerts.append({"at": f"t{self.tick}", "source": source,
                         "subject": subject, "resolved": None})

    def resolve(self, on, subject):
        for a in self.nodes[on].alerts:
            if a["subject"] == subject and a["resolved"] is None:
                a["resolved"] = f"t{self.tick}"


def move(c, job, state, by):
    c.tick += 1
    job["state"] = state
    job["history"].append(f"t{c.tick} {state} ({by})")
    c.write_job(job)


def leader_reads(c, job_id, members):
    """The leader's read-back: compaction rows for the job, against members."""
    rows = [r for r in c.nodes["n1"].audit
            if r["action"] == "compact" and r["rows"] == job_id]
    spoken = {r["who"]: r["detail"] for r in rows}
    waiting, down, failed = [], [], []
    for m in members:
        if not c.nodes[m].up:
            down.append(m)
        elif m not in spoken:
            waiting.append(m)
        elif spoken[m] != "compacted":
            failed.append(f"{m} ({spoken[m]})")
    return spoken, waiting, down, failed


def report(spoken, waiting, down, failed):
    ok = [m for m, d in spoken.items() if d == "compacted"]
    print(f"   compacted: {', '.join(ok) or '-'}; not yet spoken: "
          f"{', '.join(waiting) or '-'}; down: {', '.join(down) or '-'}; "
          f"could not compact: {', '.join(failed) or '-'}")


def main():
    c = Cluster()
    job_id = "1733312345678901"

    print("== the job table: a person asks by inserting a row; the leader moves it")
    job = {"id": job_id, "kind": "apply", "asked_by": "ann_login",
           "approved_by": None, "state": "requested", "history": ["t0 requested (ann_login)"]}
    c.write_job(job)
    job["approved_by"] = "leader 6c1e"
    move(c, job, "approved", "leader 6c1e")
    move(c, job, "running", "leader 6c1e")
    j = c.nodes["n3"].jobs[job_id]
    print(f"   on n3: one row, state {j['state']}, asked by {j['asked_by']}, approved by {j['approved_by']}")
    for h in j["history"]:
        print(f"     {h}")

    print()
    print("== the audit table: each batch is a row, replicated to every node")
    for first in (1, 501):
        c.tick += 1
        c.write_audit("n1", who="acct-7f3a", via="proxy", action="apply",
                      subject="hr.public.staff.salary",
                      rows=f"500: {first} .. {first + 499}", detail=f"job {job_id}")
    print("   " + "; ".join(f"{n.name} {len(n.audit)} rows" for n in c.live()))

    print()
    print("== the alert table: node-local; three nodes see one divergence, three rows")
    c.tick += 1
    for n in ("n1", "n2", "n3"):
        c.file_alert(n, "recon", "hr.public.staff row 7")
    c.file_alert("n1", "proxy", "hr.public.staff.salary refused")
    print("   " + "; ".join(f"{n.name} {len(n.alerts)} rows" for n in c.live()))
    c.tick += 1
    c.resolve("n2", "hr.public.staff row 7")
    a = c.nodes["n2"].alerts[0]
    print(f"   n2 clears it: resolved {a['resolved']}; rows on n2 still {len(c.nodes['n2'].alerts)}")

    print()
    print("== the end of the apply: every node compacts and writes a row; n4 is down")
    members = list(NODES)
    c.nodes["n4"].up = False
    for n in ("n1", "n2"):
        c.tick += 1
        c.write_audit(n, who=n, via="node", action="compact", rows=job_id,
                      detail="compacted")
    s = leader_reads(c, job_id, members)
    report(*s)
    print(f"   n3 is live and has not spoken: the job stays {job['state']}; the leader asks again")
    c.tick += 1
    c.write_audit("n3", who="n3", via="node", action="compact", rows=job_id,
                  detail="compacted")
    s = leader_reads(c, job_id, members)
    report(*s)
    if not s[1]:
        move(c, job, "done", "leader 6c1e")
    print(f"   every live member has spoken: the job is {job['state']}; "
          f"the report names n4 as down, not waited for")

    print()
    print("== a second apply: a node that could not compact says so in its row")
    job2 = "1733312399000002"
    c.nodes["n4"].up = True
    n4 = c.nodes["n4"]
    n4.audit = [dict(r) for r in c.nodes["n1"].audit]       # replication catches up
    n4.jobs = {k: {**v, "history": list(v["history"])} for k, v in c.nodes["n1"].jobs.items()}
    print(f"   n4 is back and catches up: {len(n4.audit)} audit rows, as n1 has")
    for n, d in (("n1", "compacted"), ("n2", "compacted"), ("n3", "compacted"),
                 ("n4", "not compacted: the table is locked by a long transaction")):
        c.tick += 1
        c.write_audit(n, who=n, via="node", action="compact", rows=job2, detail=d)
    s = leader_reads(c, job2, members)
    report(*s)

    print()
    print("== three tables, three contracts, read on n2")
    n2 = c.nodes["n2"]
    print("   audit: " + ", ".join(f"{n.name} {len(n.audit)}" for n in c.live())
          + " rows - replicated; a row is never changed")
    print(f"   job:   {len(n2.jobs)} row for job {job_id}, state {n2.jobs[job_id]['state']}, "
          f"{len(n2.jobs[job_id]['history'])} history lines")
    print(f"   alert: {len(n2.alerts)} row on n2 alone, resolved {n2.alerts[0]['resolved']}")


if __name__ == "__main__":
    main()
