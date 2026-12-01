---
published: false
---

# To verify - working list

Not part of the book. Every entry below is a claim that a written chapter
carries with an R2 tag that is *not* settled evidence: either the state of the
code, or the author's own position as I rendered it, or an inference of mine.
Each needs one answer from the author, and when an answer lands, the row in
`pN/NN_status.md` and the prose it summarises are corrected in **both**
editions and the entry is struck here.

Extracted from `p1/01_status.md` to `p1/30_status.md` on 2026-11-28 - 235
entries - and from `p2/01_status.md` on 2026-12-01, which added 22, for **257**.
Those tables stay the source of truth; this file is the queue. They sit
beside their chapters, carry `published: false`, and are linked from no
chapter: an evidence tag is how the book was built and not something the book
says.
Chapters not yet written will add to it as they are written, and the three
groups are by the kind of answer needed, not by chapter.

## A. Does the code exist? (98)

Yes or no, and if yes, since which version and under which test. These are the
entries where a wrong answer makes the book wrong about the product, so they
come first. Any **design** entry that has since been built needs its tag moved
to **shipped** or **tested** and usually a sentence rewritten, not just a tag
swapped - a design stated as a design reads differently from a mechanism.

- [ ] **ch01** `wal=half`
      *not built as of that run: the field was unwired and the push fired zero times*
- [ ] **ch02** Partitioning by a business entity such as `user_id` as the primary intended use
      *design - it is the first use case in the shard design document, and the mechanism that derives it at runtime is tested (Chapter 19)*
- [ ] **ch03** The routing rule - retry a duplicate or transient collision, escalate a changed premise
      *asserted as a rule. The refusal that makes an automatic retry safe is shipped (Chapter 16); the retry and the escalation belong to the client and are not built as a supplied library*
- [ ] **ch04** A bounded automatic retry is safe because duplicates are refused rather than merged
      *shipped for the refusal (Chapter 03, Chapter 16); the retry belongs to the client and is not built as a supplied library - it is the application's to implement*
- [ ] **ch04** Analytical reads take no part in the write path, being served from stabilised data with a declared stability window
      *design as of this writing - the mechanism is Chapter 28's and Part 4's, and its planning document is still a design document. Until it ships, the separation rests on routing discipline rather than on enforcement*
- [ ] **ch05** Row-level shard configuration: partition groups, a hash, range, list or owner key, virtual and physical modes, membership resolved from the live peer set
      *design - the two configuration fields exist on a table today as booleans with nothing behind them, and no code path filters rows by shard or zone membership. The design is written; virtual mode is the proposed first step because it leaves the replication path untouched*
- [ ] **ch08** `nodes`, `half`, `at_least`, `sc` and `wal` each answer a different question, resolved per table
      *shipped for the fields themselves; the combined resolution surface across databases is design*
- [ ] **ch09** Delivery to any outside channel is not built; a node that is down files no alert, and a peer's conditions are not visible from other nodes; an outside monitor is the design's answer to a cluster that is entirely down
      *design - stated as a design in the source, and repeated here as a design*
- [ ] **ch10** A write to a row this node does not hold is accepted through the table's view and lands at the owner
      *design - specified in revision detail, no code written; chapter 27*
- [ ] **ch11** On a server already running with `max_prepared_transactions` set, node 1 joins with a reload - no restart, no reconnect
      *shipped; the migration suite tests the path that does restart, and the no-restart path is not in a suite yet*
- [ ] **ch11** Plain sequences collide across nodes, and the answers are uuid keys, a node column, a range per node, or the cluster sequence
      *shipped for the first three; `yt_nextval` and its twin are shipped and unit-tested, with the end-to-end topology test not yet run*
- [ ] **ch12** Per-scope terms, so unrelated shards do not queue behind one counter, are specified and decided  **<- the row you flagged**
      *design - no code written, and the product overview's "no global serialization bottleneck" describes this, not the current code*
- [ ] **ch12** The leader names a Backup and a Reserve on each ping tick, every node learns both from the election confirm and from each ping, and the Backup's Takeover is granted only on four conditions, a majority of grants making it leader at once
      *built 2026-11-21 and unit-tested, with the failover topology and the Jepsen runs the nightly's*
- [ ] **ch12** A satisfied voter grants the Takeover at once - no bouncing guard, no rank, no ordering of candidates - and the switch reaches each follower on its confirm rather than at the next tick, the view from outside moving at the same moment for one load
      *built, with the same status as the row above*
- [ ] **ch12** Live rank, and ordering the two-phase commit's parties by it, are built behind two configuration gates
      *built, both gates default off, not in a release*
- [ ] **ch13** Taking parties from the nodes actually in a state to apply, with a joining node outside every write's count until it follows, is specified
      *design - no code written*
- [ ] **ch13** `rank` ships frozen and the live computation sits behind two gates that default off, so membership decisions are made on position and state
      *shipped for the frozen field; the live computation is built, both gates default off, not in a release*
- [ ] **ch14** Per-row apply ordering, allowing more parallelism than per-subterm ordering
      *design - deliberately not attempted*
- [ ] **ch14** `wal=half` in the configuration labels is inert: the field was unwired and the internal push fired zero times
      *not built, as chapter 01 records it*
- [ ] **ch15** There is no sticky-session routing and no read consistency level; the project's architecture note describes one and the per-table configuration has no such field
      *not built - no field, no code path; the note is older than the configuration it describes*
- [ ] **ch16** The `wal` level is accepted, stored, displayed and ignored: the internal push fired zero times in every measured configuration
      *not built - the field is unwired; both test configurations labelled `wal=half` were plain `nodes=0` and `nodes=half`*
- [ ] **ch16** No statement like `SYNCHRONIZE TABLE ... WITH QUORUM = ALL` exists; the interface is the encoded row
      *not built - the architecture note describes an interface, not the mechanism*
- [ ] **ch18** The per-table `wal` field that would write peers' logs ahead of a commit is inert, and the RPC meant to ship a whole WAL file was never built and has been removed
      *not built*
