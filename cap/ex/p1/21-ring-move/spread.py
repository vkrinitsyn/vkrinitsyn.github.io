#!/usr/bin/env python3
# 21-ring-move/spread.py - "it spreads evenly without a coordinator", measured
# four ways, with a control.
#
# Simulated: FNV-1a and rendezvous hashing, written out, run over two key
# distributions of ten thousand keys each. No cluster, no database. The output
# below is this file's real output.
#
# The chapter says two things about this hash, and only the first is examined
# anywhere in this book:
#
#   The ring uses a hand-written FNV-1a hash rather than the standard library's
#   default hasher, because the standard library makes no guarantee that its
#   default hash produces the same value across releases - and a hash whose
#   output crosses a process boundary is a wire format.
#
#   It spreads evenly without a coordinator and it rebalances minimally.
#
# The first is right and the reasoning generalises. The second is a property of
# the function, and a function has to be specified before anybody can say
# whether it has that property. "FNV-1a over the key and the live nodes" is not
# a specification: it leaves open which input goes first and whether the output
# is mixed before it is compared, and those are not style questions.
#
# Four constructions, two key sets, one control.
#
#   Run: python3 spread.py

import hashlib

NODES = ["n1", "n2", "n3", "n4", "n5", "n6"]
FNV_OFFSET = 0xcbf29ce484222325
FNV_PRIME = 0x100000001b3
MASK = (1 << 64) - 1


def fnv1a(data):
    h = FNV_OFFSET
    for b in data.encode("utf-8"):
        h ^= b
        h = (h * FNV_PRIME) & MASK
    return h


def finalize(x):
    """One mixing step - two multiplies and three shifts, the same shape as
    any 64-bit finalizer."""
    x = ((x ^ (x >> 30)) * 0xbf58476d1ce4e5b9) & MASK
    x = ((x ^ (x >> 27)) * 0x94d049bb133111eb) & MASK
    return x ^ (x >> 31)


def sha(data):
    """The control: a hash nobody doubts the distribution of. Far too slow
    for a placement ring, which is the reason FNV-1a is there."""
    return int.from_bytes(hashlib.sha256(data.encode("utf-8")).digest()[:8],
                          "big")


SCORERS = [
    ("the node last", lambda k, n: fnv1a(k + "\x00" + n), "FNV-1a"),
    ("the node first", lambda k, n: fnv1a(n + "\x00" + k), "FNV-1a"),
    ("two hashes, xor", lambda k, n: fnv1a(k) ^ fnv1a(n), "FNV-1a"),
    ("the node last, mixed", lambda k, n: finalize(fnv1a(k + "\x00" + n)),
     "FNV-1a + a finalizer"),
    ("SHA-256, the control", lambda k, n: sha(k + "\x00" + n), "SHA-256"),
]

SEQUENTIAL = ["k%05d" % i for i in range(10000)]
# Keys with no visible order to them, built from this file's own hash so the
# set is reproducible without a random seed.
SCATTERED = ["%08x-%d" % (fnv1a("x%d" % i) & 0xffffffff, i % 97)
             for i in range(10000)]
KEYSETS = [("sequential, k00000 up", SEQUENTIAL),
           ("scattered, no visible order", SCATTERED)]


def spread(scorer, keys):
    counts = dict((n, 0) for n in NODES)
    for k in keys:
        best, best_s = None, -1
        for n in NODES:
            s = scorer(k, n)
            if s > best_s or (s == best_s and n < best):
                best, best_s = n, s
        counts[best] += 1
    return counts


bar = "=" * 76
print()
print(bar)
print("1. four constructions of one sentence")
print(bar)
print()
print("Each row is a way of reading \"rendezvous hashing over the key and the")
print("live nodes\" with a hand-written FNV-1a. Ten thousand keys, six nodes,")
print("so an even spread is 1667 keys each and a perfect ratio is 1.00:")
print()
results = {}
for kname, keys in KEYSETS:
    print("  %s" % kname)
    print("  %-24s %8s %8s %8s %8s"
          % ("construction", "lowest", "highest", "ratio", "hash"))
    print("  " + "-" * 68)
    for label, fn, hname in SCORERS:
        c = spread(fn, keys)
        lo, hi = min(c.values()), max(c.values())
        results[(kname, label)] = (lo, hi, float(hi) / lo)
        print("  %-24s %8d %8d %8.2f %8s"
              % (label, lo, hi, float(hi) / lo,
                 "control" if "control" in label else ""))
    print()
print("  The control is the line that makes the rest readable. A hash with a")
print("  distribution nobody doubts gives about 1.08 on both key sets, which")
print("  is the sampling noise of ten thousand keys over six nodes and not a")
print("  property of anything. Every ratio above that is the construction.")

print()
print(bar)
print("2. what each row is")
print(bar)
print()
print("**The node last.** The obvious reading, and it spreads about two to")
print("one on both key sets. FNV-1a builds its state left to right and the")
print("final multiply is by a constant near 2^40, so the top bits of the")
print("output are carried almost entirely by the start of the input. With the")
print("node name at the end, all six candidates for one key share their high")
print("bits, and the comparison that decides the owner falls through to the")
print("low ones - where a one-byte difference does not reach far enough.")
print()
print("**The node first.** Better on scattered keys (%.2f) and no better on"
      % results[("scattered, no visible order", "the node first")][2])
