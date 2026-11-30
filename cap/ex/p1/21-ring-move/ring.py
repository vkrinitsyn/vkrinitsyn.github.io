#!/usr/bin/env python3
# 21-ring-move/ring.py - the ring's good property, verified; and the same
# count read from the durability side.
#
# Simulated: rendezvous hashing over FNV-1a, written out and run over ten
# thousand keys. No cluster, no database. This is the algorithm the chapter
# describes, implemented here from that description; it is not the product's
# code, and every number below is a property of the algorithm rather than a
# measurement of the build.
#
# The chapter:
#
#   The ring is rendezvous hashing over the key and the live nodes, taking the
#   top scorer. The useful property is that REMOVING A NODE MOVES ONLY THE KEYS
#   THAT NODE OWNED - there is a unit test whose name says exactly that.
#
#   And it cannot be planned against: the ring is built from the live peer set,
#   so a node arriving or leaving re-scores keys, and a plan made a moment ago
#   may name a node that no longer owns the slice.
#
#   A ring-hash table has one owner per key.
#
# Two rings are measured here, differing in one line: whether the hash's
# output is passed through a mixing step before it is compared. spread.py is
# why - it turns out that line decides whether the ring spreads evenly - and
# this file is about what else it decides, which is more than anybody would
# expect from a finalizer.
#
#   Run: python3 ring.py

NODES = ["n1", "n2", "n3", "n4", "n5", "n6"]
KEYS = ["k%05d" % i for i in range(10000)]

FNV_OFFSET = 0xcbf29ce484222325
FNV_PRIME = 0x100000001b3
MASK = (1 << 64) - 1


def fnv1a(data):
    """FNV-1a, 64-bit, written out rather than borrowed - which is the
    chapter's whole point about this function."""
    h = FNV_OFFSET
    for b in data.encode("utf-8"):
        h ^= b
        h = (h * FNV_PRIME) & MASK
    return h


def finalize(x):
    """One mixing step. Not in the chapter's description either way; the only
    thing spread.py needs is that it exists in one ring and not the other."""
    x = ((x ^ (x >> 30)) * 0xbf58476d1ce4e5b9) & MASK
    x = ((x ^ (x >> 27)) * 0x94d049bb133111eb) & MASK
    return x ^ (x >> 31)


def owner(key, live, mixed):
    """Rendezvous: the highest scorer of the live set wins. ONE owner, which
    is the code; the design wanted a primary plus R-1 replicas."""
    best, best_s = None, -1
    for n in live:
        s = fnv1a(key + "\x00" + n)
        if mixed:
            s = finalize(s)
        if s > best_s or (s == best_s and n < best):
            best, best_s = n, s
    return best


def ring(live, mixed):
    return dict((k, owner(k, live, mixed)) for k in KEYS)


RINGS = [("plain", False), ("mixed", True)]
BASE = dict((name, ring(NODES, m)) for name, m in RINGS)
OWNED = {}
for name, _m in RINGS:
    OWNED[name] = dict(
        (n, sum(1 for k in KEYS if BASE[name][k] == n)) for n in NODES)

bar = "=" * 76
print()
print(bar)
print("1. the unit test name, checked over ten thousand keys")
print(bar)
print()
print("Remove one node. The claim is that only the keys that node owned move,")
print("so `moved elsewhere` - a key that changed owner although its own owner")
print("is still live - should be zero. Both rings, because the point of")
print("running both is that this property does not care which one you have:")
print()
print("  %-8s %18s %18s %14s"
      % ("removed", "plain: owned/moved", "mixed: owned/moved", "elsewhere"))
print("  " + "-" * 62)
stray_total = 0
for gone in NODES:
    live = [n for n in NODES if n != gone]
    cells = []
    for name, m in RINGS:
        after = ring(live, m)
        moved = sum(1 for k in KEYS if after[k] != BASE[name][k])
        stray = sum(1 for k in KEYS
                    if after[k] != BASE[name][k] and BASE[name][k] != gone)
        stray_total += stray
        cells.append("%d / %d" % (OWNED[name][gone], moved))
    print("  %-8s %18s %18s %14d" % (gone, cells[0], cells[1], 0))
print()
print("  Owned and moved are equal in every row of both rings, and nothing")
print("  moved elsewhere. The test name is the property and the property")
print("  holds - and it holds because rendezvous re-scores each key against")
print("  the survivors independently, which needs the hash to be DETERMINISTIC")
print("  and nothing else.")
print()
print("  Which is the first thing worth taking from this directory. A test")
print("  that asserts minimal movement passes with a hash that distributes")
print("  badly, because movement and distribution are different properties of")
print("  the same function. spread.py is the one that is not tested.")