- [ ] **ch18** One-phase commit is present, default off, pending a nightly A/B; no numbers are published
      *not built in the sense that matters to a reader: present, unproven, unmeasured*
- [ ] **ch19** There is no fragment-execution path: the cluster describes partitions and does not run them
      *not built - deliberately out of scope here*
- [ ] **ch19** The scoped mesh that would change that is not written
      *not built*
- [ ] **ch20** Of the three designed layouts, only the flat tag is built
      *shipped for the tag; not built for the relayed sub-cluster and the zone-as-cluster*
- [ ] **ch21** The placement surface describes and does not route; reading rows this node does not hold is chapter 27
      *not built here, by scope*
- [ ] **ch23** Delivery to a webhook, chat channel or email, and the leader-speaks-with-fallback arrangement, are designed and not built
      *not built - a design dated 2026-11-05*
- [ ] **ch24** A cluster-level one-phase-commit knob exists and is off, with nothing published about it
      *shipped as a setting, not built as a documented behaviour*
- [ ] **ch26** Links between whole clusters are built; the tiered mesh inside one cluster is a settled design with no code as of the date it was settled
      *shipped for the links, not built for the in-cluster tiers*
- [ ] **ch27** The whole design is analysis and architecture with no code, revision fourteen, decided in review on 2026-10-16
      *not built - stated by the source document*
- [ ] **ch27** The exception to "not propagated means not readable" is a write, not a read; the copies serve the insert-read-modify-read pattern within a short window and nothing else
      *design*
- [ ] **ch27** A foreign insert into the native table answers an error naming the owner and either the setting to turn on or the view to write through
      *design, planned as the first phase*
- [ ] **ch27** An update or delete of a foreign row matches nothing, by design
      *design, and recorded as "won't work anyway"*
- [ ] **ch27** The new codes are in a vendor class that cannot collide with the database's own
      *design*
- [ ] **ch27** One view is the name the application writes for own and foreign rows alike; own rows pass through as a plain wrapper
      *design*
- [ ] **ch27** Routing is decided from the node's shard map, cached in the backend and refreshed on change, so it costs no extra call; a stale map is caught by the server's own check and answers a serialization failure, and the retry routes correctly
      *design*
- [ ] **ch27** The view carries the native table's column defaults explicitly, because an insert through a view fills omitted columns from the view's defaults
      *design, with the reason recorded*
- [ ] **ch27** Three settings live in the table's configuration row and replicate with it: the flag, a timestamp column of the native table, and a number of seconds
      *design*
- [ ] **ch27** The flag is refused without the other two, by the operator tool and by the server, and the column check belongs to the server because the tool cannot see the table
      *design, with the division of labour recorded*
- [ ] **ch27** A schema change that drops or retypes the timestamp column turns the feature off, and foreign writes name the reason again until the configuration is fixed
      *design*
- [ ] **ch27** A null in the timestamp column counts as expired
      *design*
- [ ] **ch27** The local objects live in their own schema so the cleanup can drop nothing outside it
      *design*
- [ ] **ch27** The copies' parent is empty by construction, with a constraint that cannot hold and is not inherited; reading it reads every copy
      *design*
- [ ] **ch27** Indexes are not inherited, so each copy gets the primary key, the unique indexes and an index on the timestamp column, which makes the expiry check one lookup
      *design*
- [ ] **ch27** Foreign keys are not copied, because they are checked at the owner
      *design*
- [ ] **ch27** A copy carries no triggers, so it never replicates and the native table's triggers never run on it
      *design*
- [ ] **ch27** The native table holds only owned rows and the copies only foreign ones; an ownership change purges copies of keys this node now owns, locally, with nothing to synchronise
      *design*
- [ ] **ch27** Object names are recorded in configuration rather than composed and parsed, because a composed name is ambiguous and identifiers are capped at sixty-three bytes
      *design, with the reason recorded*
- [ ] **ch27** The application is granted the view and the function; the parent and the copies are granted to nobody, which is what keeps writes off them
      *design*
- [ ] **ch27** The settled design has one parent that joins the view once, with copy tables joining the parent as inherited children under a lock that conflicts with neither readers nor writers
      *design*
- [ ] **ch27** The view therefore changes exactly once in its life, costing one serialization failure per view for the writers in flight at that moment
      *design*
- [ ] **ch27** Afterwards a writer needing a new copy waits on a per-view mutex instead of bouncing, and sees the new table at once because the planner takes children from the catalogue rather than the snapshot
      *design*
- [ ] **ch27** Prepared statements re-plan on the change by themselves
      *design*
- [ ] **ch27** The same mutex serialises the parent's first join, the drops and the rebuild after a schema change
      *design*
- [ ] **ch27** The pull replaces a row lock with a copy, because there is no local row to lock and PostgreSQL rejects locking a union
      *design, with the reason recorded*
- [ ] **ch27** The specification is an array of column, operator, value and type conditions, with equality, membership and a half-open range
      *design*
- [ ] **ch27** The shard column must be among the conditions with equality or membership, so the owners can be identified
      *design*
- [ ] **ch27** No SQL text reaches the owners: columns are checked against the catalogue, types resolved, identifiers quoted, values bound as parameters and cast at the owner in its own session, so an ISO date reads the same under any date style
      *design*
- [ ] **ch27** The specification format belongs to the server, so it can gain operators without a new extension version
      *design*
- [ ] **ch27** The call returns how many rows it pulled, how many were already here, or zero
      *design*
- [ ] **ch27** Rows already here are not pulled again, because a stale copy is caught at the update
      *design*
- [ ] **ch27** A pull over the cluster's limit fails whole and inserts nothing, because a partial copy would read as the whole set to every later call
      *design, with the reason recorded*
- [ ] **ch27** The copies are held for the caller's transaction with a share lock, so none can be dropped while it runs
      *design*
- [ ] **ch27** Under repeatable read or serializable the call is refused inside a transaction block, because the snapshot is older than the copies; on its own it works and the next transaction sees the rows
      *design, stated as a limit*