print("sequential ones (%.2f). Same mechanism from the other side: now the"
      % results[("sequential, k00000 up", "the node first")][2])
print("node name carries the high bits, so for a fixed key the ordering of")
print("the six scores is largely fixed too, and one node wins far more often")
print("than its share - until the keys themselves vary enough to disturb it.")
print("Which is the worst of the four to ship: it looks correct in a test")
print("written with realistic-looking keys and skews on a table whose primary")
print("key is a sequence, and a sequence is the commonest key there is.")
print()
print("**Two hashes, exclusive-or.** The tidiest-looking of the four and the")
print("worst measured: %.2f and %.2f. XOR of two values preserves the"
      % (results[("sequential, k00000 up", "two hashes, xor")][2],
         results[("scattered, no visible order", "two hashes, xor")][2]))
print("structure in both of them rather than destroying it, so the node's own")
print("hash dominates every comparison it is part of.")
print()
print("**The node last, mixed.** The same FNV-1a with one finalizer -")
print("two multiplies and three shifts - and it lands on the control: %.2f"
      % results[("sequential, k00000 up", "the node last, mixed")][2])
print("and %.2f. So the fix is not a different hash, not a slower one, and"
      % results[("scattered, no visible order", "the node last, mixed")][2])
print("not a coordinator. It is one line, and the chapter's reason for")
print("hand-writing the hash is untouched by it: a finalizer written down is")
print("as version-stable as the loop above it.")

print()
print(bar)
print("3. why no test would have caught this")
print(bar)
print()
print("The chapter names one unit test, and its name is the minimal-movement")
print("property: removing a node moves only the keys that node owned.")
print("ring.py part 1 verifies that property for two of the constructions")
print("above and it holds for both, exactly, with nothing moving elsewhere.")
print()
print("  %-34s %-18s %s" % ("property", "needs", "tested"))
print("  " + "-" * 70)
print("  %-34s %-18s %s" % ("removing a node moves only its keys",
                            "determinism", "yes, by name"))
print("  %-34s %-18s %s" % ("the spread is even",
                            "good mixing", "no"))
print()
print("  Those are different properties of the same function, and only one of")
print("  them is asserted anywhere. A ring built on any of the three unmixed")
print("  constructions above passes the test that exists, spreads two to four")
print("  to one, and says nothing about it - and because the ring is also the")
print("  durability rule, that skew is where the rows are. ring.py part 3 is")
print("  that number: one mixing step moves the worst single-node loss by")
print("  about eight points of the table.")
print()
print("  Which is the general form of the chapter's own rule, one step")
print("  further on. A hash whose output crosses a process boundary is a wire")
print("  format; and a wire format is not specified by naming the function.")
print("  The construction is part of the format: which input goes first, what")
print("  separates them, and whether the result is mixed before anybody")
print("  compares it. Two builds that agree on \"FNV-1a over the key and the")
print("  node\" can still disagree about every owner, which is the failure the")
print("  chapter describes - and two builds that agree completely can still")
print("  put a quarter of the table on one machine.")

print()
print(bar)
print("4. what this cannot show")
print(bar)
print()
print("* Which construction the product uses. The chapter names the hash and")
print("  the algorithm and not the arrangement, so this file measures four")
print("  readings of one sentence rather than reporting on the build. If the")
print("  shipped construction includes a finalizer, the fourth row is the")
print("  measurement of it and the first three are the argument for recording")
print("  that fact in the design.")
print("* Nothing here is the product's code, and nothing is timed. The cost")
print("  of the finalizer is two multiplies and three shifts per score, which")
print("  is a real cost in a hot path and is not measured here either.")
print("* Two key sets are not a survey. Sequential integers and scattered")
print("  hexadecimal are the two shapes a primary key usually has; composite")
print("  keys, timestamps, tenant prefixes and natural keys are not measured")
print("  anywhere in this book.")
print("* Six nodes. The skew of an unmixed construction over sixty nodes is")
print("  not measured, and there is no reason from the mechanism to expect it")
print("  to improve.")
print("* The explanations in part 2 are this file's reading of why FNV-1a")
print("  behaves this way. The numbers are measurements; the mechanism")
print("  described beside them is an argument, and a reader who wants it")
print("  settled should vary the separator, the key length and the node name")
print("  length and watch the ratio move.")
print("* And the spread is not the only thing a placement hash has to get")
print("  right. Two nodes computing it differently is the failure the chapter")
print("  leads with, and it needs two builds to demonstrate.")
print()

# --- assertions ------------------------------------------------------------
CTL = "SHA-256, the control"
MIX = "the node last, mixed"
for kname, _keys in KEYSETS:
    # the control is close to even on both key sets
    assert results[(kname, CTL)][2] < 1.15, results[(kname, CTL)]
    # the finalizer lands on the control
    assert results[(kname, MIX)][2] < 1.15, results[(kname, MIX)]
    # and the unmixed constructions do not
    assert results[(kname, "the node last")][2] > 1.5
    assert results[(kname, "two hashes, xor")][2] > 3.0
# the node-first construction is the one whose verdict depends on the keys
assert results[("sequential, k00000 up", "the node first")][2] > 2.0
assert results[("scattered, no visible order", "the node first")][2] < 1.2
print("all assertions hold.")
print()
