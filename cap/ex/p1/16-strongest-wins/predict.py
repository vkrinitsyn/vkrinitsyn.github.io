#!/usr/bin/env python3
"""16-strongest-wins/predict.py - what mixing two levels costs, in advance.

Class: Simulated. No database, no cluster, no network. Every input is a
figure published in this book, cited beside it, and the program does
arithmetic on them. It ran on the authoring machine and its output is in
README.md.

The chapter's claim is qualitative:

    Writing one telemetry row inside a ledger transaction does not get
    telemetry's cheap level; it gets the ledger's expensive one, for both
    rows, for that transaction. The cheap table's configuration is not a
    discount that applies statement by statement - it is a ceiling that the
    strongest table in the transaction raises.

A measurement can confirm that. It cannot say whether the number it produced
is the right one, because there is nothing to compare it with. So this
program produces the prediction first, from the book's own price list, and
measure.sh is then checked against it.

Along the way it settles something ex/p1/14-statements-not-transactions
reported as unresolved, which was not the plan when this file was started.
"""

# ---------------------------------------------------------------------------
# Inputs. Every one of these is published in this book.
# ---------------------------------------------------------------------------

# Chapter 14's fit over chapter 24's three points, and the published figure
# it reproduces. This is the solid coefficient: least squares and
# first-to-last slope agree to two decimals, against a published 10.7.
STMT = 10.69            # ms per statement added to a cluster transaction

# Chapter 01's headline round: leader LOCAL, checkin 0.12 ms.
LOCAL_ONE_STMT = 18.257     # nodes=half, one statement
CHEAP = 2.577               # nodes=0, one statement
PG_SYNC = 4.410             # PostgreSQL sync rep to two standbys

# Chapter 01's cluster test 1: leader REMOTE, checkin 2.50 ms per statement.
REMOTE_ONE_STMT = 23.6      # nodes=half, one statement

# The two conditions' checkin cost, per statement (chapter 01).
CHECKIN_LOCAL = 0.12
CHECKIN_REMOTE = 2.50

# Chapter 01's own caveat about comparing the two rounds: "test 3 came in
# 9-15% below test 1 across the board, which its author recorded as a caveat
# rather than a result".
ROUND_OFFSET = (0.09, 0.15)

# Chapter 24's three points, and chapter 14's two fits over them.
POINTS = [(1, 22.70), (2, 39.31), (3, 44.08)]
FIT_LEAST_SQUARES = 13.98   # intercept
FIT_FIRST_TO_LAST = 12.01   # intercept
PUBLISHED_INTERCEPT = 11.0
STAGE_TABLE_FIXED = 8.16    # the two phases, from chapter 14's stage table


def line(ch="-", n=74):
    print(ch * n)