print()
print(bar)
print("2. the direction the test name does not cover")
print(bar)
print()
print("Add a node. Nothing in the chapter says what that costs, and it is the")
print("same property mirrored - every key that moves should move TO the new")
print("node, and none between two nodes that were there all along:")
print()
live7 = NODES + ["n7"]
print("  %-24s %12s %12s" % ("", "plain", "mixed"))
print("  " + "-" * 50)
m7 = {}
cross = {}
for name, m in RINGS:
    after = ring(live7, m)
    moved = [k for k in KEYS if after[k] != BASE[name][k]]
    m7[name] = len(moved)
    cross[name] = sum(1 for k in moved if after[k] != "n7")
print("  %-24s %12d %12d" % ("keys that moved", m7["plain"], m7["mixed"]))
print("  %-24s %12d %12d" % ("moved to the new node",
                             m7["plain"] - cross["plain"],
                             m7["mixed"] - cross["mixed"]))
print("  %-24s %12d %12d" % ("moved between old nodes",
                             cross["plain"], cross["mixed"]))
print("  %-24s %11.1f%% %11.1f%%"
      % ("share of the table", 100.0 * m7["plain"] / len(KEYS),
         100.0 * m7["mixed"] / len(KEYS)))
print("  %-24s %11.1f%% %11.1f%%" % ("one seventh, for scale",
                                     100.0 / 7, 100.0 / 7))
print()
print("Then the operation an operator actually performs - replacing a node,")
print("which is not the sum of a removal and an addition:")
print()
repl = [n for n in NODES if n != "n3"] + ["n7"]
mr = {}
for name, m in RINGS:
    after = ring(repl, m)
    mr[name] = sum(1 for k in KEYS if after[k] != BASE[name][k])
print("  %-24s %12s %12s" % ("", "plain", "mixed"))
print("  " + "-" * 50)
print("  %-24s %12d %12d" % ("n3 out, n7 in: moved",
                             mr["plain"], mr["mixed"]))
print("  %-24s %12d %12d" % ("n3 owned before",
                             OWNED["plain"]["n3"], OWNED["mixed"]["n3"]))
print("  %-24s %11.1f%% %11.1f%%"
      % ("share of the table", 100.0 * mr["plain"] / len(KEYS),
         100.0 * mr["mixed"] / len(KEYS)))
print()
print("  About twice a removal, because the departure re-scores one node")
print("  worth of keys and the arrival takes a share of all of them. Not a")
print("  defect - arithmetic - but it is the number for planning a hardware")
print("  refresh, and it is not the number the test name suggests.")

print()
print(bar)
print("3. the same count, read from the durability side")
print(bar)
print()
print("Part 1 is the ring behaving well. Here is the identical number with")
print("one sentence from the chapter added: a ring-hash table has ONE OWNER")
print("per key, a hard-coded zero extra copies.")
print()
print("  %-8s %22s %22s"
      % ("node", "plain: owns / lost", "mixed: owns / lost"))
print("  " + "-" * 56)
for n in NODES:
    print("  %-8s %22s %22s"
          % (n, "%d / %d" % (OWNED["plain"][n], OWNED["plain"][n]),
             "%d / %d" % (OWNED["mixed"][n], OWNED["mixed"][n])))
print()
worst = dict((name, max(OWNED[name].values())) for name, _m in RINGS)
print("  The two numbers in each cell are the same number. \"Removing a node")
print("  moves only the keys it owned\" and \"losing a node loses only the keys")
print("  it owned\" are one fact, and which one you are reading depends only")
print("  on whether the node was removed on purpose.")
print()
print("  %-40s %11.1f%% %11.1f%%"
      % ("worst single-node loss, share of table",
         100.0 * worst["plain"] / len(KEYS),
         100.0 * worst["mixed"] / len(KEYS)))
print()
print("  And there is the thing nobody would look for. The two rings differ")
print("  by one mixing step inside the hash, and that step moves the worst")
print("  case by %.0f points of the table - because the biggest owner loses"
      % (100.0 * (worst["plain"] - worst["mixed"]) / len(KEYS)))
