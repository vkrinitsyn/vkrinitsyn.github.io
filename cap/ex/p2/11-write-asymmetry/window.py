#!/usr/bin/env python3
# 11-write-asymmetry/window.py - the write rule of a mixed window, as an
# enumeration.
#
# Simulated: a self-contained program. No database, no cluster, no network, no
# arguments, standard library only. It models the RULE AS ONE SENTENCE STATES
# IT, so it is evidence about that rule's consequences and never about the
# product's code. Nothing here is a measurement.
#
# The sentence, shipped, yt-cluster/sge_worker.md section 6, the decision of
# 2026-10-12 being strict:
#
#   A row carries every column of the node it was written on, and a member
#   never drops a column it does not have. So once a node has the new column -
#   even a nullable one the application never sets - a write there reaches
#   members without it as a statement naming a column they lack, they refuse
#   it, and the write fails. Writes on nodes not yet migrated commit, and reach
#   the migrated ones fine, where the DEFAULT fills.
#
# And the designed relaxation, design only, nothing built, sge/rollout.md item
# 7, decided 2026-12-01:
#
#   A member that has not migrated drops the columns the roll's diff names as
#   new - only while the row holds that column's default or NULL. A write
#   setting anything else is refused until the roll is done. Expand, then use.
#
# Two policies, then, and the model's whole job is to put them beside each
# other over every case that exists at once.
#
# What the model assumes, and no source gives either: that writes are spread
# evenly over the nodes that could originate them, and that each step of a roll
# lasts as long as the others. Every share below is a share OF ORIGINS, not of
# writes observed anywhere. Read them as the shape of the cost and never as the
# cost.

STRICT, RELAXED = "strict", "relaxed"


def accepts(member_has_column, statement_names_column, statement_sets_column,
            policy):
    """Does one member accept one statement?

    A member accepts a statement that names only columns it has. Under the
    strict rule that is all there is to it. Under the relaxation a member that
    lacks the column may drop it from the statement, but only while the value
    is the column's default or NULL.
    """
    if not statement_names_column:
        return True
    if member_has_column:
        return True
    if policy == RELAXED and not statement_sets_column:
        return True
    return False


def commits(n, migrated, origin_migrated, sets_column, policy):
    """Does a write commit?  A commit needs the party: every member accepts.

    n          members in the party
    migrated   how many of them have the new column
    """
    # the statement names the new column exactly when the origin has it
    names = origin_migrated
    for i in range(n):
        member_has = i < migrated
        if not accepts(member_has, names, sets_column, policy):
            return False
    return True


def head(n, title):
    print()
    print("== part %d - %s" % (n, title))
    print()


print("window.py - one new column, one party, every case that exists at once")
print("the column: app.orders.city_id int8, nullable, no default, unread")

# ---------------------------------------------------------------------------
head(1, "a party of three, one member migrated: the four cases")

N = 3
MIG = 1
print("members: 3, of which 1 has city_id. The write is one INSERT.")
print()
print("%-22s %-18s %-10s %s" %
      ("origin", "the statement", "strict", "relaxed (design)"))
for origin_migrated in (True, False):
    for sets in (False, True):
        if not origin_migrated and sets:
            print("%-22s %-18s %s" %
                  ("has not migrated", "sets city_id",
                   "cannot arise: no such column there"))
            continue
        origin = "has migrated" if origin_migrated else "has not migrated"
        stmt = "sets city_id" if sets else "leaves city_id out"
        s = "commits" if commits(N, MIG, origin_migrated, sets, STRICT) \
            else "REFUSED"
        r = "commits" if commits(N, MIG, origin_migrated, sets, RELAXED) \
            else "REFUSED"
        print("%-22s %-18s %-10s %s" % (origin, stmt, s, r))
print()
print("The asymmetry is the second column, not the third: under the shipped")
print("rule it makes no difference whether the write sets the column. A")
print("migrated origin fails either way, because the statement NAMES the")
print("column whatever value it carries. That is what \"a member never drops a")
print("column it does not have\" means, and it is why a nullable column the")
print("application never sets is not a safe thing to add mid-traffic.")
print()
print("The write from the other side commits and reaches the migrated member,")
print("where the column's DEFAULT fills. One roll, two directions, two")
print("outcomes - and no deploy order changes either of them, because neither")
print("has anything to do with the application's code.")

# ---------------------------------------------------------------------------
head(2, "the roll, step by step: which origins can write at all")

