---
published: false
---

# 1.04 Availability is a service level, not a letter - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Write latency 2.577 ms / 388.0 tps at `nodes=0`, 4.410 ms / 226.8 tps for PostgreSQL synchronous replication to two standbys, 18.257 ms / 54.8 tps at `nodes=half` | **tested** - cluster test 3, 2026-09-14, three-node lab, c=1, write-only, 0.75 ms RTT |
| The same figures per TFLOP: 1,783 at `nodes=0`, 1,042 for synchronous replication, 252 at `nodes=half` | **derived** against one node's `peak_tflops = 0.2176` capacity index, defined with its limits in Chapter 01 |
| Three writable nodes at 388 tps against one writable node at 227 tps; what `nodes=0` gives up is read freshness on the peers, not write safety | **tested** - same round, finding 3, in the report's own words |
| The synchronous-replication baseline has both standbys flush WAL to disk before the primary returns | **tested** - same round's baseline section, with the `fsync`, `full_page_writes`, `synchronous_commit` and `synchronous_standby_names` settings recorded |
| No dedicated master, and nothing to promote when a node disappears | **shipped** - the architecture Part 1 documents; arbitration is Chapter 12, membership Chapter 13 |
| A minority partition refuses writes to majority-configured tables | **shipped**, and the behaviour the Jepsen checks exercise; the mechanism is Chapter 16 and Chapter 24 |
| Asynchronous replication with automatic promotion can lose acknowledged transactions | **established** - documented PostgreSQL semantics, not a defect and not specific to any product |
| Error-budget figures (43.2 min, 21.6 min, 4.32 min per 30-day month) | **arithmetic** - 43,200 minutes in a 30-day month |
| Human response-time thresholds of 0.1 s, 1 s and 10 s | **literature** - Miller 1968, Card et al. 1991, Nielsen 1993 |
| One extra wait is preferable to a surfaced error | **asserted** - the author's position. The ambiguity argument that supports it is a property of network failures and is not in dispute; the preference itself is a design judgement, and the SLA arithmetic shows it is affordable |
| A bounded automatic retry is safe because duplicates are refused rather than merged | **shipped** for the refusal (Chapter 03, Chapter 16); the retry belongs to the client and is **not built** as a supplied library - it is the application's to implement |
| The service level attaches to the class of request, not to the database: hour-long analytical and maintenance transactions coexist with a millisecond user-facing path | **asserted** - the author's position, and the organising idea of the table below rather than a measured property |
| Analytical reads take no part in the write path, being served from stabilised data with a declared stability window | **design** as of this writing - the mechanism is Chapter 28's and Part 2's, and its planning document is still a design document. Until it ships, the separation rests on routing discipline rather than on enforcement |
| Changing the shape of the data under load never stops writers | **tested** - the reshape protocol is one of the scenarios in the 100 live topology checks; Chapter 22 |
| A long-running transaction that does take the user-facing path breaks the SLA by itself | **established** - it follows from holding a boundary open, and it is the reason the class is enforced by routing rather than promised by configuration |