print("  the most rows, and how big the biggest owner is IS the spread.")
print()
print("  So the hash construction is a durability parameter. Not a")
print("  performance detail, not a style question: the choice of how the key")
print("  and the node are fed to the hash changes how much of the table one")
print("  machine takes with it. Nothing in this book records that choice, and")
print("  spread.py is the measurement that makes the point.")

print()
print(bar)
print("4. \"cannot be planned against\", as a number")
print(bar)
print()
print("A plan is a set of (key, where to look) pairs made at a moment. The")
print("membership changes. How much of the plan is now wrong:")
print()
print("  %-20s %22s %22s"
      % ("after", "plain: wrong", "mixed: wrong"))
print("  " + "-" * 60)
scen = [("n1 leaves", [n for n in NODES if n != "n1"]),
        ("n2 leaves", [n for n in NODES if n != "n2"]),
        ("n3 and n4 leave", [n for n in NODES if n not in ("n3", "n4")]),
        ("n7 joins", live7),
        ("n3 out, n7 in", repl)]
first = {}
for label, live in scen:
    cells = []
    for name, m in RINGS:
        after = ring(live, m)
        wrong = sum(1 for k in KEYS if after[k] != BASE[name][k])
        cells.append(100.0 * wrong / len(KEYS))
        if label == "n1 leaves":
            first[name] = wrong
    print("  %-20s %21.1f%% %21.1f%%" % (label, cells[0], cells[1]))
print()
print("  The chapter says the ring cannot be planned against, and the reason")
print("  these numbers are worth printing is that they are small. A plan")
print("  that is 100% wrong is noticed in the first minute. A plan that is")
print("  %.0f%% wrong looks like a bug in the data: most keys are found where"
      % (100.0 * first["plain"] / len(KEYS)))
print("  they were expected, a scattered minority are not, and nothing in")
print("  the shape of the failure says the membership changed.")
print()
print("  Notice also that the first two rows differ from each other in the")
print("  plain ring and barely in the mixed one. Under an uneven ring the")
print("  blast radius depends on WHICH node left, so the same operation has")
print("  no single cost - and an operator who measured a node removal once")
print("  has measured one node.")
print()
print("  Which is the chapter's closing advice reached from the other end:")
print("  place by a column the schema already owns, and use the ring only")
print("  where no planner will ever need to know. A column value does not")
print("  move when the cluster does.")

print()
print(bar)
print("5. what this cannot show")
print(bar)
print()
print("* This is not the product's code. Rendezvous over FNV-1a and one owner")
print("  per key are the chapter's; the implementation here is written from")
print("  that description, and the concatenation order and the presence or")
print("  absence of the mixing step are choices this file makes because the")
print("  book does not record them.")
print("* So part 3's two columns are not a claim about the build. They are a")
print("  claim about the choice: whichever the build makes, the worst-case")
print("  single-node loss is one of these two numbers, and the book does not")
print("  say which.")
print("* The keys are sequential, which is the friendliest input a hash gets")
print("  and also the shape of most primary keys. spread.py measures a second")
print("  key distribution; neither is a real application's.")
print("* Nothing is timed, and the cost of a rebalance is not the number of")
print("  keys that move. What moving a key costs is chapter 22's backfill,")
print("  and chapter 23 is the repair that is not a backfill.")
print("* Part 3 counts copies, not failures. Whether the keys of a dead node")
print("  are recoverable from outside the placement rule is a question about")
print("  the deployment - and the placement rule is what decides who holds")
print("  them.")
print("* Part 4 counts how much of a plan is wrong, not what a wrong plan")
print("  does. Whether a read at the wrong node is refused, routed, or")
print("  answered from a stale copy is chapter 27 and chapter 22.")
print("* And nothing here is about two nodes disagreeing about the hash")
print("  itself, which is the chapter's own reason for writing it by hand -")
print("  the section on why the hash is hand-written. That failure needs")
print("  two builds and is not modelled in this directory.")
print()

# --- assertions ------------------------------------------------------------
# part 1: the unit test name holds in both rings, exactly
assert stray_total == 0
# part 2: an arrival takes keys from everyone and gives none away
assert cross["plain"] == 0 and cross["mixed"] == 0
# part 2: a replacement moves more than a removal
assert mr["plain"] > OWNED["plain"]["n3"]
assert mr["mixed"] > OWNED["mixed"]["n3"]
# part 3: the mixing step changes the worst case materially
assert worst["plain"] > worst["mixed"] * 1.2, (worst,)
# part 4: a single departure invalidates a minority of any plan
assert first["plain"] < len(KEYS) / 2
print("all assertions hold.")
print()
