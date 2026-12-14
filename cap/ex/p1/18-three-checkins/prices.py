#!/usr/bin/env python3
# 18-three-checkins/prices.py - what the three check-in prices do and do not
# explain.
#
# Simulated: arithmetic over figures the book already publishes. No database,
# no cluster, no network. Run it and the output below is what you get.
#
# The chapter publishes three leader placements with a transaction total, a
# throughput and a check-in cost each, and then warns that "only one column
# travels" between its two measurement sessions. That warning is right, and
# this file finds a second reason for it that the chapter does not state: the
# three rows cannot all be explained by their check-in column, and the gap has
# a size.
#
#   Run: python3 prices.py

# --- session A: three leader placements, one rig, one session ---------------
# yt-cluster-lite/tests/cluster-test2.md appendix, via chapter 18's table.
# Three nodes 0.75 ms apart, commit level half, statement cache of ten at
# 98.4%, load generated on node1 - the node that originates every write.

PLACEMENTS = [
    # label                      tx_ms    tps   checkin_us
    ("remote leader, no lease",  23.07,   43.3,      2500),
    ("remote leader, with lease", 20.77,  48.2,       650),
    ("local leader (node1)",      16.14,  62.0,       212),
]
SHORT = ["remote", "lease", "local"]

# --- the other figures this file leans on -----------------------------------

PUB_GAIN_VS_REMOTE = 43.0      # chapter 18: "+43%" on throughput
PUB_GAIN_VS_LEASE = 29.0       # chapter 18: "+29%"
PUB_SHARE_REMOTE = 18.0        # chapter 18: 18% of PostgreSQL's sync rep
PUB_SHARE_LOCAL = 26.0         # chapter 18: 26% of the same

PG_SYNC_TPS = 226.8            # chapter 01, PostgreSQL sync rep to 2 standbys
PG_SYNC_MS = 4.410             # the same row

SESSION_B_HALF = 18.257        # chapter 18 / 14, local leader, commit half
SESSION_B_ZERO = 2.577         # the same session, nodes=0
SESSION_B_TRIPS = 13.6         # "about 13.6 ms of the 18.3" in four trips

# chapter 14's stage table, check-in column only, ms per write statement
ST_CHECKIN_ZERO = 0.12         # nodes=0
ST_CHECKIN_LOCAL = 0.27        # half, leader local
ST_CHECKIN_REMOTE = 2.50       # half, leader remote

CH12_LOW, CH12_HIGH = 120, 270  # chapter 12's range for a local counter, us

HOP_MS = 1.46                  # chapter 01: one hop's transport
HOP_WIRE = 0.76
HOP_STACK = 0.70

bar = "-" * 74


def pct(a, b):
    return (a / b - 1.0) * 100.0


print()
print("=" * 74)
print("1. the two columns that are each other")
print("=" * 74)
print()
print("A latency column and a throughput column measured in the same run are")
print("the same number twice. If they are, 1000 / ms is tps, and the check")
print("costs nothing to make.")
print()
print("  %-26s %9s %9s %9s %8s" % ("placement", "tx ms", "tps", "1000/ms",
                                   "diff"))
print("  " + bar[:66])
worst = 0.0
for label, ms, tps, _ in PLACEMENTS:
    derived = 1000.0 / ms
    d = abs(pct(derived, tps))
    worst = max(worst, d)
    print("  %-26s %9.2f %9.1f %9.2f %7.2f%%" % (label, ms, tps, derived, d))
print()
print("  worst disagreement: %.2f%%" % worst)
print()
print("  So the two columns come from one run and not from two. That is worth")
print("  one line because chapter 17's own cross-check on chapter 01 found")
print("  the same thing (1000 / 2.577 = 388.05 against a published 388.0),")
print("  and two tables built the same way are easier to trust together.")

print()
print("=" * 74)
print("2. the published gains")
print("=" * 74)
print()
remote_tps = PLACEMENTS[0][2]
lease_tps = PLACEMENTS[1][2]
local_tps = PLACEMENTS[2][2]
g_remote = pct(local_tps, remote_tps)
g_lease = pct(local_tps, lease_tps)
print("  local vs remote   %6.1f -> %6.1f tps   %+6.1f%%  published %+.0f%%"
      % (remote_tps, local_tps, g_remote, PUB_GAIN_VS_REMOTE))
