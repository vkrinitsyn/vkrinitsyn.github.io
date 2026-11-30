---
published: false
---

# 1.29 Operating it with SQL, and proving it - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

| Claim | Evidence |
|---|---|
| Configuration is a table for six stated reasons, the last being that the node returns runtime parameters in the same format as the table | **asserted** - the project's own reasoning, and **shipped** as behaviour |
| Every configuration row carries a module letter deciding who may write it, whether it travels and where it lives | **shipped** |
| The letters that exist today are S, C, N, K, Z, G, A, J, B, M, U and F, with the schema version computed rather than stored | **shipped** |
| Sealed secrets and soft locks are planned letters | **not built** |
| The leader-only set covers the cluster knobs, the roster, per-table rules, joins, the object store, the schema tool, the database list and the prefix maps | **shipped** |
| The zone map and the shard groups are not leader-restricted, while the commit levels and the roster are | **shipped** state, **recorded** as a gap in chapter 20 |
| Writing such a row already requires database access on that node | **derived** - the mitigating fact, not a defence |
| The same table holds rows that replicate and node-local runtime rows written with the trigger off | **shipped** |
| Information comes back from one function, by letter or prefix, in the configuration table's row shape, computed per call and never stored | **shipped** |
| The effective-value call returns the value in force, its source and each layer's value, and a companion call lists every setting that differs from its default with provenance | **shipped** |
| The per-table call returns the resolved rule with a source line for every field taken from a fallback | **shipped** |
| The runtime letters carry the reconciliation counters, the alert rows, the per-node outcome of the analytical store's definition, the partition plan, the placement answer with its authoritative flag, and the leadership move as an operator command | **shipped** - each mechanism carried by its own chapter |
| An operation that takes time is a row an operator inserts, with its progress readable by a select | **shipped** - chapter 22 |
| A job replicates, survives a restart because it was never in memory, and is auditable without a separate audit mechanism | **derived** from the row-based design |
| A control plane stored in the thing it controls has an installation-time chicken-and-egg problem, which is chapter 25's registration deadlock | **tested** - the defect, fixed |
| A cluster that cannot elect a leader must still be installable | **asserted** - the project's stated principle |
| The command-line tool is a client of the same rows and the same answers rather than a second control plane | **shipped** |
| A console interface installs a node, checking dependencies and the database version first and showing every command it runs; a second controls a running cluster; an unattended mode installs from flags; a lint pass reports misplaced rows | **shipped** |
| A row in the wrong module, or in a database nobody loads configuration from, is written and never applied, and both the cluster's answer surface and the lint report it | **shipped** |
| The estate's largest single cluster is seven nodes, and its largest arrangement is three linked clusters of up to seventeen | **tested** - counted from the estate |
| The suites cover topology on seven nodes, a hierarchy of three clusters, resilience on three clusters of eleven to seventeen, the job layer on the same layout, Jepsen on five nodes, replication cost on three, many-to-many writers on six, a document comparison on two clusters of four, package install in containers, a live migration of four nodes, a language-model estate, and the on-commit chain | **tested** - each suite runs |
| Chapter 26's thousand-node arithmetic has no estate | **derived** |
| The nightly fingerprints the watched source and stops when nothing changed, builds the extension for every supported database major, runs the suites, and only then publishes | **shipped** |
| A test of a known gap fails until the gap is fixed, so it blocks the release too | **shipped** - the project's stated policy |
| A security gate before publishing runs image and dependency scanning, an advisory audit and a no-unsafe-code compilation, and a high or critical finding with a fix, a high or critical advisory, or unsafe code publishes nothing, with accepted findings recorded with their reasons | **shipped** - described as a mechanism; no finding is reproduced in this book |
| Coverage is measured on a night with no new code, from instrumented binaries every suite installs, with counts written every few seconds so a killed node contributes, excluding two suites, and only on a green run - so the figure is a day late at best | **shipped**, with the delay stated by the project |
| The no-unsafe-code guarantee is the regular server's; the build embedding a Python runtime holds unsafe code because its bindings do | **recorded** - the project's own footnote |
| The suites run on two Ubuntu releases with one database major, the package suites on one, and an older pair in a container; nothing is promised about other distributions | **recorded** - the project's own scope |
| The head-to-head benchmark of one database against a cluster is planned with its tools and has not run | **not built** |
| The fault-injection suite contributes four cases to the nightly and is otherwise run by hand, as are the document comparison, the language-model laboratory and the console walk-through | **recorded** |
| The nightly's trigger is the server's own source files, so a dependency or non-Rust change does not by itself produce a run | **derived** - this book's reading of the mechanism, not a defect the project records |
| Coverage excludes the migration and fault-injection suites | **recorded** |
| Parts of the configuration surface's multi-database work are designed with tests specified and not all built | **design** |
