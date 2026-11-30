#!/usr/bin/env python3
"""16-wal-is-inert/bound.py - a field that does nothing, bounded.

Class: Simulated. No database, no cluster, no network. Every input is a
figure published in this book, cited beside it. It ran on the authoring
machine and its output is in README.md.

The chapter's finding:

    It never worked. In the measured runs the internal push fired zero
    times in every configuration, because the field was not wired to
    anything. Both of the test configurations that read `wal=half` in their
    labels were in fact plain `nodes=0` and `nodes=half` with the setting
    ignored.

That is a counter reading zero, which is direct evidence and the strongest
kind available. This program adds a second, independent line of argument
that needs no counter and no access to the source: ARITHMETIC ON THE
PUBLISHED LATENCIES. A configuration cannot do work for free, and the
labelled figure is below the floor for the work its label describes.

Then it asks the question a null result always has to answer: how large an
effect would the experiment in inert.sh have detected, and therefore what
does its null result bound the hidden cost to?
"""

# ---------------------------------------------------------------------------
# Inputs, all published in chapter 01.
# ---------------------------------------------------------------------------

# The headline round, leader local. Note the LABELS these were measured
# under - that is the whole point.
LABELLED_ZERO = 2.577       # "nodes=0, wal=half, sc=0"
LABELLED_HALF = 18.257      # "nodes=half, wal=half, sc=0"
PG_SYNC_TWO = 4.410         # PostgreSQL sync replication, two standbys

# The round-trip accounting, cluster test 1.
HOP_TRANSPORT = 1.46        # ms per hop, end to end
HOP_WIRE = 0.76             # of which, on the wire
HOP_STACK = 0.70            # of which, this process's async stack
HOP_PROTOBUF = 0.0022       # of which, encoding

# What `wal` claims to do, from the chapter: "write a log on the nodes ahead
# of the commit, use when `cluster_commit` is none".
#
# The cheapest conceivable implementation is one fan-out, one hop deep, to
# the peers in parallel. The next cheapest is a hop per peer, sequentially.
PEERS = 2                   # a three-node cluster


def line(ch="-", n=74):
    print(ch * n)


