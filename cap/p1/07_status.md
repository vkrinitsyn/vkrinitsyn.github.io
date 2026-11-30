---
published: false
---

# 1.07 The schema is not a suggestion - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Status |
|---|---|
| A constraint is a business rule in executable form, and the difference from validation is between a rule that is checked and a rule that is true | **asserted** - the author's framing of claim 4. The mechanism underneath it is standard PostgreSQL behaviour |
| Unique, foreign key, check and exclusion constraints each encode a rule the application version can only approximate, because the application version has a window | **established** - check-then-act under concurrency is a textbook result, and PostgreSQL's documentation states the guarantee each constraint gives |
| Moving enforcement out of the database moves the guarantee and leaves the rule, and the data acquires uncounted exceptions | **asserted**, with the three structural reasons stated rather than measured |
| The application cannot enforce a cross-row rule because it does not see every writer, has no serialisation point, and separates its check from its act | **derived** - each of the three follows from the architecture rather than from a defect in any particular application |
| A constraint's refusal must reach the decision, and in a cluster that path has to be built: a unanimous refusal was once committed anyway | **tested** - Jepsen finding 1, severe, in the published record, with a three-part fix: the member refuses as a conflict, the leader checks an `INSERT` as it checks an `UPDATE`, and a party that lost every member is vetoed |
| A row whose copies disagree takes no later write: refused with `40001`, repaired from a strict majority where one exists, blocked and reported with `55000` where none does | **shipped**, and **tested** in the Jepsen matrix. The damage is confined to the row; other rows write on |
| Divergence puts a row under the recovery path regardless of the table's repair setting, so a difference cannot grow | **shipped** - the fix for finding 29, which was the case where it could |
| A serializable read over the whole cluster is not the goal; reads are eventually consistent and cross-node write skew from a stale read is allowed by the targeted isolation level | **recorded** - stated by the project in its own test record as by design rather than as a finding, and reproduced here because a chapter claiming enforcement owes the reader its limit |
| A row-level constraint and a same-node cross-row constraint are enforced at no extra cost; a cross-node invariant costs a per-table setting | **derived** from the row above and from chapter 01's measured price list |
| A schema declared as data, with a plan phase, a history table and a snapshot, makes a rule a single versioned inspectable fact | **shipped** - the project's schema tool, published on crates.io and as a container image; Part 4 is about it in full |
| Rules that are not statements about what the data is, rules that must be overridable, and the cost on the hottest table are where this argument stops | **asserted**, and offered as its limits |
