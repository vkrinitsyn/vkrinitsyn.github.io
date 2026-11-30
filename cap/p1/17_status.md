---
published: false
---

# 1.17 Choosing a level per table - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| The procedure is six questions in a fixed order: cross-node constraint, read feeding write, sources per row, copies to survive a loss, placement, and whether to replicate at all | **asserted** - this book's procedure, assembled from the rules the earlier chapters establish |
| The schema and the six answers are illustrations, not measurements | **asserted** - stated as such; nothing in this chapter is a test result |
| A read that becomes an input to a write makes the table one where conflicts must be refused rather than merged | **shipped** as mechanism (chapter 16's consistency field); as a decision rule it is chapter 08's and is **asserted** |
| `nodes` count 0 is available only where one node writes a given row, and a two-source row under it ends blocked for manual resolution | **shipped** - the behaviour chapter 16 records from the test document |
| A table placed by zone or shard cannot take `half` or `all`, so deciding placement first removes level options | **shipped** - built 2026-10-27, refused where the row is written |
| A level that becomes illegal leaves the stored row in place with an alert re-filed every five minutes until an operator changes it | **shipped** |
| A transaction runs at the strongest level among the tables it writes, so a table's level describes its cost alone | **shipped** - chapter 16's rule, from the Jepsen finding that closed it |
| Adding one column update to a cheap transaction can therefore reprice it at the ledger's level | **derived** from the row above; the worked case is this book's |
| Nothing enforces or reports the single-source assumption, and nothing reports a transaction that spans two levels | **shipped** as an absence - no such check and no such report exists |
| Changing a level is an ordinary configuration write that replicates and takes effect on the next transaction | **shipped** |
| Changing `ignore_col` or placement at runtime can lose data; placement has a protocol for it and `ignore_col` has none | **shipped** - the source's own warning on the field, and chapter 22's protocol |
| Of six table shapes, one earns a cluster-wide level | **asserted** - the illustration, offered as the shape of a real schema rather than as a measurement of one |