def main():
    print()
    line("=")
    print("PART 1 - the fixed part each condition implies")
    line("=")
    print()
    print("A cluster transaction costs a fixed part plus %.2f ms per" % STMT)
    print("statement. One measured one-statement transaction per condition")
    print("is therefore enough to solve for that condition's fixed part.")
    print()

    fixed_local = LOCAL_ONE_STMT - STMT
    fixed_remote = REMOTE_ONE_STMT - STMT

    print("  %-34s %9s %9s %9s" % ("condition", "measured", "- 1 stmt",
                                   "= fixed"))
    print("  %-34s %9.3f %9.2f %9.3f"
          % ("nodes=half, leader local", LOCAL_ONE_STMT, STMT, fixed_local))
    print("  %-34s %9.3f %9.2f %9.3f"
          % ("nodes=half, leader remote", REMOTE_ONE_STMT, STMT,
             fixed_remote))
    print()
    print("  and the gap between them: %.3f ms" % (fixed_remote - fixed_local))
    print()

    line("=")
    print("PART 2 - which closes chapter 14's open question")
    line("=")
    print()
    print("ex/p1/14-statements-not-transactions reported the per-statement")
    print("slope as solid three ways and the INTERCEPT as irreproducible:")
    print()
    print("    least squares over chapter 24's points   %.2f ms" % FIT_LEAST_SQUARES)
    print("    first-to-last slope over the same points %.2f ms" % FIT_FIRST_TO_LAST)
    print("    chapter 14's stage table, the two phases %.2f ms" % STAGE_TABLE_FIXED)
    print("    published                                %.2f ms" % PUBLISHED_INTERCEPT)
    print()
    print("It stopped there, with '11 sits between them'. Part 1 says why.")
    print("The two fits come from chapter 24's points, whose one-statement")
    print("value is %.2f ms - the leader-REMOTE round. The stage table is" % POINTS[0][1])
    print("the leader-LOCAL round. They are measurements of two different")
    print("conditions, so they were never going to agree.")
    print()
    print("Does the difference account for itself? Two effects, both")
    print("recorded in chapter 01:")
    print()

    checkin_diff = CHECKIN_REMOTE - CHECKIN_LOCAL
    off_lo = REMOTE_ONE_STMT * ROUND_OFFSET[0]
    off_hi = REMOTE_ONE_STMT * ROUND_OFFSET[1]
    print("    checkin, remote minus local, per statement   %5.2f ms"
          % checkin_diff)
    print("    the rounds' across-the-board offset, 9-15%%   %5.2f - %.2f ms"
          % (off_lo, off_hi))
    print("                                                 ----------------")
    print("    predicted gap                                %5.2f - %.2f ms"
          % (checkin_diff + off_lo, checkin_diff + off_hi))
    print("    observed gap (part 1)                        %5.2f ms"
          % (fixed_remote - fixed_local))
    print()
    inside = (checkin_diff + off_lo) <= (fixed_remote - fixed_local) <= (
        checkin_diff + off_hi)
    print("    the observed gap is %s the predicted range"
          % ("INSIDE" if inside else "OUTSIDE"))
    print()
    print("So the intercept is not unstable. It is condition-dependent, and")
    print("the two conditions differ by about the amount the book's own two")
    print("recorded effects predict. The published 11 ms is between them")
    print("because it is a planning figure spanning both, which is a")
    print("reasonable thing for a planning figure to be and still not a")
    print("number to plan one configuration against.")
    print()

    line("=")
    print("PART 3 - the chapter's claim, priced")
    line("=")
    print()
    print("One ledger row at nodes=half, one telemetry row at nodes=0.")
    print("Four ways to write them, in each condition.")
    print()

    for cond, fixed, one in (("leader local", fixed_local, LOCAL_ONE_STMT),
                             ("leader remote", fixed_remote, REMOTE_ONE_STMT)):
        both_one_tx = fixed + 2 * STMT
        split = one + CHEAP
        print("  %s" % cond)
        print("    %-44s %9s" % ("", "ms"))
        print("    %-44s %9.3f" % ("telemetry alone, nodes=0", CHEAP))
        print("    %-44s %9.3f" % ("ledger alone, nodes=half", one))
        print("    %-44s %9.3f" % ("BOTH in one transaction", both_one_tx))
        print("    %-44s %9.3f" % ("both, two separate transactions", split))
        print()
        print("    the telemetry row, written inside the ledger")
        print("    transaction, costs                           %9.3f"
              % (both_one_tx - one))
        print("    the same row, written in its own transaction %9.3f"
              % CHEAP)
        print("    factor                                       %9.2fx"
              % ((both_one_tx - one) / CHEAP))
        print()
        print("    mixing them costs, over splitting them       %9.3f ms"
              % (both_one_tx - split))
        print("    as a share of the split cost                 %9.1f%%"
              % ((both_one_tx - split) / split * 100))
        print()

    line("=")
    print("PART 4 - the part that does not depend on the uncertain number")
    line("=")
    print()
    penalty_local = (fixed_local + 2 * STMT) - (LOCAL_ONE_STMT + CHEAP)
    penalty_remote = (fixed_remote + 2 * STMT) - (REMOTE_ONE_STMT + CHEAP)
    print("The penalty for mixing came out at %.3f ms in both conditions."
          % penalty_local)
    print("That is not a coincidence and it is the useful finding here.")
    print()
    print("    mixed   = fixed + 2 x stmt")
    print("    split   = (fixed + stmt) + cheap")
    print("    penalty = stmt - cheap")
    print()
    print("    %.2f - %.3f = %.3f ms" % (STMT, CHEAP, STMT - CHEAP))
    print()
    print("The fixed part cancels. So the cost of writing a cheap row inside")
    print("an expensive transaction does not depend on the intercept that")
    print("part 2 just spent half a page on, nor on where the leader is, nor")
    print("on any figure this program is uncertain about. It is one")
    print("statement at the strong level, minus the whole cheap transaction")
    print("you could have had instead.")
    print()
    print("Which is the same shape as chapter 14's example found for its own")
    print("advice: the conclusion survived every fit because it never needed")
    print("the intercept.")
    print()

    line("=")
    print("PART 5 - what to check the measurement against")
    line("=")
    print()
    print("measure.sh runs four pgbench scripts. The predictions:")
    print()
    print("  1. cheap alone is the smallest number on the page.")
    print("  2. both-in-one-transaction is LARGER than ledger alone by about")
    print("     one statement at the strong level - %.2f ms - and not by" % STMT)
    print("     anything resembling %.3f ms." % CHEAP)
    print("  3. both-in-one-transaction is larger than the two transactions")
    print("     run separately, by about %.3f ms." % (STMT - CHEAP))
    print("  4. changing the TELEMETRY table's level changes none of the")
    print("     above, because the strongest level in the transaction is the")
    print("     ledger's. This is the one prediction that is a claim about")
    print("     the system rather than arithmetic, and it is the one worth")
    print("     running: it says there is no configuration of the cheap")
    print("     table that makes it cheap inside the expensive transaction.")
    print()
    print("  For reference, PostgreSQL's own synchronous replication to two")
    print("  standbys measured %.3f ms in the same round as the local" % PG_SYNC)
    print("  figures, which is the number a reader comparing against")
    print("  single-node practice will want beside these.")
    print()

    # The three assertions worth failing on.
    assert abs((STMT - CHEAP) - penalty_local) < 1e-9
    assert abs(penalty_local - penalty_remote) < 1e-9
    assert fixed_local < STAGE_TABLE_FIXED + 1.0, (
        "the local fixed part should land near the stage table's 8.16")
    print("all assertions passed")
    print()


if __name__ == "__main__":
    main()