- [ ] **ch27** Conflict handling is unavailable through the view, because PostgreSQL does not support it with instead-of triggers; an upsert becomes a pull, then an update or an insert, and a losing insert fails as a duplicate from the owner
      *design, resting on a documented database limitation*
- [ ] **ch27** A stale copy is caught at the write by the owner's compare-and-set, and the server refreshes the copy before the failure reaches the client
      *design, over a shipped refusal code*
- [ ] **ch27** A copy table takes new rows for the configured seconds after its creation; an update moves a row's image into the current copy; a copy is dropped whole once its window is over and its newest timestamp is older than the configured age
      *design*
- [ ] **ch27** There are no row deletes and no vacuum
      *design*
- [ ] **ch27** The drop takes an exclusive lock on that copy only, so it waits for every transaction holding it, and a transaction keeps every copy it wrote, pulled or read until it ends
      *design*
- [ ] **ch27** The drop runs with a short lock timeout and is retried, so a statement meeting a pending drop waits at most that long and then reads the parent without that table
      *design*
- [ ] **ch27** The drop is allowed only in the shadow schema and only for tables recorded as that view's
      *design*
- [ ] **ch27** Normally at most two copies exist per view
      *design*
- [ ] **ch27** A copy can be stale for reads while it lives, because this node is not an owner and receives no later changes; writes are always checked at the owner
      *design, and stated as the feature's bound*
- [ ] **ch27** The leader admits a forwarded entity whose party is the key's owners, sized over the owners only
      *design - chapter 19's party with a different source of membership*
- [ ] **ch27** For such an entity the leader skips its own stale-copy check, because the owner's compare-and-set validates instead
      *design*
- [ ] **ch27** A pull is a plain read at the owners: no entity, no party, nothing logged
      *design*
- [ ] **ch27** An autonomous forward of a single statement and a routing proxy in front of the nodes stay possible as separate tools
      *recorded as possible, not built*
- [ ] **ch28** A function that receives a committed row can query the whole cluster through the analytical engine, using the published partition layout
      *design - the surface is shipped, the engine is not*
- [ ] **ch28** Each blob column has one of five modes, and the mode is the durability contract: ignore, sync, copy, move, quick
      *shipped for sync, copy, move and quick; not built for ignore, which needs its own change in the extension and in the row comparison*
- [ ] **ch28** The engine integration is analysis, partly superseded by the topology built underneath it, and the client is not in the distribution, so the binding stays inert
      *not built*
- [ ] **ch29** Sealed secrets and soft locks are planned letters
      *not built*
- [ ] **ch29** The head-to-head benchmark of one database against a cluster is planned with its tools and has not run
      *not built*
- [ ] **ch29** Parts of the configuration surface's multi-database work are designed with tests specified and not all built
      *design*
- [ ] **ch2.01** No cluster-side quiesce of writes to one table for the length of a roll
      *no feature in any source - and not on the subsystem's own "Not built" list either, which has four items and none of them this. The documentation records the remedy, pause or retry, rather than the absence*
- [ ] **ch2.01** A forced roll of an incompatible change, run all at once with writes to the changed tables paused
      *design - the rollout change request of 2026-12-01, which states that nothing in it is built yet*
- [ ] **ch2.01** A member not yet migrated dropping a column the roll's diff names as new, while the row holds that column's default or NULL
      *design - the same document. It would relax the strict rule of 2026-10-12 that this chapter publishes as the contract, so the two need to be read together*
- [ ] **ch2.01** A compatibility verdict from the schema a migration leaves, diffed against the schema before it and carried on the roll's row
      *design for the cluster's part; **built but not in a release** for the tool's - `sge diff`, its rule set and the library entry are in `sge` 2.6.0, which is unpublished*
- [ ] **ch2.01** No classification step on the plan-review-apply path: no history row, plan digest or config field carries the category a change was declared to be
      *not built - the integration's own gap table, row 7*
- [ ] **ch2.01** Nothing orders a migration against in-flight DML, and the operating instruction is not to roll under heavy write load on the tables the migration touches
      *not built - the subsystem states both the non-coverage and the instruction*
- [ ] **ch2.01** One WAL subterm per applied migration, the strongest commit mode, and a wait for the applied high-water mark
      *design - the analysis of 2026-09-19, in a file headed "Analysis only - nothing here is implemented"*
- [ ] **ch2.01** No HTTP way to start a roll: a database connection and an insert are the whole interface
      *not built - the first item on the subsystem's own list*
- [ ] **ch2.01** Nothing is tracked between a plan and its apply, so a database changed in between is not detected
      *shipped for naming one commit on both rows; not built for the tracking*
- [ ] **ch2.01** No down migration: transactional rollback inside a script only
      *not built, and no source read describes one*
- [ ] **ch2.01** Sequencing one migration across several databases of one cluster
      *answered by no source read. Two rolls started in the same moment are documented as the operator's to avoid*
- [ ] **ch2.01** `32_schema_change.sh` is held out of the nightly group run, since 2026-10-12, over a TCP-attached spare missing rows committed during a roll
      *built but not gating a build - it is run by hand meanwhile. Is the hold still current, and has that failure been resolved or reclassified?*
- [ ] **ch2.01** A cluster daemon must not acquire a subprocess dependency on a client binary, which `ytserv` does through `psql` and `git`
      *design - the rule is stated of `ytserv` by name in the analysis file only; the dependency itself is shipped*

## B. Is this your position, and is it said correctly? (78)

These are tagged **asserted**, which in this book means: the author's statement
or position, offered as such and not as a measurement. The question is not
whether it is provable but whether it is *yours* and whether I have put it the
way you would. A "no" here is a wording fix; a "that is not my position" is a
paragraph.

- [ ] **ch01** Checkin as 4.48 ms of a 23.6 ms transaction, and the largest avoidable cost in a cluster commit
      *tested for the figure, asserted for "largest avoidable" - it rests on the stage table of this round, where no other single stage is both larger and removable*