def main():
    print()
    line("=")
    print("PART 1 - the floor for doing the work the label describes")
    line("=")
    print()
    print("A log written on the peers ahead of the commit has to reach the")
    print("peers. The floor for that is one hop, and this book measured a")
    print("hop:")
    print()
    print("    on the wire                     %6.3f ms" % HOP_WIRE)
    print("    this process's async stack      %6.3f ms" % HOP_STACK)
    print("    protobuf encoding               %6.4f ms" % HOP_PROTOBUF)
    print("    ------------------------------  ----------")
    print("    one hop, end to end             %6.3f ms" % HOP_TRANSPORT)
    print()
    parallel = LABELLED_ZERO + HOP_TRANSPORT
    sequential = LABELLED_ZERO + PEERS * HOP_TRANSPORT
    print("  So a `nodes=0, wal=half` transaction, if the field did")
    print("  anything at all, costs at least:")
    print()
    print("    %-44s %7.3f ms" % ("one fan-out, peers in parallel", parallel))
    print("    %-44s %7.3f ms" % ("one hop per peer, sequentially", sequential))
    print()
    print("    %-44s %7.3f ms" % ("and what was measured under that label",
                                  LABELLED_ZERO))
    print()
    print("  The measured figure is %.3f ms BELOW the cheapest floor."
          % (parallel - LABELLED_ZERO))
    print("  Nothing crossed the network. The label is wrong, and the")
    print("  arithmetic says so without reading a line of source or a")
    print("  single counter.")
    print()

    line("=")
    print("PART 2 - the corroboration that is not from this project")
    line("=")
    print()
    print("PostgreSQL's own synchronous replication does the comparable")
    print("work - the write is on the standbys before the client is")
    print("answered - and it was measured in the same round:")
    print()
    print("    PostgreSQL sync rep, two standbys   %6.3f ms" % PG_SYNC_TWO)
    print("    the floor computed in part 1        %6.3f ms" % parallel)
    print()
    print("  %.3f against %.3f: PostgreSQL's real implementation of this"
          % (PG_SYNC_TWO, parallel))
    print("  work lands just above the floor, which is what a floor should")
    print("  do. A configuration claiming the same work for %.3f ms is"
          % LABELLED_ZERO)
    print("  claiming to beat PostgreSQL's synchronous replication by")
    print("  %.1f%% while also committing locally."
          % ((PG_SYNC_TWO - LABELLED_ZERO) / PG_SYNC_TWO * 100))
    print()
    print("  That is not a performance claim anyone made. It is what the")
    print("  label would mean if the label were true.")
    print()

    line("=")
    print("PART 3 - what inert.sh would detect, and what its null bounds")
    line("=")
    print()
    print("A null result is worth only as much as the experiment's power,")
    print("so: to detect an effect of one hop - %.3f ms - at three" % HOP_TRANSPORT)
    print("standard errors, how many transactions does it take?")
    print()
    print("    %-24s %12s %12s" % ("per-transaction spread",
                                   "n for 3 SE", "at 388 tps"))
    for s in (0.5, 1.0, 2.0, 3.0, 5.0):
        n = (3.0 * s / HOP_TRANSPORT) ** 2
        print("    %-24s %12.1f %12s"
              % ("%.1f ms" % s, n,
                 "%.2f s" % (n / 388.0)
                 if n / 388.0 >= 0.01 else "< 0.01 s"))
    print()
    print("  A thirty-second run at the measured 388 tps is about 11 640")
    print("  transactions. Every row above is satisfied within the first")
    print("  second of it. This is not a delicate experiment: the effect")
    print("  being looked for is 57%% of the baseline.")
    print()
    print("  So the inverse. If inert.sh observes a difference of no more")
    print("  than d between `none` and `none + wal=half`, the hidden push")
    print("  is bounded above by d, and d compares against a hop like this:")
    print()
    print("    %-14s %14s %14s %14s"
          % ("observed d", "vs one hop", "vs the wire", "vs protobuf"))
    for d in (0.05, 0.10, 0.20, 0.50):
        print("    %-14s %13.1f%% %13.1f%% %13.1f%%"
              % ("%.2f ms" % d,
                 d / HOP_TRANSPORT * 100,
                 d / HOP_WIRE * 100,
                 d / HOP_PROTOBUF * 100))
    print()
    print("  Read the last column before the first. A difference of 0.05 ms")
    print("  is still twenty-three times the cost of ENCODING one message,")
    print("  which is where a bound on this kind of claim stops being")
    print("  useful: below a few hundredths of a millisecond the experiment")
    print("  is measuring the scheduler, not the feature. The honest")
    print("  statement a null result supports is 'no network round trip")
    print("  happened', and not 'nothing happened at all'.")
    print()

    line("=")
    print("PART 4 - why this is worse than a missing field")
    line("=")
    print()
    print("The chapter's blunt version: 'A configuration field that is")
    print("accepted, stored, displayed and ignored is worse than a missing")
    print("one: an operator who sets none plus `wal=half` believes they")
    print("have an ordered log on the peers, and they have nothing at all.'")
    print()
    print("What an operator loses by trusting it, concretely. Under `none`")
    print("the peers hold nothing for this table - not late, nothing. The")
    print("stated purpose of `wal` is that a crash leaves the peers able to")
    print("replay rather than empty. So the belief being purchased is:")
    print()
    print("    'if this node dies, the others can reconstruct its writes'")
    print()
    print("and the fact is:")
    print()
    print("    'if this node dies, those writes are gone'")
    print()
    print("No latency measurement reaches that difference, which is why")
    print("inert.sh checks the peers for the ROW as well as timing the")
    print("transaction. The timing says no push happened. The peers say")
    print("what that means.")
    print()

    # The three things that must hold for the argument above to stand.
    assert LABELLED_ZERO < parallel, (
        "the whole arithmetic argument is that the measured figure is below "
        "the floor for one hop")
    assert PG_SYNC_TWO > parallel, (
        "if PostgreSQL's own sync rep were below the computed floor, the "
        "floor would be wrong rather than the label")
    assert HOP_TRANSPORT / LABELLED_ZERO > 0.5, (
        "the effect looked for should be a large fraction of the baseline - "
        "that is what makes the experiment easy")
    print("all assertions passed")
    print()


if __name__ == "__main__":
    main()
