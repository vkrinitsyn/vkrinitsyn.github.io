---
published: false
---

# 1.12 No single entry point: RAFT, terms, subterms - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Every node accepts writes; no node is the entry point, and a write goes from the node that took it to the nodes holding the table | **shipped** |
| A term is a leadership epoch, incremented at election, and a message carrying an old term is refused on the term alone | **shipped** |
| A subterm **is** a cluster transaction: the pair of the term it was issued in and the subterm inside it names that transaction across the cluster, so a node's position, a term's write-ahead log and the apply order are all expressed in subterms | **shipped** - the project's own reports speak of subterms as the thing that is ordered, applied, closed and counted |
| A term ends not only with its leader: it holds at most 131,070 subterms, and a new term opens when one fills | **shipped** - a constant, not a setting; the term's log file carries its lowest and highest subterm |
| A term is also limited by elapsed time | **asserted** - the author's statement; no document read for this book states it |
| The apply order is `(term, subterm, version)`, the third number separating the statements inside one transaction, so a sequence on one key lands last-writer-wins | **shipped** as the order; `version`'s meaning as the per-statement number is **asserted** and queued for the author |
| A subterm is the unit of the data version, which with sequential consistency off is a per-term list - complete, missing, least, last - rather than a number | **shipped**; the observer's side of it is chapter 15's and the field is chapter 16's |
| A transaction takes a subterm at its first statement, and every node applies transactions in subterm order | **shipped** |
| A write arriving with a lower subterm after a higher one committed is refused `40001` and retried with a higher subterm | **shipped** |
| The subterm counter is one increment on one leader behind a serialized call, consulted per write statement, and it is a global serialization point | **shipped**, and stated here as the design's real ceiling |
| Per-scope terms, so unrelated shards do not queue behind one counter, are specified and decided | **design** - no code written, and the product overview's "no global serialization bottleneck" describes this, not the current code |
| The checkin costs about 2,500 µs against a remote leader, about 650 µs with an HPC lease, and 120-270 µs when the leader is local | **measured** - the three-node rig, per-stage timings, with the rig's capacity index and configuration stated in chapter 14 |
| The HPC lease hands out a block of subterms locally, turning a round trip per statement into a local increment | **shipped** |
| The leader's load tracks statement count and not data volume - and with a lease block in hand, fewer consultations than statements - because it holds numbers and not rows | **derived** from the two above: the consultation is per statement, a lease amortises even that, and the payload does not pass through the leader |
| An election needs a strict majority of the roster, counting the candidate, and a node never drops unreachable peers from the roster list, so a minority cannot elect | **shipped** |
| A voter refuses a candidate whose position is behind its own | **shipped**, after Jepsen finding 36 |
| Leadership can be moved deliberately while the current leader is still serving: the cluster agrees on the successor, then the term advances, with no dropped connections | **shipped** - one operator command, which forces an election on the target or sends it a promote request; **measured** 2026-09-14, issued from a third node, all three nodes agreeing within 12 seconds and staying stable. Chapter 18 carries the mechanism and the defect that had to be fixed first; the handover is unmeasured under load |
| The leader names a Backup and a Reserve on each ping tick, every node learns both from the election confirm and from each ping, and the Backup's Takeover is granted only on four conditions, a majority of grants making it leader at once | **built** 2026-11-21 and unit-tested, with the failover topology and the Jepsen runs the nightly's |
| A satisfied voter grants the Takeover at once - no bouncing guard, no rank, no ordering of candidates - and the switch reaches each follower on its confirm rather than at the next tick, the view from outside moving at the same moment for one load | **built**, with the same status as the row above |
| A leader that lost only its link to the Backup keeps its term, because the majority still hears it and refuses the Takeover | **derived** from those four conditions, and the source states the same conclusion; the built status above applies |
| Seven term and vote failures - 42, 36, 13, 4, 44, 33, 46, 11 - were found by the Jepsen suite, and every one is fixed and retested | **recorded** - the project's own published findings |
| Of 51 findings, 24 are severe and none critical, where severe means the damage stays inside one row or one node | **recorded** - the suite's own classification |
| `rank` rides on every ping and the election path reads it, but a node never updates its own, so a frozen value ships and the veto never fires | **shipped**, and named here as a hook rather than a number |
| Live rank, and ordering the two-phase commit's parties by it, are built behind two configuration gates | **built, both gates default off, not in a release** |