for n in (3, 6):
    print("a party of %d, one node migrated at a time:" % n)
    print("  %-10s %-12s %-9s %s" %
          ("migrated", "origins ok", "failing", "under the relaxation"))
    for k in range(n + 1):
        ok = sum(1 for o in (True, False)
                 for _ in range(k if o else n - k)
                 if commits(n, k, o, False, STRICT))
        rel = sum(1 for o in (True, False)
                  for _ in range(k if o else n - k)
                  if commits(n, k, o, False, RELAXED))
        print("  %-10s %-12s %-9s %s" %
              ("%d of %d" % (k, n), "%d of %d" % (ok, n),
               "%.0f%%" % (100.0 * (n - ok) / n),
               "%d of %d ok" % (rel, n)))
    print()
print("The first and last rows of each are the two moments nothing fails: no")
print("node has the column, and every node has it. In between, exactly the")
print("nodes that have migrated are the nodes that cannot write - so the share")
print("of origins that fail rises from 0 to (n-1)/n and then drops to 0 when")
print("the last node lands. Nothing fails once every node has the change.")
print()
print("Under the relaxation every origin writes at every step, as long as the")
print("write leaves the new column alone. Expand, then use. That column is")
print("design, nothing built: shipped today is the strict rule, with no")
print("setting, flag or mode that relaxes it.")

# ---------------------------------------------------------------------------
head(3, "averaged over a roll: half the origins, whatever the party's size")

print("  %-10s %s" % ("party", "mean share of origins failing, over the"
                      " steps inside the window"))
for n in (3, 4, 5, 6, 9, 12):
    steps = range(1, n)      # k = 1 .. n-1: the window, both ends excluded
    mean = sum(k / float(n) for k in steps) / len(list(steps))
    print("  %-10s %.1f%%" % ("%d nodes" % n, 100.0 * mean))
print()
print("It is one half for every size, and the arithmetic says why: at step k")
print("the failing share is k/n, and the mean of k/n over k = 1..n-1 is")
print("(n-1)/2 divided by n, over n-1 steps, which is 1/2.")
print()
print("Read that figure for what it is. It is a share OF ORIGINS under two")
print("assumptions no source supplies - that writes are spread evenly over the")
print("nodes and that each step takes as long as the others - and it is not a")
print("share of writes, not a rate, and not a measurement of anything. The")
print("chapter lists the real magnitude among what has to be verified before")
print("publication, and this is not it. What the model does settle is that the")
print("figure does not shrink as the cluster grows, which is the intuition")
print("worth correcting: a bigger cluster does not dilute this.")

# ---------------------------------------------------------------------------
head(4, "what a retry costs, and the retry that never succeeds")

print("The two moves the subsystem names are to pause writes to the table, or")
print("to let the application retry. A retry is not one thing:")
print()
print("  %-8s %-26s %s" % ("migrated", "retry on the same origin",
                           "retry on any origin"))
for n, k in ((6, 1), (6, 3), (6, 5)):
    same = "never, until the roll ends"
    attempts = n / float(n - k)
    print("  %-8s %-26s %.1f attempts expected" %
          ("%d of %d" % (k, n), same, attempts))
print()
print("A write that retries on the connection it already holds retries on the")
print("node that refused it, and that node goes on refusing until every member")
print("has the column. The retry has to reach another node to have a chance at")
print("all, and with 5 of 6 migrated it needs six attempts across random")
print("origins to expect one success. Derived, by the same two assumptions as")
print("part 3; no source describes a retry loop against this failure, and the")
print("failure arrives as outcome text rather than as a SQL state, so there is")
print("no code for one to branch on.")

# ---------------------------------------------------------------------------
head(5, "self-check")
ok = True


def check(cond, what):
    global ok
    ok = ok and cond
    print("  %-4s %s" % ("ok" if cond else "FAIL", what))


check(not commits(3, 1, True, False, STRICT),
      "a migrated origin is refused even leaving the new column alone")
check(commits(3, 1, False, False, STRICT),
      "an un-migrated origin commits in the same window")
check(commits(3, 0, False, False, STRICT) and commits(3, 3, True, False, STRICT),
      "nothing fails before the roll starts or after it ends")
check(commits(3, 1, True, False, RELAXED)
      and not commits(3, 1, True, True, RELAXED),
      "the relaxation turns on the value, not on the origin")
check(all(abs(sum(k / float(n) for k in range(1, n)) / (n - 1) - 0.5) < 1e-9
          for n in range(2, 40)),
      "the mean failing share is one half for every party size")
print()
print("all checks passed" if ok else "A CHECK FAILED - read it before the rest")