print("  local vs lease    %6.1f -> %6.1f tps   %+6.1f%%  published %+.0f%%"
      % (lease_tps, local_tps, g_lease, PUB_GAIN_VS_LEASE))
print()
print("  Both reproduce to the rounding. Nothing surprising, which is the")
print("  point: this is the part of the chapter that is arithmetic.")

print()
print("=" * 74)
print("3. which PostgreSQL the percentages are against")
print("=" * 74)
print()
print("The chapter says the move takes the cluster from 18% to 26% of")
print("PostgreSQL's own synchronous-replication throughput. It does not say")
print("which PostgreSQL. Solving for it twice should give one number.")
print()
implied_remote = remote_tps / (PUB_SHARE_REMOTE / 100.0)
implied_local = local_tps / (PUB_SHARE_LOCAL / 100.0)
implied = (implied_remote + implied_local) / 2.0
print("  from 18%% and %.1f tps:   %7.1f tps" % (remote_tps, implied_remote))
print("  from 26%% and %.1f tps:   %7.1f tps" % (local_tps, implied_local))
print("  mean                      %7.1f tps  (spread %.1f%%)"
      % (implied, abs(pct(implied_remote, implied_local))))
print()
print("  chapter 01's measured PostgreSQL sync rep to two standbys:")
print("                            %7.1f tps  at %.3f ms" % (PG_SYNC_TPS,
                                                             PG_SYNC_MS))
print("  session A's own baseline is %+.1f%% of that." % pct(implied,
                                                             PG_SYNC_TPS))
print()
print("  Two consequences, one reassuring and one practical.")
print()
print("  Reassuring: two independent sessions measured the same PostgreSQL")
print("  configuration within 6%, which for this book is agreement.")
print()
print("  Practical: a reader who divides by chapter 01's number instead gets")
print("  %.0f%% and %.0f%%, not 18%% and 26%%:"
      % (remote_tps / PG_SYNC_TPS * 100.0, local_tps / PG_SYNC_TPS * 100.0))
print("    %.1f / %.1f = %.1f%%" % (remote_tps, PG_SYNC_TPS,
                                    remote_tps / PG_SYNC_TPS * 100.0))
print("    %.1f / %.1f = %.1f%%" % (local_tps, PG_SYNC_TPS,
                                    local_tps / PG_SYNC_TPS * 100.0))
print("  The percentages are session A's, against session A's baseline. They")
print("  are not a figure to carry to another rig.")

print()
print("=" * 74)
print("4. the model that does not fit - and this is the finding")
print("=" * 74)
print()
print("The check-in happens once per WRITE STATEMENT. So if the leader move")
print("changes nothing but the check-in, then for a transaction of s write")
print("statements")
print()
print("    total = fixed + s * checkin")
print()
print("and any two rows give s. Three rows give three estimates of one")
print("number, which is a test rather than a calculation.")
print()
print("  %-34s %8s %10s %8s" % ("pair", "d total", "d checkin", "implies s"))
print("  " + bar[:64])
pairs = []
for i in range(len(PLACEMENTS)):
    for j in range(i + 1, len(PLACEMENTS)):
        li, msi, _, ci = PLACEMENTS[i]
        lj, msj, _, cj = PLACEMENTS[j]
        dt = msi - msj
        dc = (ci - cj) / 1000.0
        s = dt / dc
        pairs.append((li, lj, dt, dc, s))
        print("  %-34s %8.2f %10.3f %8.2f"
              % (SHORT[i] + " -> " + SHORT[j], dt, dc, s))
print()
svals = [p[4] for p in pairs]
print("  three estimates of one quantity: %.2f, %.2f, %.2f"
      % tuple(svals))
print("  ratio of largest to smallest:    %.1fx" % (max(svals) / min(svals)))
print()
print("  An 8x disagreement is not noise. The model is wrong, and the way it")
print("  is wrong says something:")
print()
print("  * The LEASE row saves less of the transaction than its check-in")
print("    column suggests. A lease is not free - it is granted, it is")
print("    acknowledged in the background, and every write is checked")
print("    against what it covers. The check-in falls to %.0f%% of remote"
      % (PLACEMENTS[1][3] / PLACEMENTS[0][3] * 100.0))
