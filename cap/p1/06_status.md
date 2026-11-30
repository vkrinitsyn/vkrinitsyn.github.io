---
published: false
---

# 1.06 Transactions are not about money - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A transaction buys three separable things: atomicity across rows, isolation from a concurrent writer, and a durable point of no return | **established** - the standard account, in the literature and in PostgreSQL's own documentation; this chapter restates it rather than discovering it |
| "We are not a bank" is a category error, and the bank is the easy case | **asserted** - the author's position. The comparison of rows touched, invariant type, external side effects and available repair is an argument, not a measurement |
| Most invariants a business depends on contain no amount, and unenforced non-money invariants return as money problems | **asserted**, and offered as claim 5 applied to this chapter's subject |
| A durable point of no return is a built mechanism, hard to build, and four severe findings in this system were failures of exactly that mechanism | **tested** - findings 20, 22, 25 and 26 of the published Jepsen record, each reproduced under synthetic faults, each fixed and retested. Published by the project, including the ones that look bad |
| None of those findings involved money: the workloads were a list append and a read-write register | **recorded** - the workload names are in the published test matrix, and this is the chapter's evidence rather than its illustration |
| The decision must be reconciled with the transaction's actual state against the database, by name - not with a process's memory of it | **shipped** - the fixes for those four findings, each retested in the matrix that follows them |
| Isolation is the purchase most often given away unnoticed, because its absence looks like a correct result | **asserted**, with the mechanism in chapter 03 and the arbiter argument there |
| Removing the transaction requires building five mechanisms: an intent log, a recovery process, idempotency keys, a reconciler and an alerting path | **asserted** as an enumeration. It is the author's account of what these migrations actually cost, not a measured comparison of two implementations |
| Aggregation, best-effort ingest and idempotent cache fill genuinely do not need a transaction | **derived** from chapter 08's rule, which is the test all three fail |
| A single-row write with no cross-row invariant, and an append-only log with no deciding reader, are where this chapter's argument does not reach | **asserted**, and offered as its limit |
