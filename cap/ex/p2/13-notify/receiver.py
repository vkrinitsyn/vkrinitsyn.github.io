#!/usr/bin/env python3
"""A receiver written to the roll's notification contract.

What this is: a self-contained model of the receiving end. No database, no
cluster, no socket, no etcd. It is evidence about the contract's rules, never
about the product's code.

What it consumes: messages hand-written to the shape yt-cluster/sge_worker.md
section 5 publishes, plus history rows hand-written to the `msg` vocabulary of
its section 7. NONE OF IT IS CAPTURED TRAFFIC. The schedule below was chosen
to exercise each rule once, including the two cases a receiver is most likely
to get wrong.

The contract, shipped, sge_worker.md section 5:

  1. Before the app, add the yt:roll row with the version the release needs.
  2. Wait - on the bridge's call, or, with no way to receive one, by asking any
     node for yt_info('E')'s sge row and the history rows.
  3. Then deploy the app. A `failed` message stops the release.

And the properties of the path that bound what a receiver may conclude, all
shipped - etcd/queue.md lines 73 and 85, etcd/bridge.md line 109:

  * delivery is AT LEAST ONCE, so drop duplicates by version and outcome;
  * the queue is MEMORY ONLY, so keep a timeout of your own;
  * the rows, not the message, are the record.

The clock is a logical tick, printed as t<n>. It is NOT seconds, and nothing
here measures anything: what a roll costs is published nowhere.
"""

W = 78


# ---------------------------------------------------------------------------
# The input. Hand-written, to the shapes the document gives.
# ---------------------------------------------------------------------------

# The rolls this CI wrote a yt:roll row for, and the tick it wrote each at.
WAITING = [
    ("app", "1.4", 0, "release A"),
    ("app", "1.5", 0, "release B"),
    ("app", "1.6", 0, "release C"),
    ("app", "1.7", 0, "release D"),
]

# The messages that arrive, in arrival order. Shape: sge_worker.md section 5.
# `commit` holds what the roll deployed - a whole commit, or an archive's tag,
# zip:<name>@<12 hex md5>. Every value is a placeholder, not a capture.
STREAM = [
    (1, {"db": "app", "version": "1.4", "commit": "<commit of 1.4>",
         "outcome": "finished", "nodes": []}),
    # at least once: the same message again, which a bridge may do at any time
    (2, {"db": "app", "version": "1.4", "commit": "<commit of 1.4>",
         "outcome": "finished", "nodes": []}),
    # 1.5 halts on one node. Its operator retries it, and it ends well: ONE
    # version, TWO outcomes, and a receiver keyed on the version alone would
    # take the second for a duplicate and never ship anything.
    (3, {"db": "app", "version": "1.5", "commit": "<commit of 1.5>",
         "outcome": "failed",
         "nodes": [{"node": "<uuid of the failed node>", "reason": "<reason>"}]}),
    (6, {"db": "app", "version": "1.5", "commit": "<commit of 1.5>",
         "outcome": "finished", "nodes": []}),
    # the failure's duplicate, redelivered AFTER the success. At least once
    # says nothing about order, and this is the one that bites.
    (7, {"db": "app", "version": "1.5", "commit": "<commit of 1.5>",
         "outcome": "failed",
         "nodes": [{"node": "<uuid of the failed node>", "reason": "<reason>"}]}),
    # another database's roll, on the same queue
    (8, {"db": "logs", "version": "9.9", "commit": "<commit of 9.9>",
         "outcome": "finished", "nodes": []}),
    # 1.6 and 1.7: NO MESSAGE EVER ARRIVES. The queue is memory only, so a
    # dispatcher restart loses whatever it was holding.
]

# The history rows, as the nodes hold them: what a receiver sees when it gives
# up waiting and asks. An operator's row has no target.
ROWS = {
    ("app", "1.6"): "yt:done",
    ("app", "1.7"): "yt:failed halted <node>: <reason>",
}

TIMEOUT = 4          # the receiver's OWN, in ticks, not the cluster's
LAST_TICK = 10


# ---------------------------------------------------------------------------
# The receiver.
# ---------------------------------------------------------------------------

