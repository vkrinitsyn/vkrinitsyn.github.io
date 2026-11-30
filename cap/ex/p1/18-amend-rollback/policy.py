#!/usr/bin/env python3
# 18-amend-rollback/policy.py - the number that would decide a decision the
# chapter records without numbers.
#
# Simulated: arithmetic and one probability model over figures the book
# publishes. No cluster, no database. Run it and the output below is what you
# get.
#
# The chapter, on a leased transaction writing a table its lease does not
# cover:
#
#   it must ask the leader to amend the lease synchronously - and if that
#   transaction already sits in another subterm, the two are mutually
#   exclusive: neither may commit if the other has. The decision, taken
#   deliberately in October 2026, is that this ends in a ROLLBACK and the
#   caller retries outside the lease. Waiting, or a wound-wait ordering,
#   would trade a rare case for a longer critical path on every write.
#
# That last sentence is an argument of exactly the shape arithmetic settles.
# A rare case costing a lot against every case costing a little is a
# comparison with a break-even, and the break-even is a number nobody has to
# guess at: p, the share of leased transactions that write outside their
# agreement.
#
# Nobody has measured p. So this file does the next best thing - it says
# what p would have to be for the decision to be wrong, and then asks
# whether the heuristic's own entry condition already keeps p below that.
#
#   Run: python3 policy.py

# --- the prices, all published in this book --------------------------------

T_LEASE = 20.77      # ch18 session A: remote leader, with a lease
T_NOLEASE = 23.07    # the same session: remote leader, no lease
T_LOCAL = 16.14      # the same session: local leader, for reference only
S = 3.03             # write statements per transaction, prices.py's estimate
AMEND_HOP = 2.50     # a synchronous call to the leader, = the remote check-in

RUN_LENGTH = 10      # the heuristic: ten check-ins in a row
MAX_TABLES = 4       # up to four tables, each with a primary key

bar = "=" * 76
print()
print(bar)
print("1. three policies, one break-even")
print(bar)
print()
print("A leased transaction that writes outside its agreement has to be")
print("handled somehow, and the three candidates cost money in different")
print("places.")
print()
print("  rollback     the transaction dies and retries outside the lease.")
print("               Costs nothing on a write that stays inside the")
print("               agreement; costs a whole retry on one that does not.")
print("  wait         the transaction waits for the conflicting subterm.")
print("               To be able to wait it has to be ORDERED, and ordering")
print("               is work on every write - that is the chapter's")
print("               'longer critical path on every write'.")
print("  wound-wait   ordered as well, and additionally aborts the older")
print("               transaction when that is the cheaper way out.")
print()
print("Write c for the per-write ordering cost that waiting adds, p for the")
print("share of leased transactions that write outside their agreement, and")
print("W for how long a wait lasts. Then, per transaction:")
print()
print("  rollback   %.2f + p x %.2f" % (T_LEASE, T_NOLEASE))
print("  wait       %.2f + %.2f x c + p x W" % (T_LEASE, S))
print()
print("and they are equal when")
print()
print("  p = %.2f x c / (%.2f - W)" % (S, T_NOLEASE))
print()
print("Below that p, rollback is cheaper and the design's decision is")
print("right. Above it, the decision is wrong. Two values of W bracket the")
print("possibilities: one hop to the leader, and waiting out a whole")
print("conflicting transaction.")
print()
WAITS = [("one hop to the leader", AMEND_HOP),
         ("a whole transaction", T_LEASE)]
print("  %-10s" % "c, ms", end="")
for label, _w in WAITS:
    print("  %28s" % ("W = " + label), end="")
print()
print("  " + "-" * 70)
rows = []
for c in (0.02, 0.05, 0.1, 0.2, 0.5, 1.0):
    print("  %-10.2f" % c, end="")
    row = []
    for _label, w in WAITS:
        pstar = S * c / (T_NOLEASE - w)
        row.append(pstar)
        if pstar >= 1.0:
            print("  %28s" % "never - rollback wins", end="")
        else:
            print("  %27.2f%%" % (pstar * 100), end="")
    print()
    rows.append((c, row))
