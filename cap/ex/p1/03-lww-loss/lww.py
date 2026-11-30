#!/usr/bin/env python3
"""03-lww-loss/lww.py - a committed write discarded by a clock comparison.

Simulated: a self-contained model, no database. It runs as printed -

    python -I lww.py

- and the output in README.md is the real output of this program. It models the
  two arbitration rules the chapter contrasts; it is evidence about the
  argument, never about the product's code.

The setup is the smallest one that shows the failure:

  * two nodes, A and B, holding copies of one row;
  * two clients write that row 10 ms apart in real time, each acknowledged as a
    success by the node it wrote to;
  * B's clock is some number of milliseconds away from A's, which is ordinary
    for two machines that are both "synchronised".

The demonstration is not that one rule picks the wrong winner. It is that under
last-write-wins the winner is decided by clock error - run the same two writes
with a different skew and a different one survives - and that the loser was told
it had succeeded either way.
"""

GAP_MS = 10.0             # real time between the two writes


def stamps(skew_ms):
    """The two writes, as each node's own clock stamps them."""
    w1 = {"client": 1, "node": "A", "value": "approved",
          "real": 0.0, "stamp": 0.0, "seq": 1}
    w2 = {"client": 2, "node": "B", "value": "rejected",
          "real": GAP_MS, "stamp": GAP_MS + skew_ms, "seq": 2}
    return w1, w2


def lww(w1, w2):
    """Merge by timestamp: the larger stamp wins. No refusal exists in this
    rule - the loser was already acknowledged, and its row is overwritten."""
    return (w2, w1) if w2["stamp"] > w1["stamp"] else (w1, w2)


def commit_order(w1, w2):
    """Merge by the order the cluster assigned: the first commit wins, and the
    second is refused before it is acknowledged."""
    return (w1, w2) if w1["seq"] < w2["seq"] else (w2, w1)


def line(w):
    return ("  client %d on node %s wrote %-9s at real %5.1f ms, stamped %7.1f"
            % (w["client"], w["node"], w["value"], w["real"], w["stamp"]))


def main():
    print("ONE ROW, TWO WRITES, %0.f ms APART" % GAP_MS)
    w1, w2 = stamps(0.0)
    print(line(w1))
    print(line(w2))
    print("\nBoth were acknowledged. The business does not care which of the two")
    print("values ends up in the row - it cares that a write it was promised")
    print("had happened is still there.\n")

    print("RULE 1: last write wins, by timestamp")
    print("-" * 68)
    for skew, label in ((0.0, "clocks agree"),
                        (-30.0, "node B is 30 ms behind"),
                        (+30.0, "node B is 30 ms ahead")):
        a, b = stamps(skew)
        won, lost = lww(a, b)
        print("  %-24s row becomes %-9s  client %d's write is GONE"
              % (label + ":", won["value"], lost["client"]))
    print("\n  Same two writes. Same network. Three different survivors, chosen")
    print("  by how wrong a clock was. Both clients were told they succeeded in")
    print("  every one of those runs, and in every one of them a write that had")
    print("  been acknowledged no longer exists.")

    print("\nRULE 2: the first commit wins, and the loser is refused")
    print("-" * 68)
    for skew, label in ((0.0, "clocks agree"),
                        (-30.0, "node B is 30 ms behind"),
                        (+30.0, "node B is 30 ms ahead")):
        a, b = stamps(skew)
        won, lost = commit_order(a, b)
        print("  %-24s row becomes %-9s  client %d is REFUSED"
              % (label + ":", won["value"], lost["client"]))
    print("\n  The answer does not move, because no clock was consulted. The")
    print("  loser is handed the refusal, the state that is actually there, and")
    print("  the decision now open - which is the half of \"first commit wins\"")
    print("  that production adds (claim 17).")

    print("\nHOW MUCH SKEW IT TAKES")
    print("-" * 68)
    print("  Any amount larger than the gap between the two writes. The gap")
    print("  here is %.0f ms; for two users on one screen it can be 2 ms." % GAP_MS)
    for skew in (0.0, -5.0, -9.9, -10.1, -30.0):
        a, b = stamps(skew)
        print("    skew %6.1f ms -> stamps %6.1f vs %6.1f : %s"
              % (skew, a["stamp"], b["stamp"],
                 "ORDER INVERTED" if b["stamp"] <= a["stamp"]
                 else "order preserved"))
    print("\n  This is why the chapter says a clock is the wrong arbiter: not")
    print("  because clocks are bad, but because the error that decides the")
    print("  outcome is invisible to everyone involved.")


if __name__ == "__main__":
    main()