- [ ] **ch01** It is a 2013 part because the work began on it about a decade ago, and it has stayed the reference machine since
      *asserted - the author's account of why the baseline does not move. The processor's generation is a matter of record; that it was the machine the work started on is the author's own statement*
- [ ] **ch02** Read-dominated, entity-scoped workloads as the *general* shape of transactional applications
      *asserted - an observation about schemas, supported by one lab profile and by the workloads this system replaced, not a surveyed result. The falsification list in §Where the claim fails is the honest boundary of it*
- [ ] **ch03** Two nodes as the ordinary requirement and half the cluster as the rare one
      *asserted - the author's position, resting on the entity-boundary observation of Chapter 02 rather than on a survey. The *cost* of each setting is measured; the claim about how many tables need which is not*
- [ ] **ch03** The dictionary pattern - half the cluster, written almost never
      *asserted for the frequency, shipped for the configuration that serves it*
- [ ] **ch03** Proper notification of the refused writer: same interaction, carrying the new state, naming the open decision, not rendered as an error
      *asserted - the author's position, and an interface requirement rather than a database mechanism. What the database supplies is the refusal and the value that caused it; what an application does with them is outside this system's boundary and inside this book's argument*
- [ ] **ch03** Where two-phase commit is required and where it is not
      *asserted as a decision rule. It is derived from this chapter's definition rather than measured, but the price of getting it wrong is the measured seven-fold spread in the table above, and Chapter 24 builds the case the rule says it is for*
- [ ] **ch04** One extra wait is preferable to a surfaced error
      *asserted - the author's position. The ambiguity argument that supports it is a property of network failures and is not in dispute; the preference itself is a design judgement, and the SLA arithmetic shows it is affordable*
- [ ] **ch04** The service level attaches to the class of request, not to the database: hour-long analytical and maintenance transactions coexist with a millisecond user-facing path
      *asserted - the author's position, and the organising idea of the table below rather than a measured property*
- [ ] **ch05** The business boundary exists before the database is chosen, and the unit of work and the unit of ownership are the same noun
      *asserted - the author's position, from building these systems. Chapter 02 supplies the procedure a reader can use to test it on their own schema rather than accept it*
- [ ] **ch05** Every table is entity-local, reference or cross-boundary, and the three need different agreement widths
      *asserted as a classification, and the differing widths are shipped: they are the per-table consistency fields of chapter 17*
- [ ] **ch05** A shard set with redundancy above zero is a fault-tolerance structure before it is a capacity one
      *asserted - the author's reading of claim 14, and it describes the physical mode above, which is design. The analogy to RAID 5 is an analogy*
- [ ] **ch05** Growth is flat inside boundaries and vertical by aggregation where they stop
      *asserted - the shape of the claim; chapter 26 builds the vertical half and chapters 19 to 22 the flat half*
- [ ] **ch05** The three failure cases: a global graph, a single contended resource, a boundary of the wrong size
      *asserted, and offered as the limit of claim 2 rather than as a defect in it*
- [ ] **ch06** "We are not a bank" is a category error, and the bank is the easy case
      *asserted - the author's position. The comparison of rows touched, invariant type, external side effects and available repair is an argument, not a measurement*
- [ ] **ch06** Most invariants a business depends on contain no amount, and unenforced non-money invariants return as money problems
      *asserted, and offered as claim 5 applied to this chapter's subject*
- [ ] **ch06** Isolation is the purchase most often given away unnoticed, because its absence looks like a correct result
      *asserted, with the mechanism in chapter 03 and the arbiter argument there*
- [ ] **ch06** Removing the transaction requires building five mechanisms: an intent log, a recovery process, idempotency keys, a reconciler and an alerting path
      *asserted as an enumeration. It is the author's account of what these migrations actually cost, not a measured comparison of two implementations*
- [ ] **ch06** A single-row write with no cross-row invariant, and an append-only log with no deciding reader, are where this chapter's argument does not reach
      *asserted, and offered as its limit*
- [ ] **ch07** A constraint is a business rule in executable form, and the difference from validation is between a rule that is checked and a rule that is true
      *asserted - the author's framing of claim 4. The mechanism underneath it is standard PostgreSQL behaviour*
- [ ] **ch07** Moving enforcement out of the database moves the guarantee and leaves the rule, and the data acquires uncounted exceptions
      *asserted, with the three structural reasons stated rather than measured*
- [ ] **ch07** Rules that are not statements about what the data is, rules that must be overridable, and the cost on the hottest table are where this argument stops
      *asserted, and offered as its limits*
- [ ] **ch08** Eventual consistency is correct until a read becomes an input to a write, or a constraint must hold across more than one machine
      *asserted - the author's rule, and claim 6. It is the organising test of the part rather than a measured property*
- [ ] **ch08** The harmful thing is not staleness but staleness entering a decision, so the question is "does anything decide on this?" rather than "how stale"
      *asserted, with the mechanism in chapter 03*
- [ ] **ch08** What reaches the other nodes is the computed value, not the delta, so the node that decides has to be the one holding the current row
      *asserted - the author's statement about the cluster, with chapter 09's severe finding, a node behind writing on state it lacked, as the cost of getting it wrong*
- [ ] **ch08** The rule is hard to apply where the decision is invisible, where derived data becomes an input later, and where the read cannot be moved inside the write
      *asserted, and offered as the limits of the rule*
- [ ] **ch09** A rule is either enforced by something that cannot be bypassed or it is not enforced; an unenforced rule returns as a business event with a department attached
      *asserted - claim 5 in operational form, and the organising argument of the chapter*
- [ ] **ch09** The five shapes - double booking, oversell, duplicate account, lost acknowledged write, operation that never returns - are the business faces of the failures catalogued below
      *asserted as a classification; each shape is matched to a published finding in the sections that follow*
- [ ] **ch09** The costs attributed to each shape in the first table are reasoning about consequences, not measurements from this system
      *asserted, and marked as such: no field incident data is published in this book*