print()
print("  Read a cell as: rollback is the right choice unless more than this")
print("  share of leased transactions writes outside its agreement.")
print()
print("  The cells are small. At a tenth of a millisecond of ordering per")
print("  write - which is cheap for anything that has to be globally")
print("  ordered, and is less than the %.2f ms a local check-in costs" % 0.212)
print("  - rollback wins unless %.1f%% to %.1f%% of leased transactions amend."
      % (rows[2][1][0] * 100, rows[2][1][1] * 100))
print()
print("  So the chapter's sentence holds for any p that deserves the word")
print("  'rare', and the useful part is the converse: it stops holding")
print("  around one transaction in a hundred, which is NOT a rate anybody")
print("  would call obviously impossible.")

print()
print(bar)
print("2. wound-wait pays both bills, which is a stronger argument")
print(bar)
print()
print("Wound-wait is not a third point on the same line. It needs the same")
print("ordering as waiting - that is what lets it compare ages - and it")
print("resolves conflicts by aborting, which is what rollback already does.")
print("So:")
print()
print("  wound-wait = %.2f + %.2f x c' + p x (a wait OR an abort)"
      % (T_LEASE, S))
print()
print("  with c' >= c, because comparing ages needs at least as much")
print("  bookkeeping as being orderable at all.")
print()
print("It therefore pays the per-write cost that rollback avoids AND the")
print("retry cost that waiting avoids. For it to win, its ordering would")
print("have to be cheaper than waiting's and its aborts rarer than")
print("rollback's at the same time, and it is the same mechanism that")
print("produces both.")
print()
print("That is a cleaner reason to reject it than the chapter gives, and it")
print("needs no measurement at all - which is worth saying, because the")
print("other two policies cannot be separated without one.")

print()
print(bar)
print("3. a different question with a different answer: lease at all?")
print(bar)
print()
print("The break-even above is about which policy. There is a second")
print("break-even underneath it, and it is the one an operator actually")
print("faces: is a lease worth taking, given that it can end in a rollback?")
print()
save = T_NOLEASE - T_LEASE
p_lease = save / T_NOLEASE
print("  a lease saves, measured                  %6.2f ms per transaction"
      % save)
print("  a rollback costs, measured               %6.2f ms" % T_NOLEASE)
print("  so the lease stops paying at p =         %6.2f%%" % (p_lease * 100))
print()
print("  Two thresholds, and they are not the same number:")
print()
print("    %-18s above this, WAITING would have been the better"
      % ("%.1f%% to %.1f%%" % (rows[2][1][0] * 100, rows[2][1][1] * 100)))
print("    %-18s policy" % "")
print("    %-18s above this, the LEASE ITSELF is a net loss,"
      % ("%.1f%%" % (p_lease * 100)))
print("    %-18s whatever the policy" % "")
print()
print("  Which orders the two questions: the policy choice only matters in")
print("  the band between them. Below the first, rollback is right and the")
print("  lease pays. Above the second, no policy saves it. The chapter's")
print("  decision is about a window of roughly %.0f%% to %.0f%% of leased"
      % (rows[2][1][0] * 100, p_lease * 100))
print("  transactions, and the decision inside that window is to prefer the")
print("  rare expensive case - which is also the choice that leaves the")
print("  common path untouched, and an unmeasured mechanism that does not")
print("  touch the common path is the right kind of unmeasured mechanism.")

print()
print(bar)
print("4. and now the interesting part: the heuristic already filters p")
print(bar)
print()
print("The heuristic grants a lease after TEN check-ins in a row, inside a")
print("two-second window, for the same tables. That is an entry condition,")
print("and the chapter presents it as one - a way of noticing that a node")
print("is doing the same thing repeatedly.")
print()
print("It is also a test on p, and nothing in the chapter says so.")
print()
print("Model an application as a mix of transaction shapes - chapter 17's")
print("six, say - where the shape the heuristic has locked onto is a share f")
print("of the traffic. Then, roughly:")
print()
print("  the next transaction writes outside the agreement   p = 1 - f")
print("  ten in a row were the locked-on shape               f ** %d"
      % RUN_LENGTH)
print()
print("So the condition that grants the lease is a %d-fold power of exactly"
      % RUN_LENGTH)
