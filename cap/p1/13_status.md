---
published: false
---

# 1.13 Roster, membership, rank - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| Membership is a written list: a node is a member because a row says so, and unreachability never removes the row | **shipped** |
| The roster is configuration module N, one row per node as `<uuid> = host:port[;mac;descr]`, and only the leader writes it | **shipped** |
| Retirement is a deleted row and takes effect at once: no drain interval and no tombstone | **shipped** |
| An election needs a strict majority of the roster counting the candidate, so a minority cannot elect | **shipped** |
| A cold start is the other way in: every node carries the full server list, dials the others and runs the first election from startup, with no admission at all | **shipped** |
| A cold start's term is the next above the highest any participant holds - its own, the terms it holds data of, and every term its members named in the last ping round | **shipped**, after the run that saw term 9's subterm numbers issued twice |
| `min_cluster_size` is the cold-start election's floor and is not on the write path; it also refuses a pause, refuses a zone split and governs single-node mode | **shipped** - from the audit of what reads that field |
| A floor of 2 on a cluster of five therefore lets two nodes bring the cluster up, which the majority rule alone would refuse | **derived** from the two rows above |
| The key, the approval that makes a key eligibility, and the signature on a joining node's traffic are the security part's mechanism, and a cold start's members are never asked for them | **shipped** - stated here only as a boundary; Part 3 carries it |
| A node whose state is unresolved counts in the majority denominator, not out of it | **shipped**, after Jepsen finding 46 |
| A write's parties come from the per-table level and each node's state, not from the roster alone | **shipped** |
| Today the party count treats any peer not marked unreachable or in collision as up, with the total taken from the peer-list length, so a Spare still copying is counted as up | **shipped** - and named here as the gap between the code and the design |
| Taking parties from the nodes actually in a state to apply, with a joining node outside every write's count until it follows, is specified | **design** - no code written |
| A write to a table a node has not finished copying blocks for a bounded period and then returns for retry | **shipped** |
| A node pulls its missing writes whatever its own state | **shipped**, after Jepsen finding 24 |
| Spare is one state with three ways in - joining, falling behind, asked for - and one way out, the leader's grant | **shipped** |
| A Spare is not counted for quorum: it does not vote and writes do not wait for it | **shipped** |
| A node that wants to pause needs the leader's grant, and `force` overrides it | **shipped** |
| Admission is at half the lag budget and demotion past the whole of it, as hysteresis against flapping | **shipped** |
| A node's age is measured by the leader from its own ring of closed subterms, not estimated by the node | **shipped** |
| Each ping carries position, state and `rank`, and the leader's answer names the current Backup and Reserve | **shipped** |
| `rank` ships frozen and the live computation sits behind two gates that default off, so membership decisions are made on position and state | **shipped** for the frozen field; the live computation is **built, both gates default off, not in a release** |
| A joining node lands in module J as Unconfirmed and waits for an operator's approval, which writes the roster row and the key | **shipped** |
| The minimum cluster size is a cluster fact in the configuration rather than an image default, so two halves of a split cannot each seed a majority | **shipped**, after Jepsen finding 11 |
| At the `all` level every node in the roster counts, including one that is restarting | **shipped**, after Jepsen finding 8 |
