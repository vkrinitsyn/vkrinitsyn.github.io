#!/usr/bin/env python3
"""17-the-fourth-row/cost.py - the number the chapter declines to give.

Class: Simulated. No database, no cluster, no network. Every input is a
figure published in this book, cited beside it. It ran on the authoring
machine and its output is in README.md.

The chapter's fourth row, and the sentence after it:

    sign in, and touch accounts.last_seen | sessions, accounts | nodes 1,
    sequential consistency on - the session row has just become an
    expensive write

    The fourth row is the one to put on a wall.

And then, honestly, the chapter declines to price it:

    what that costs is not measured anywhere in this book: the party
    becomes one peer instead of none, so it buys a fan-out, a prepare and a
    commit with a single node. Chapter 14's stage table is what those three
    cost at a majority; with one peer they are smaller, and how much
    smaller is an inference rather than a number.

So this is that inference, done out loud, with its bounds. It is not a
measurement and it does not become one by being arithmetic: what it
produces is a BRACKET and a ratio, and the ratio is what goes on the wall.
"""

# ---------------------------------------------------------------------------
# Inputs.
# ---------------------------------------------------------------------------

# Chapter 01, headline round, leader local, write-only pgbench, c=1.
MEASURED_ZERO = 2.577       # nodes=0, end to end
MEASURED_HALF = 18.257      # nodes=half, end to end
TPS_ZERO = 388.0

# Chapter 14's stage table, per write statement on the origin, local leader.
# nodes=half column:
H_CHECKIN = 0.27
H_SETDATA = 0.04
H_FANOUT = 2.95
H_PREPARE = 3.62            # per transaction
H_COMPLETE = 4.10           # per transaction

# nodes=0 column, for reference:
Z_SAVE_TOTAL = 0.16
Z_PREPARE = 0.00
Z_COMPLETE = 0.09

# The party stages - the ones whose cost depends on how many peers are in
# the party, which is the whole question here.
HALF_PARTY = H_FANOUT + H_PREPARE + H_COMPLETE

# Two models for what happens when the party shrinks from a majority to one
# peer. Nothing in the book settles which is right, so both are carried.
#
#   parallel   the stages are one hop deep and the peers are addressed at
#              once, so one peer costs what several do
#   per_peer   the cost is proportional to the number of peers, so one peer
#              costs half of two
MODELS = {
    "party addressed in parallel - one peer costs what a majority costs": 1.0,
    "cost proportional to peers - one peer costs half of two": 0.5,
}


def line(ch="-", n=74):
    print(ch * n)


