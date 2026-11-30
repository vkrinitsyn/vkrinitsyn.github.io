---
published: false
---

# 1.10 Not in the application - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| The rule that leaves the database is rewritten as infrastructure - a router, a dual write, a saga, an outbox or a reconciliation job | **asserted** - claim 7, and the organising sentence of this chapter |
| No sequence of two independent commits is atomic, so a dual write has no window in which both writes are known to have happened | **established** - this is what distributed atomic commit exists for; chapter 24 states when 2PC is required |
| Compensation is not rollback: between a step and its compensation the wrong state was visible and may have been acted on | **established**, and the same failure chapter 03 defines consistency to prevent |
| The outbox is correct, and it is correct because the part that must be atomic is a row in the same transaction | **established** - the pattern's own published rationale, and the reason it is on this list as the exception |
| Each substitute is written once per service, differently each time, and is correct only under assumptions that are not recorded | **asserted**, as the practitioner's observation this chapter is built on, with chapter 07's reviewability argument behind it |
| Every node takes writes, so an application needs no shard router for rows the node holds | **shipped**, and measured in chapter 02 |
| A write to a row this node does not hold is accepted through the table's view and lands at the owner | **design** - specified in revision detail, no code written; chapter 27 |
| A row whose copies differ is blocked rather than guessed, repaired from a strict majority where configured, reported where there is no majority | **shipped** and **tested**; the public findings ledger records the blocking rule and its codes |
| The cost being avoided applies to a small minority of tables, and the substitute is paid for on all of them | **derived** from chapter 02's distribution and chapter 08's prices, not separately measured |
| The patterns are the right design across a real system boundary, across deliberately heterogeneous stores, and across an organisational boundary | **asserted**, and offered as the limit of the chapter's claim |