print("    and the transaction falls by %.1f%%." % abs(pct(PLACEMENTS[1][1],
                                                          PLACEMENTS[0][1])))
print("  * The LOCAL LEADER row saves more. Going lease -> local would need")
print("    a %.1f-statement transaction to be check-in alone." % svals[2])
print()
widest = max(pairs, key=lambda p: p[3])
s_est = widest[4]
assert widest[0].startswith("remote leader, no lease") and "local" in widest[1]
print("  Take the widest pair - remote to local, the largest signal - as the")
print("  estimate: s = %.2f, so about three write statements, which is what" % s_est)
print("  a transaction that posts to two tables and stamps a third looks")
print("  like. Then the lease -> local gain splits:")
print()
dt23 = pairs[2][2]
explained = s_est * pairs[2][3]
residual = dt23 - explained
print("    measured gain                     %6.2f ms" % dt23)
print("    explained by the check-in         %6.2f ms  (%.2f x %.3f)"
      % (explained, s_est, pairs[2][3]))
print("    residual                          %6.2f ms  (%.0f%% of the gain)"
      % (residual, residual / dt23 * 100.0))
print()
print("  %.2f ms of the local leader's win is not the check-in." % residual)
print("  Session B accounts for %.1f ms of an %.3f ms transaction as four"
      % (SESSION_B_TRIPS, SESSION_B_HALF))
print("  remote round trips - two fan-outs, a prepare and a commit - so there")
print("  is room for it there: the residual is %.0f%% of that %.1f ms."
      % (residual / SESSION_B_TRIPS * 100.0, SESSION_B_TRIPS))
print()
print("  What is NOT claimed: that the residual IS part of those four trips.")
print("  The leader is also a party member, so a local leader plausibly makes")
print("  part of a fan-out, a prepare or a commit in-process - but nothing")
print("  published says so, and the two sessions are different runs. This is")
print("  a residual with a size and a plausible home, not a mechanism.")

print()
print("=" * 74)
print("5. what is left to win on the check-in")
print("=" * 74)
print()
local_ms = PLACEMENTS[2][1]
local_ci = PLACEMENTS[2][3] / 1000.0
ci_total = s_est * local_ci
free_ms = local_ms - ci_total
print("  With the leader local the check-in costs %.3f ms per statement," % local_ci)
print("  so %.2f statements cost %.3f ms of a %.2f ms transaction: %.1f%%."
      % (s_est, ci_total, local_ms, ci_total / local_ms * 100.0))
print()
print("  A free check-in - not a faster one, a free one - would give:")
print("    %.2f ms -> %.2f ms,  %.1f -> %.1f tps,  %+.1f%%"
      % (local_ms, free_ms, local_tps, 1000.0 / free_ms,
         pct(1000.0 / free_ms, local_tps)))
print()
print("  That is the whole remaining budget on this axis. The check-in is")
print("  finished as a target once the leader is local, which is the")
print("  chapter's own closing point - nothing here removes the four round")
print("  trips - with a number attached: %+.1f%% is the ceiling."
      % pct(1000.0 / free_ms, local_tps))
print()
print("  For comparison, the configuration that removes the round trips")
print("  rather than the check-in:")
print("    %.3f ms -> %.3f ms,  %+.0f%%   (half -> nodes=0, session B)"
      % (SESSION_B_HALF, SESSION_B_ZERO,
         pct(1000.0 / SESSION_B_ZERO, 1000.0 / SESSION_B_HALF)))
print("  which chapter 16 insists is a different guarantee and not a")
print("  speedup. The two lines above are the chapter's argument in one")
print("  screen: %+.1f%% from tuning, %+.0f%% from changing the promise."
      % (pct(1000.0 / free_ms, local_tps),
         pct(1000.0 / SESSION_B_ZERO, 1000.0 / SESSION_B_HALF)))

print()
print("=" * 74)
print("6. three documents on the cost of one counter")
print("=" * 74)
print()
print("The check-in column is the one the chapter says travels between")
print("sessions. It does, and further than the chapter claims.")
print()
print("  remote leader, chapter 14's stage table   %6.2f ms" % ST_CHECKIN_REMOTE)
print("  remote leader, session A                  %6.2f ms"
      % (PLACEMENTS[0][3] / 1000.0))