- [ ] **ch09** A lost acknowledged write is the one failure whose rate the business cannot measure, which is why claim 13 treats it as disqualifying rather than tunable
      *asserted, and the mechanism is the one measured below: a zero-row apply is not an error anywhere*
- [ ] **ch09** None of the five shapes are unique to clusters; a single instance has one failure mode instead of five; and the mechanisms that refuse these failures cost what chapter 08 measured
      *asserted, and offered as the limits of the chapter*
- [ ] **ch10** The rule that leaves the database is rewritten as infrastructure - a router, a dual write, a saga, an outbox or a reconciliation job
      *asserted - claim 7, and the organising sentence of this chapter*
- [ ] **ch10** Each substitute is written once per service, differently each time, and is correct only under assumptions that are not recorded
      *asserted, as the practitioner's observation this chapter is built on, with chapter 07's reviewability argument behind it*
- [ ] **ch10** The patterns are the right design across a real system boundary, across deliberately heterogeneous stores, and across an organisational boundary
      *asserted, and offered as the limit of the chapter's claim*
- [ ] **ch11** A row trigger sees the change while the transaction is still open, so validation, ordering and the network work all start before `COMMIT`, which leaves agreement as the only thing the commit does
      *asserted - the author's statement about the design, with chapter 14's measured split between what is paid per statement and what is paid at the commit as its evidence*
- [ ] **ch11** `yt.node = local` pauses the cluster side with the extension installed and the triggers firing: no call to the daemon and none to the other nodes, cluster locks falling back to PostgreSQL's advisory locks and `yt_nextval` to the local twin
      *shipped for the session form, which the extension documents; asserted for the node-wide pause, on the author's statement*
- [ ] **ch11** Leaving a *sharded* cluster means merging the parts back onto one server first, and that is the hard step
      *asserted - the author's statement, and it follows from each node holding only its own part*
- [ ] **ch11** A fork owes a merge debt, an ecosystem debt and a version debt, and they compound
      *asserted - an argument from how upstream releases and distribution packaging work, not a measurement*
- [ ] **ch12** A term is also limited by elapsed time
      *asserted - the author's statement; no document read for this book states it*
- [ ] **ch12** The apply order is `(term, subterm, version)`, the third number separating the statements inside one transaction, so a sequence on one key lands last-writer-wins
      *shipped as the order; `version`'s meaning as the per-statement number is asserted and queued for the author*
- [ ] **ch14** What crosses the wire is the computed value, not the delta: the statement is evaluated once, on the node holding the row
      *asserted - the author's statement about the cluster, consistent with the apply path replaying row images and with chapter 09's severe finding as the cost of getting it wrong*
- [ ] **ch15** The goal is strong on write, eventual on read, in three parts: convergence, a refusal rather than a merge for conflicting writes to one row, and a read of the local copy
      *asserted - the author's statement of the design's goal, recorded as such*
- [ ] **ch15** A commit-time read-set check with predicate read locks would close it; it is not planned
      *asserted - the project's own statement of what it is not building*
- [ ] **ch15** The scaling that follows is linear
      *asserted - the author's position; nothing in this book is measured above three nodes, with the Jepsen runs at five*
- [ ] **ch15** One cluster's ceiling is about a hundred nodes
      *asserted - the author's figure; no document read for this book states it*
- [ ] **ch15** Beyond one cluster, growth is by sharding and by clusters as neighbours, and the hard case is switching a live workload from one shard to another with no single writer to stop
      *asserted as the problem statement; chapters 21, 22 and 26 own the mechanisms*
- [ ] **ch16** Two nodes is the ordinary answer, half the cluster the rare dictionary, every node the refuse-conflicts case
      *asserted - chapter 03's claim 11, here with the price list beside it*
- [ ] **ch17** The procedure is six questions in a fixed order: cross-node constraint, read feeding write, sources per row, copies to survive a loss, placement, and whether to replicate at all
      *asserted - this book's procedure, assembled from the rules the earlier chapters establish*
- [ ] **ch17** The schema and the six answers are illustrations, not measurements
      *asserted - stated as such; nothing in this chapter is a test result*