print("the quantity the lease's economics depend on. Powers are steep:")
print()
print("  %6s %9s %14s %18s" % ("f", "p = 1-f", "lease fires", "lease pays?"))
print("  " + "-" * 54)
fired = {}
for f in (0.99, 0.95, 0.90, 0.85, 0.80, 0.70, 0.50):
    p = 1.0 - f
    fire = f ** RUN_LENGTH
    fired[f] = fire
    pays = "yes" if p < p_lease else "NO"
    print("  %6.2f %8.0f%% %13.1f%% %18s" % (f, p * 100, fire * 100, pays))
print()
f_break = 1.0 - p_lease
print("  The lease stops paying at f = %.3f, and at that f the heuristic"
      % f_break)
print("  fires %.1f%% of the time it looks. At f = 0.80 - the book's own"
      % (f_break ** RUN_LENGTH * 100))
print("  80/20 load profile, where the lease would be a clear net loss -")
print("  it fires %.1f%% of the time." % (0.80 ** RUN_LENGTH * 100))
print()
print("  So the default threshold of %d, which the chapter admits has no" % RUN_LENGTH)
print("  sensitivity study behind it, lands in a defensible place: it")
print("  discriminates by a factor of %.1f between a workload where the lease"
      % ((f_break ** RUN_LENGTH) / (0.80 ** RUN_LENGTH)))
print("  pays and one where it does not. Not a proof that 10 is optimal - a")
print("  demonstration that it is not arbitrary.")
print()
print("  And since the chapter says the thresholds are configurable, here is")
print("  the sensitivity study it says does not exist, over the one")
print("  threshold whose effect can be computed:")
print()
print("  %10s %14s %14s %14s" % ("run length", "fires at", "fires at",
                                 "discrimination"))
print("  %10s %14s %14s %14s" % ("", "f = %.2f" % f_break, "f = 0.80", ""))
print("  " + "-" * 56)
for n in (3, 5, 10, 15, 20, 30):
    a = f_break ** n
    b = 0.80 ** n
    print("  %10d %13.1f%% %13.1f%% %13.1fx" % (n, a * 100, b * 100, a / b))
print()
print("  Longer runs discriminate better and grant fewer leases, which is")
print("  the trade the threshold IS. Ten sits where the discrimination is")
print("  about %.1fx and the good workload still gets a lease a third of the"
      % ((f_break ** RUN_LENGTH) / (0.80 ** RUN_LENGTH)))
print("  time it is looked for. Twenty would be defensible too and would")
print("  grant half as many.")

print()
print(bar)
print("5. what to measure, and the one thing that cannot be")
print(bar)
print()
print("p is directly countable on a running cluster, and it is one number:")
print("amend-path rollbacks divided by leased transactions. Nothing in this")
print("book reports it. amend.sh beside this file is the shape of the")
print("experiment - provoke the amend path deliberately, and see the")
print("rollback - but a rate needs a workload rather than a provocation.")
print()
print("c cannot be measured, and this is worth being explicit about: the")
print("waiting policy was never built. So the comparison in part 1 is")
print("permanently one-sided - the design's choice cannot be falsified by")
print("measurement, only reasoned about. The break-even table is the")
print("nearest thing to a check, and part 2's argument against wound-wait")
print("is the only part of this that needs nothing at all.")
print()
print("Which is, in the end, a compliment to the decision: the policy that")
print("was chosen is the one whose cost falls entirely on a path nobody")
print("takes often, and it was chosen without the measurement that would")
print("have justified it. Parts 3 and 4 are why that was still the right")
print("call - the entry condition filters the workload the policy would")
print("have hurt.")
print()

# --- assertions ------------------------------------------------------------
# the lease's own break-even, from the two measured rows
assert abs(p_lease - (23.07 - 20.77) / 23.07) < 1e-12
assert 0.09 < p_lease < 0.11, p_lease

# the policy break-even is well below the lease break-even for small c, which
# is what makes the band in part 3 a band rather than empty
for c, row in rows:
    if c <= 0.1:
        assert row[0] < p_lease, (c, row)

# a longer run length discriminates more sharply, monotonically
disc = [(f_break ** n) / (0.80 ** n) for n in (3, 5, 10, 15, 20, 30)]
assert disc == sorted(disc), disc

# and the filter really is steep: the good workload gets a lease several
# times more often than the bad one
assert disc[2] > 3.0, disc[2]
print("all assertions hold.")
print()