class Receiver:
    def __init__(self):
        self.seen = set()        # (db, version, outcome): the sender's own key
        self.verdict = {}        # (db, version) -> "go" | "stop"
        self.why = {}            # (db, version) -> one line
        self.events = []         # (tick, version, arrived, acted)
        self.dropped = 0
        self.asked = 0

    def mine(self, db, version):
        return (db, version) in [(d, v) for d, v, _, _ in WAITING]

    def note(self, tick, version, arrived, acted, detail=None):
        self.events.append((tick, version, arrived, acted, detail))

    def on_message(self, tick, m):
        db, v, outcome = m["db"], m["version"], m["outcome"]
        if not self.mine(db, v):
            self.note(tick, v, "message: " + outcome, "not a roll this CI waits on")
            return
        key = (db, v, outcome)
        if key in self.seen:
            self.dropped += 1
            self.note(tick, v, "message: " + outcome + " (again)",
                      "dropped; verdict stays " + self.verdict[(db, v)])
            return
        self.seen.add(key)
        if outcome == "failed":
            nodes = ", ".join(n["node"] for n in m["nodes"]) or "-"
            self.verdict[(db, v)] = "stop"
            self.why[(db, v)] = "failed on " + nodes
            self.note(tick, v, "message: failed", "STOP this release")
        else:
            self.verdict[(db, v)] = "go"
            self.why[(db, v)] = "finished, by its message"
            self.note(tick, v, "message: finished", "deploy the app")

    def on_timeout(self, tick, db, v):
        self.asked += 1
        row = ROWS.get((db, v))
        if row is None:
            self.verdict[(db, v)] = "stop"
            self.why[(db, v)] = "no message, and no row either"
            self.note(tick, v, "timed out, asked the rows", "STOP this release",
                      "rows: (none)")
        elif row == "yt:done":
            self.verdict[(db, v)] = "go"
            self.why[(db, v)] = "yt:done, by the rows"
            self.note(tick, v, "timed out, asked the rows", "deploy the app",
                      "rows: " + row)
        else:
            self.verdict[(db, v)] = "stop"
            self.why[(db, v)] = "halted, by the rows"
            self.note(tick, v, "timed out, asked the rows", "STOP this release",
                      "rows: " + row)


def main():
    print("a receiver on the roll's notification contract")
    print("at least once, a memory-only queue, and the rows as the record")
    print("=" * W)
    print("the key the worker puts each message under, and the key this")
    print("receiver drops duplicates by - the same tuple:")
    print("    /q/<queue>/p/<db>-<version>-<outcome>")
    print("    (db, version, outcome)")
    print("this receiver's own timeout: %d ticks after it wrote the yt:roll row"
          % TIMEOUT)
    print("=" * W)

    r = Receiver()
    arriving = {}
    for tick, m in STREAM:
        arriving.setdefault(tick, []).append(m)

    print("%-4s  %-7s  %-27s  %s" % ("tick", "version", "what happened", "what the CI does"))
    print("-" * W)
    for tick in range(1, LAST_TICK + 1):
        before = len(r.events)
        for m in arriving.get(tick, []):
            r.on_message(tick, m)
        for db, v, at, _ in WAITING:
            if (db, v) in r.verdict:
                continue
            if tick - at >= TIMEOUT:
                r.on_timeout(tick, db, v)
        for t, v, arrived, acted, detail in r.events[before:]:
            print("%-4s  %-7s  %-27s  %s" % ("t%d" % t, v, arrived, acted))
            if detail:
                print("%-4s  %-7s  %s" % ("", "", detail))
    print("-" * W)

    print("the verdict on each roll this CI waited on:")
    for db, v, _, name in WAITING:
        print("    %-10s %-4s %-7s %-5s %s"
              % (name, db, v, r.verdict[(db, v)], r.why[(db, v)]))
    print("=" * W)

    offered = len(STREAM)
    mine = sum(1 for _, m in STREAM if r.mine(m["db"], m["version"]))
    print("messages offered %d, on a roll this CI waited on %d, dropped as"
          % (offered, mine))
    print("duplicates %d; rolls decided %d, of them from the rows %d"
          % (r.dropped, len(r.verdict), r.asked))
    print("=" * W)

    checks = [
        ("N1 every roll waited on reached a verdict",
         len(r.verdict) == len(WAITING)),
        ("N2 a duplicate changed no verdict",
         r.dropped > 0 and all("stays" in a for _, _, w, a, _ in r.events
                               if "(again)" in w)),
        ("N3 one version, two outcomes, both acted on",
         ("app", "1.5", "failed") in r.seen
         and ("app", "1.5", "finished") in r.seen),
        ("N4 a stale failure redelivered after a success did not revert it",
         r.verdict[("app", "1.5")] == "go"),
        ("N5 nothing shipped on a message that never came",
         r.why[("app", "1.6")].endswith("by the rows")
         and r.why[("app", "1.7")].endswith("by the rows")),
        ("N6 a halted roll stopped its release",
         r.verdict[("app", "1.7")] == "stop"),
        ("N7 another database's message decided nothing here",
         ("logs", "9.9") not in r.verdict),
    ]
    for name, ok in checks:
        print("%s %s %s" % (name, "." * max(1, 70 - len(name)),
                            "PASS" if ok else "FAIL"))
    print("=" * W)
    print("the two a reader is most likely to get wrong, both on 1.5:")
    print("  * keyed on the version alone, the `finished` after the `failed`")
    print("    looks like a duplicate, and the release never ships.")
    print("  * taking the newest message rather than dropping by key, the")
    print("    stale `failed` of t7 stops a release that had finished.")
    print("and the one the queue forces: the rows settled 2 of the 4 rolls,")
    print("because no message for them was ever delivered at all.")


if __name__ == "__main__":
    main()