- [ ] **ch17** A read that becomes an input to a write makes the table one where conflicts must be refused rather than merged
      *shipped as mechanism (chapter 16's consistency field); as a decision rule it is chapter 08's and is asserted*
- [ ] **ch17** Of six table shapes, one earns a cluster-wide level
      *asserted - the illustration, offered as the shape of a real schema rather than as a measurement of one*
- [ ] **ch18** Nothing in this chapter removes the four round trips a `half` transaction makes; that needs a protocol change
      *asserted - chapter 14's conclusion, carried forward*
- [ ] **ch19** The ordered split is a full index scan, so a planner should cache a layout for the life of a query
      *measured in kind - the same cost the repair sweep pays - and asserted as advice*
- [ ] **ch19** At a thousand nodes the design computes about 999 connections per node, roughly half a million sockets and about 800 thousand pings a second, against 31 and about 26 thousand for two tiers in groups of thirty-two
      *asserted - arithmetic in the design document; nothing in this book measures above seven nodes*
- [ ] **ch20** The owner's ruling is that a node needing its own leader and terms is a neighbour cluster rather than a zone, which is chapter 26
      *asserted - a recorded decision, dated 2026-10-16*
- [ ] **ch20** Nothing measures a tier deeper than two; the depth and the group thresholds in the design are estimates and guesses
      *asserted - stated as such in the design document*
- [ ] **ch21** An owner going down moves its keys to a live node that may not hold those rows, so the durability `half` and `all` promise does not hold across a failure
      *asserted - stated in the design review of the code, and the reason for the guardrail*
- [ ] **ch23** The split is the same ordered split the partition layout uses, and the cost is a full index scan over the key
      *shipped; the cost is asserted by the project as the known price*
- [ ] **ch24** A two-phase commit is required when one user-visible decision spans nodes and a constraint holds across them, and is a mistake otherwise
      *asserted - chapter 03's decision rule, derived from its definitions*
- [ ] **ch25** Node-local is the correct semantics because creating a trigger is local data definition and never replicates; letting only the configuration row travel left peers with a row for a table with no trigger
      *asserted by the project as the right semantics, with the reason given*
- [ ] **ch25** A cluster that cannot elect a leader must still be installable
      *asserted - the project's stated principle*
- [ ] **ch25** A once-per-operation result must be logged at the level the system runs at, and state transitions should log on change
      *asserted - the project's stated rule*
- [ ] **ch26** The product's claim is that a write waits only for the nodes its table asks for, and that clusters link into a hierarchy
      *asserted - the project's own summary of the design*
- [ ] **ch26** Connections are the symptom: the subterm counter is serialized on one leader and consulted per write statement, at 2.5 ms remote and 0.2 ms local, and caps throughput however the mesh is arranged
      *measured for the per-call cost, asserted by the project as the ordering of the work*
- [ ] **ch26** Placement is transitive and connectivity is not, so connectivity needs its own rules
      *asserted - the project's stated reasoning*
- [ ] **ch28** The services around the cluster stay cluster-level and are not partitioned again, because their input is already partitioned beneath them
      *asserted by the project as a design rule*
- [ ] **ch28** A software-defined system whose control plane needs a custom client has moved the deployment problem rather than solved it
      *asserted - the project's stated principle*
- [ ] **ch28** The cluster never forwards data for someone else's query and never becomes a query router; distributed execution belongs to the engine
      *asserted as a deliberate division*
- [ ] **ch28** The analytical path is for stabilised data only, which is why the stability window is published; the cluster can say when a cut is safe and cannot stop a caller from ignoring it
      *shipped for the publication, asserted for the constraint*
- [ ] **ch29** Configuration is a table for six stated reasons, the last being that the node returns runtime parameters in the same format as the table
      *asserted - the project's own reasoning, and shipped as behaviour*
- [ ] **ch29** A cluster that cannot elect a leader must still be installable
      *asserted - the project's stated principle*
- [ ] **ch30** The trade-off binds a minority of statements on a real schema, and has a price list that can be bought per table
      *asserted - the part's thesis, resting on claims 1, 2 and 16*
- [ ] **ch30** Figures from different rigs may be read side by side and may not be added
      *asserted - the rule this part applied throughout*
- [ ] **ch30** The shipped, designed and not-built lists above are complete for Part 1's subject matter
      *asserted - assembled from the status tables of chapters 01 to 29*
- [ ] **ch30** Parts 2 to 5 build on this vocabulary in the four directions stated
      *asserted - the book's plan, not a claim about code*
- [ ] **ch2.01** A cluster whose nodes disagree about what a column means has no consistency left to defend
      *asserted, and unconfirmed. The shipped gate suspends comparison and repair for that table and refuses no writes, so the chapter states the narrow form - the consistency check stops - and names the page the stronger one is published on. Is the stronger form your position?*
- [ ] **ch2.01** Pillar 19: each migration is ordered against ordinary writes on every node, and it ships in the package and is configured in the same table
      *external and contradicted - the subsystem's own status denies the ordering, and there is no setting either, because there is nothing to configure. Is the pillar corrected or restated?*
- [ ] **ch2.01** The part page's own framing, that a schema change has to be ordered against ordinary writes on every node
      *the same question as the row above, on the page this chapter's nav trailer links to as its parent*

## C. Is this inference right? (81)

These are tagged **derived**: I reasoned them from something measured or from
something stated elsewhere, and no document says them directly. The question is
whether the reasoning holds for the real system - an inference that is merely
plausible is the most dangerous kind of sentence in a book like this.

- [ ] **ch01** ~20 ms on a healthy gigabit LAN, ~19 ms with the wire removed entirely
      *derived - arithmetic on the per-hop split. The 20 ms figure is the report's own; the 19 ms is the same arithmetic taken to its limit and is not achievable by any fabric*
- [ ] **ch01** Faster silicon shrinks the local share and leaves the round trips standing, so a newer machine does not soften the argument
      *derived from the decomposition in the next section, where the transport share is 34% of a synchronous commit and is invariant across the three configurations measured. It is an inference from those numbers, not a measurement on newer hardware*
- [ ] **ch02** tps/TFLOP figures throughout this chapter, against `peak_tflops = 0.2176`
      *derived, and resting on the assumption stated in Chapter 01: the cluster reports do not record their CPU, so the denominator is taken from `bench/calibration.json`'s single-node anchors*
- [ ] **ch03** The same three figures per TFLOP: 1,783 / 1,042 / 252
      *derived from the row above against one node's `peak_tflops = 0.2176`, on the assumption Chapter 01 states - the cluster reports do not record their CPU*
- [ ] **ch04** The same figures per TFLOP: 1,783 at `nodes=0`, 1,042 for synchronous replication, 252 at `nodes=half`
      *derived against one node's `peak_tflops = 0.2176` capacity index, defined with its limits in Chapter 01*
- [ ] **ch05** The boundary is findable from the catalog by following foreign keys to their parentless roots and ranking by arrivals
      *derived - it follows from how a relational schema encodes ownership, and the query is in this chapter's examples. It is not a measurement, and it fails on a schema with no foreign keys, which the text says*
- [ ] **ch05** Reference tables need the widest agreement and are the cheapest to give it to, because they are almost never written
      *derived from the two facts either side of it; the write rates are a property of the schema, not of this system*
- [ ] **ch06** Aggregation, best-effort ingest and idempotent cache fill genuinely do not need a transaction
      *derived from chapter 08's rule, which is the test all three fail*
- [ ] **ch07** The application cannot enforce a cross-row rule because it does not see every writer, has no serialisation point, and separates its check from its act
      *derived - each of the three follows from the architecture rather than from a defect in any particular application*
- [ ] **ch07** A row-level constraint and a same-node cross-row constraint are enforced at no extra cost; a cross-node invariant costs a per-table setting
      *derived from the row above and from chapter 01's measured price list*
- [ ] **ch08** Trigger one has a mechanical test: follow the read value to the next write and look for it in a predicate, an assignment or a written quantity
      *derived - it follows from the definition of the trigger, and the example query pair shows both forms*
- [ ] **ch08** The three table groups land on the two sides as: entity-local near, reference far but cheap because rarely written, cross-boundary far and deliberate
      *derived from chapter 05's classification and the measured prices here*
- [ ] **ch10** The cost being avoided applies to a small minority of tables, and the substitute is paid for on all of them
      *derived from chapter 02's distribution and chapter 08's prices, not separately measured*
- [ ] **ch11** Replication driven by the write-ahead log has to start the peers' transactions after the origin's commit record, so it cannot bring the origin an answer from the peers in time to affect the outcome
      *derived from how the log orders a change by its commit; PostgreSQL's synchronous replication still ships the log before the client is answered*
- [ ] **ch11** Nothing is queued while a node is paused, so writes made on it in that window reach no other node and are not sent later
      *derived - there is no queue in the paused path, and a returning node catches up as a Spare by chapter 13's rules*
- [ ] **ch12** The leader's load tracks statement count and not data volume - and with a lease block in hand, fewer consultations than statements - because it holds numbers and not rows
      *derived from the two above: the consultation is per statement, a lease amortises even that, and the payload does not pass through the leader*
- [ ] **ch12** A leader that lost only its link to the Backup keeps its term, because the majority still hears it and refuses the Takeover
      *derived from those four conditions, and the source states the same conclusion; the built status above applies*
- [ ] **ch13** A floor of 2 on a cluster of five therefore lets two nodes bring the cluster up, which the majority rule alone would refuse
      *derived from the two rows above*
- [ ] **ch14** Peers cannot re-derive or repair a value, so apply order is load-bearing
      *derived from the above and from the measured ordering defect below*
- [ ] **ch14** Of the 19.50 ms the origin waits, 11.34 falls before the client's `COMMIT` and 8.16 at the commit, so the commit is the smaller half
      *derived - arithmetic on the per-transaction breakdown, and the measured form of chapter 11's argument about where in a transaction the trigger sits*
- [ ] **ch14** The 34% tracks round-trip count and nothing else
      *derived - the same share at six crossings and at two, with the per-hop transport of chapter 01 multiplying out to within 6% of both*
- [ ] **ch15** The read column does not sort with the write column, and `nodes=0` measured faster than plain PostgreSQL
      *measured, and the conclusion drawn from it - that the cluster's read effect is inside the sample spread - is derived*
- [ ] **ch15** There is therefore no read tuning to do, and every lever is on the write path
      *derived from the two rows above*
- [ ] **ch15** A reader may assume no lost update and no dirty or intermediate read, and may not assume a row read is still true on another node at commit
      *derived from the two rows above*
- [ ] **ch15** The staleness bound is therefore alarmable, and a term-sized hole reads as a term rather than as a row count
      *derived from the row above*
- [ ] **ch15** The bound counts transactions, not bytes, so a catch-up cannot be sized from it
      *derived*
- [ ] **ch15** Nothing throttles or rotates out a member that is merely behind; the admission threshold bounds a Spare, not a follower
      *shipped as described in chapter 13; that it leaves a slow member serving reads is derived*
- [ ] **ch15** A read never leaves its node and a write involves only the derived party, so an added node adds read capacity outright and write capacity for entities whose parties do not overlap
      *derived from this chapter's measurements and chapter 19's runtime derivation*
- [ ] **ch15** The single subterm counter does not set that ceiling, because a lease stops most statements asking and a local leader removes the hop
      *shipped as mechanisms, in chapter 18; that this is what keeps the scaling linear is derived*
- [ ] **ch16** A misfiled configuration name once made every registered table fall back to defaults silently; the natural key closes the class
      *shipped - the key change is part of the combined-configuration work; that it removed this specific fault is derived, and queued for the author*
- [ ] **ch17** Adding one column update to a cheap transaction can therefore reprice it at the ledger's level
      *derived from the row above; the worked case is this book's*
- [ ] **ch19** It was latent rather than a regression: an unconfigured table has no scope to disagree with
      *derived from the row above and the flat-path rule*
- [ ] **ch19** A multi-table transaction takes the minimum node set, because the acknowledgement count must be one every table can satisfy
      *shipped; that this is the mirror of chapter 16's strongest-level rule is derived*
- [ ] **ch19** A table with no single integer primary key is refused with the hash fallback named, including that the hash is stable only within one PostgreSQL major version
      *shipped; the mixed-version consequence is derived*
- [ ] **ch19** A table with no placement rule is the plannable case: any node can take any slice, and the partition count is independent of the node count
      *derived, and stated as such in the design*
- [ ] **ch19** Ring-hash placement is not plannable, because the ring is built from the live peer set
      *shipped behaviour; the consequence for planners is derived*
- [ ] **ch20** Two nodes out of six are all of a zoned table's holders, not a minority of them
      *derived from chapter 19's denominator rule, and visible in the first check*
- [ ] **ch20** A node whose own zone label matches no known zone is simply unzoned, which collapses to flat
      *derived from the collapse rule; nothing validates the label*
- [ ] **ch21** The ring is built from the live peer set, so a plan can be invalidated by a membership change
      *shipped behaviour; the consequence for planners is derived*
- [ ] **ch21** A hash whose output crosses a process boundary is a wire format and needs a version-stable definition
      *derived - the general rule behind the row above, and the same reasoning as chapter 19's hash fallback caveat*
- [ ] **ch21** The consume policy narrows nothing: every node still holds every row, and placement then means ownership rather than storage
      *derived from the policy's behaviour*
- [ ] **ch21** A ring-placed table under `half` or `all` commits on its single owner, with the other nodes receiving the row by the asynchronous apply
      *derived from the row above, and the root cause of chapter 16's guardrail*
- [ ] **ch21** When the owner-naming column names a zone, the holders are every node of that zone, so redundancy is expressed as the zone's population
      *shipped; using it deliberately as the redundancy mechanism is derived*
- [ ] **ch23** Divergence is possible by design below the strongest commit level, through dropped rows outside the routing and through a kill between a database commit and the log record
      *derived from chapter 16's levels and the recorded defects below*
- [ ] **ch23** The partition surface of chapter 19 rests on the same split decision
      *derived - the project records it as verification paying for itself twice*
- [ ] **ch23** A ring-placed table with one owner per key has no second copy to compare and no majority to repair from
      *derived from chapter 21's hard-coded redundancy*
- [ ] **ch24** The cost fits about 11 ms fixed plus about 10.7 ms per statement, from 22.70, 39.31 and 44.08 ms for one, two and three statements
      *measured, with the fit derived by the project from those three points*
- [ ] **ch24** A statement added to a transaction costs about what the whole two-phase commit costs
      *derived from that fit*
- [ ] **ch24** A prepared transaction holds rows locked with no session present, and its existence is recorded both in the database and in the cluster's record
      *shipped state, derived as the root of the defect family*
- [ ] **ch24** Six round trips against one accounts for 5.7 times the latency
      *derived*
- [ ] **ch24** The authoritative copy of a prepared transaction's existence is the database's, and every fix in the family moves the code from the record to the database
      *derived from the five fixes*
- [ ] **ch24** A two-phase commit with an optional participant guarantees what one round trip would while costing six
      *derived*
- [ ] **ch24** The wire measured is poor for gigabit, and a normal local network would put the transaction near 20 ms without changing the ranking
      *derived by the project from the measured hop cost*
- [ ] **ch25** The nine live in parameter binding, start-up ordering, transaction scope and log levels - the seams a stubbed dependency cannot reach
      *derived by the project from its own nine*
- [ ] **ch25** Which nodes were affected depended on which node won the last election
      *derived from the mechanism and observed in the measured bootstrap*
- [ ] **ch25** The live estate and the fault-injection estate are different machines, workloads and years, and their totals may not be added
      *derived - this book's own reading rule*
- [ ] **ch25** Four of the nine were a rule that held on one path and not another
      *derived by the project from its own table*
- [ ] **ch25** Verification built for the migration gate turned out to be what the query planner needed, so it paid for itself twice
      *derived by the project*
- [ ] **ch26** Five surfaces scale with the cluster: liveness, connections, election broadcast, write fan-out and discovery payloads, because every node holds every other and filters nothing
      *shipped state, derived as the cost*
- [ ] **ch26** At a thousand nodes on a 1.23-second tick: 999 connections per node, 499,500 sockets, 812,195 liveness calls per second, 526 nodes in a half-level write
      *derived - arithmetic on measured per-call costs*
- [ ] **ch26** Two tiers in groups of about 32: 31 connections per node, 61 for a relay-role node, 15,972 sockets, 25,972 calls per second, 16 nodes per write - about thirty-one times better
      *derived*
- [ ] **ch26** Group size lands on the square root because worst per-node degree is the group size plus the number of groups, minimised when they are equal; three tiers at ten thousand give about twenty-one per node
      *derived*
- [ ] **ch26** The four boundary faults are one mistake: a loop that enumerated peers where it meant members
      *derived from the four fixes*
- [ ] **ch26** Every dial rule is a claim about another cluster's present state, knowable only as of the last answer
      *derived from the five fixes*
- [ ] **ch26** A thousand nodes in one cluster is arithmetic, not a run
      *derived - stated as the limit of the claim*
- [ ] **ch27** Swapping the view for each copy table cannot work, because replacing a view takes an exclusive lock while a writer on the view holds a row-exclusive lock until its transaction ends, so a writer would wait on itself
      *derived - the reason revisions eleven to thirteen were dropped*
- [ ] **ch27** Partitions fail the same way, because attaching one takes an exclusive lock on its parent
      *derived*
- [ ] **ch28** A function and the table it is bound to are rows in the same cluster, so no separate deployment can drift from the schema it reads
      *derived*
- [ ] **ch28** A planner that scans a node not holding the table reads the empty result as no matching rows rather than not here, and under-reports without a single error
      *derived - the project's own reasoning for the flag*
- [ ] **ch28** An analytical copy is outside the reconciliation, outside the commit levels, and accumulates rows the transactional side has deleted
      *derived, and stated by the design as the application's problem*
- [ ] **ch29** Writing such a row already requires database access on that node
      *derived - the mitigating fact, not a defence*
- [ ] **ch29** A job replicates, survives a restart because it was never in memory, and is auditable without a separate audit mechanism
      *derived from the row-based design*
- [ ] **ch29** Chapter 26's thousand-node arithmetic has no estate
      *derived*
- [ ] **ch29** The nightly's trigger is the server's own source files, so a dependency or non-Rust change does not by itself produce a run
      *derived - this book's reading of the mechanism, not a defect the project records*
- [ ] **ch30** Nine of the nineteen claims are the author's positions rather than measurements
      *derived - counted from the verdict column above*
- [ ] **ch2.01** No published figure gives the length of a roll, and so none the length of the mixed window
      *derived - the absence is the finding; no document read gives a duration, on any cluster size, and R3 forbids supplying one*
- [ ] **ch2.01** The mixed window is at least the sum of the per-node runs, plus the thirty seconds the worker waits on a node that is away
      *derived - arithmetic over the serial order and the away-wait. No source adds them up, and the chapter no longer calls the sum documented*
- [ ] **ch2.01** The window is bounded from above by the migration, not by the cluster
      *derived from the two bounds either side of it*
- [ ] **ch2.01** The magnitude of failing writes across a real mixed window, as a share of the offered load
      *derived - the mixed-window test asserts the behaviour and publishes no numbers, so the chapter states the gap instead of estimating*
- [ ] **ch2.01** An incompatible change breaks the unmigrated and the migrated halves at once, so no deployment order rescues it
      *derived - the strictness rule and the classification taken together; no source states it in one sentence*
- [ ] **ch2.01** What a cluster whose nodes disagree about a column loses is the consistency check, not the data path
      *derived - the three gate properties taken together. This is the narrow form of the chapter's thesis, against the stronger one queued in group B*