print("  -> the same figure, from two documents.")
print()
print("  And the local case, where the range comes from:")
print("    chapter 14, nodes=0                     %4.0f us" % (ST_CHECKIN_ZERO * 1000))
print("    chapter 14, half with a local leader    %4.0f us" % (ST_CHECKIN_LOCAL * 1000))
print("    chapter 12's published range            %4.0f-%.0f us"
      % (CH12_LOW, CH12_HIGH))
print("    session A, local leader                 %4.0f us" % PLACEMENTS[2][3])
print()
print("  Chapter 12's range IS chapter 14's two local figures, endpoint for")
print("  endpoint. Session A's independent %d us lands %.0f%% of the way up"
      % (PLACEMENTS[2][3],
         (PLACEMENTS[2][3] - CH12_LOW) / (CH12_HIGH - CH12_LOW) * 100.0))
print("  it. So a local check-in is a %d-%d us band and not a figure, and" % (CH12_LOW, CH12_HIGH))
print("  the band is wide because the quantity really does vary that much -")
print("  the same counter costs more at `half` than at `nodes=0` on the same")
print("  node, which is the party's bookkeeping and not the counter.")
print()
print("  The remote check-in against a bare hop:")
print("    chapter 01, one hop's transport           %.2f ms"
      % HOP_MS)
print("      of which wire %.2f, async stack %.2f" % (HOP_WIRE, HOP_STACK))
print("    the remote check-in                       %.2f ms" % ST_CHECKIN_REMOTE)
print("    difference                                %.2f ms"
      % (ST_CHECKIN_REMOTE - HOP_MS))
print()
print("  So %.0f%% of a remote check-in is not the round trip. Chapter 18's"
      % ((ST_CHECKIN_REMOTE - HOP_MS) / ST_CHECKIN_REMOTE * 100.0))
print("  rig has %.2f ms between nodes, close to chapter 01's %.2f ms wire,"
      % (0.75, HOP_WIRE))
print("  and the remaining %.2f ms is the leader's own work and whatever"
      % (ST_CHECKIN_REMOTE - HOP_MS))
print("  queues in front of it. Buying a faster network buys the %.2f."
      % HOP_WIRE)

print()
print("=" * 74)
print("7. what to measure to settle part 4")
print("=" * 74)
print()
print("One run would close it, and measure.sh beside this file is that run:")
print("the three placements again, on one rig, in one session, with the")
print("statement count SET rather than solved for - one, two and three write")
print("statements, nine points, a line through each placement's three.")
print()
print("  the slope      is the per-statement cost, and the check-in is in it")
print("  the intercept  is the per-transaction cost, and it is not")
print()
print("So the residual becomes a yes or a no rather than an inference:")
print()
print("  intercept flat across the three placements")
print("        the %.2f ms was an artifact of comparing two sessions, and the"
      % residual)
print("        check-in column explains the published table once s is known")
print("  intercept falls when the leader becomes local")
print("        a local leader is cheapening something charged once per")
print("        transaction - a fan-out, a prepare or a commit becoming an")
print("        in-process call - and the chapter is understating its own")
print("        best lever: it sells the move as a cheaper check-in, and it")
print("        would also be a cheaper commit")
print()
print("Until then the chapter is right to publish the check-in column and")
print("warn about the totals - and the warning is stronger than it looks,")
print("because the totals do not merely come from different runs, they are")
print("mutually inconsistent under the model the check-in column invites.")
print()

# --- assertions: the arithmetic above is not decoration ---------------------
for label, ms, tps, _ in PLACEMENTS:
    assert abs(pct(1000.0 / ms, tps)) < 0.25, (label, ms, tps)
assert abs(g_remote - PUB_GAIN_VS_REMOTE) < 1.0, g_remote
assert abs(g_lease - PUB_GAIN_VS_LEASE) < 1.0, g_lease
assert abs(pct(implied, PG_SYNC_TPS)) < 6.0, implied
assert max(svals) / min(svals) > 3.0, svals
assert residual > 3.0, residual
assert CH12_LOW <= PLACEMENTS[2][3] <= CH12_HIGH, PLACEMENTS[2][3]
assert ST_CHECKIN_ZERO * 1000 == CH12_LOW and ST_CHECKIN_LOCAL * 1000 == CH12_HIGH
assert pct(1000.0 / free_ms, local_tps) < 5.0
print("all assertions hold.")
print()