def main():
    print()
    line("=")
    print("PART 1 - where `nodes` count 1 sits, and why nobody knows")
    line("=")
    print()
    print("On the three-node lab these figures come from, `nodes` count 1")
    print("and `half` may be the same party. `half` is 'a majority of the")
    print("cluster's followers': with two followers that reads as two, and")
    print("`all`'s floor is 'a majority of the node set', which reads as the")
    print("origin plus one. The two sentences do not have to agree and on")
    print("three nodes they do not, so count 1 is somewhere in here:")
    print()
    print("    %-44s %8.3f ms" % ("nodes=0, measured", MEASURED_ZERO))
    print("    %-44s %8s" % ("nodes count 1", "?"))
    print("    %-44s %8.3f ms" % ("nodes=half, measured", MEASURED_HALF))
    print()
    print("The stage table is what narrows it. At `half` with a local")
    print("leader, the stages whose cost depends on the party are:")
    print()
    print("    %-30s %8.2f ms  per statement" % ("fan-out", H_FANOUT))
    print("    %-30s %8.2f ms  per transaction" % ("prepare", H_PREPARE))
    print("    %-30s %8.2f ms  per transaction" % ("complete", H_COMPLETE))
    print("    %-30s %8.2f ms" % ("", HALF_PARTY))
    print()
    print("and the stages that do NOT depend on the party - checkin at")
    print("%.2f ms and set_data at %.2f - are the leader's business, which"
          % (H_CHECKIN, H_SETDATA))
    print("chapter 18 is about and this file holds fixed.")
    print()

    brackets = {}
    for name, scale in MODELS.items():
        party_1 = HALF_PARTY * scale
        total_1 = MEASURED_HALF - HALF_PARTY + party_1
        brackets[name] = (party_1, total_1)

    print("  %-62s %9s" % ("model", "count 1"))
    for name, (party_1, total_1) in brackets.items():
        print("  %-62s %6.3f ms" % (name[:62], total_1))
    print()
    lo = min(t for _, t in brackets.values())
    hi = max(t for _, t in brackets.values())
    print("  So: `nodes` count 1 is between %.3f and %.3f ms on this lab,"
          % (lo, hi))
    print("  which is a bracket and not a number. The chapter said as much;")
    print("  this is the bracket it implies.")
    print()

    line("=")
    print("PART 2 - the fourth row, priced in both models")
    line("=")
    print()
    print("A sign-in writes one row to `sessions`, at `nodes=0`.")
    print("A sign-in that also stamps `accounts.last_seen` writes two rows,")
    print("and the transaction runs at the stronger level - `accounts`'s.")
    print()
    print("  %-46s %9s %9s" % ("", "one stmt", "two stmts"))
    print("  %-46s %9.3f %9s"
          % ("sessions alone, nodes=0, measured", MEASURED_ZERO, "-"))
    print()
    for name, (party_1, total_1) in brackets.items():
        scale = MODELS[name]
        extra_stmt = H_CHECKIN + H_SETDATA + H_FANOUT * scale
        stamped = total_1 + extra_stmt
        print("  %s" % name)
        print("    %-44s %9.3f %9.3f"
              % ("sign-in at nodes count 1", total_1, stamped))
        print("    %-44s %9s %9.2fx"
              % ("against the unstamped sign-in", "", stamped / MEASURED_ZERO))
        print()

    stamped_lo = min(t + H_CHECKIN + H_SETDATA + H_FANOUT * MODELS[n]
                     for n, (_, t) in brackets.items())
    stamped_hi = max(t + H_CHECKIN + H_SETDATA + H_FANOUT * MODELS[n]
                     for n, (_, t) in brackets.items())

    print("  THE NUMBER FOR THE WALL:")
    print()
    print("    stamping one last-seen column makes a sign-in cost between")
    print("    %.1f and %.1f ms instead of %.3f - a factor of %.1f to %.1f."
          % (stamped_lo, stamped_hi, MEASURED_ZERO,
             stamped_lo / MEASURED_ZERO, stamped_hi / MEASURED_ZERO))
    print()

    line("=")
    print("PART 3 - the same thing as throughput, which is how it is noticed")
    line("=")
    print()
    print("Latency is what the arithmetic produces and throughput is what")
    print("an operator sees. At c=1, one connection's rate is 1000/latency:")
    print()
    print("    %-44s %9s %9s" % ("", "ms", "tps"))
    print("    %-44s %9.3f %9.1f"
          % ("sign-in, sessions alone", MEASURED_ZERO, 1000.0 / MEASURED_ZERO))
    print("    %-44s %9.1f %9.1f"
          % ("sign-in, stamped, cheaper model", stamped_lo,
             1000.0 / stamped_lo))
    print("    %-44s %9.1f %9.1f"
          % ("sign-in, stamped, dearer model", stamped_hi,
             1000.0 / stamped_hi))
    print()
    print("    the measured nodes=0 figure for reference  %.1f tps" % TPS_ZERO)
    print()
    print("  1000 / %.3f = %.2f against a measured %.1f tps, which is a free"
          % (MEASURED_ZERO, 1000.0 / MEASURED_ZERO, TPS_ZERO))
    print("  cross-check on the inputs: at c=1 the two published columns are")
    print("  reciprocals of each other to three figures, so they came from")
    print("  one run and not from two.")
    print()
    print("  A sign-in path that served %.0f sign-ins per second per" % TPS_ZERO)
    print("  connection serves %.0f to %.0f after one column is added to the"
          % (1000.0 / stamped_hi, 1000.0 / stamped_lo))
    print("  transaction. Nothing about the session row changed. Nothing")
    print("  about its configuration changed. The chapter's fix is the only")
    print("  one available: stop writing the two tables in one transaction.")
    print()

    line("=")
    print("PART 4 - what this is not")
    line("=")
    print()
    print("The stage table is per write statement ON THE ORIGIN, and it does")
    print("not sum to chapter 01's end-to-end figures. At the local leader,")
    print("one statement's stages come to %.2f ms against a measured %.3f -"
          % (H_CHECKIN + H_SETDATA + H_FANOUT + H_PREPARE + H_COMPLETE,
             MEASURED_HALF))
    print("which would need about three write statements in that pgbench")
    print("transaction to reconcile, and how many it had is not published.")
    print("ex/p1/14-statements-not-transactions found the same sums agreeing")
    print("to 2.4%% for the remote-leader two-statement case, so the stage")
    print("table is sound; it is the statement count behind 18.257 that is")
    print("unknown.")
    print()
    print("This file therefore works in DIFFERENCES from a measured point,")
    print("not in sums: it takes the measured %.3f ms, removes the party"
          % MEASURED_HALF)
    print("stages, and puts back a smaller party. That is the narrowest")
    print("arithmetic that answers the question, and it still rests on")
    print("whether the party stages scale with the number of peers, which")
    print("is why both answers are printed instead of one.")
    print()
    print("What survives all of it: the ratio. The cheaper model, the dearer")
    print("model, and anything between them put the stamped sign-in at")
    print("%.0f times the cost of the plain one or more. The fourth row does"
          % (stamped_lo / MEASURED_ZERO))
    print("not need the bracket to be narrowed to be worth a wall.")
    print()

    assert lo < hi, "the two models must bracket, not coincide"
    assert MEASURED_ZERO < lo, (
        "count 1 cannot be cheaper than nodes=0 - it adds a party")
    assert hi <= MEASURED_HALF + 1e-9, (
        "count 1 cannot be dearer than half - its party is not larger")
    assert stamped_lo / MEASURED_ZERO > 4.0, (
        "if the ratio were small the chapter's wall would not be earned")
    print("all assertions passed")
    print()


if __name__ == "__main__":
    main()
