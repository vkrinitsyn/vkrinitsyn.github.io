# 18-lease-refused - the narrow heuristic, measured for narrowness

**Class: Simulated** - `eligible.py` is a self-contained program, no cluster,
no database, run on the authoring machine, and the output below is its real
output. `refusals.sql` needs a cluster, was **not run**, and shows no output.
**Requires:** Python 3 for `eligible.py`. `refusals.sql` needs a cluster node
and two encoded levels from the operator tool, passed as `-v below=` and
`-v sc_on=`.

**Chapter:** 1.18, *Speedup: local leader, node 0, cluster WAL, HPC*
**Supports:** §The lease, and what it refuses - the heuristic's conditions, the
statement-and-key-type table, the two bounds on every grant, and the two kinds
of lease at two levels - and §What an operator should actually do, items 2 and
3.

## What it shows

The chapter gives the lease's conditions as six paragraphs and a table: which
statements and key types get what, two bounds on every grant, two lease kinds
at two consistency levels, and a heuristic that watches rather than being
asked. Prose that decides something can be encoded, and encoded prose can be
run over a schema. The schema to hand is chapter 17's, which was assembled to
cover every shape the *level* decision has - so it is a fair sample rather than
one chosen to make a point.

**Zero of seven tables can hold the heuristic's key lease, and no two are
refused for the same reason.** `accounts` and `postings` are one configuration
field short *and* are written from more than one node. `sessions` and
`products` sit below sequential consistency, where neither kind of lease
exists. `events` is at `none`, so there is no check-in to amortise at all, and
an insert on a uuid key is not leased anyway. `rates` is at the right commit
level and is written monthly, so the heuristic's ten check-ins in two seconds
never happen. And `patients` is **undecidable from the book**: chapter 17's
table does not give that row's sequential-consistency field, so the rule cannot
be applied - the same kind of finding `ex/p1/17-six-tables` turned up about the
`rates` row, and found the same way, by encoding the procedure instead of
reading the answer.

That is not a criticism of the feature. The chapter says the heuristic is
narrow on purpose, and this is *how* narrow: the target is a hot keyed table,
at the top consistency level, written repeatedly from one node that is not the
leader. A schema built to cover every level decision happens to contain no
instance of it.

**The level is a gate, not a parameter.** Of the 36 combinations of statement,
key type and consistency level, 32 are refused - 8 of them by the level alone,
where the same statement on the same key type is leased one level up, and 24 by
the statement or the key type, which no level rescues. A `DELETE` is refused at
every level on every key type: the only row of the chapter's table with no
exceptions.

**The one-field change does not work, for the reason that was always the real
one.** `accounts` is the near miss - integer key, written constantly, one field
below the level the key lease needs - so arm it and re-run the rules. Still
refused: chapter 17 answers question 3 for that table as *more than one*
source, and the heuristic needs no other node modifying the table in the
window. A table written from every node cannot hold a key lease at any level,
and no configuration changes that, because it is a property of the
application's routing. Which makes the lease and `ex/p1/17-second-writer` the
same subject approached from opposite ends.

**And arming it is not free where it does work.** Chapter 16's rule is that a
transaction runs at the strongest level among the tables it writes, so raising
`accounts` to the third level raises every transaction that writes `accounts` -
three of the six in chapter 17's own transaction table. What the third level
costs against the second is **not published anywhere in this book**. Arming a
lease to make writes cheaper, at the price of a level whose cost is unmeasured,
is a trade an operator cannot currently evaluate. That is a gap in the
measurements rather than in the design, and it is the most useful thing in this
directory.

**Which bound actually binds, and it is not either of the two the chapter
names.** At the chapter's own best measured rate - 62.0 tps times `prices.py`'s
3.03 write statements, so 187.9 statements a second - the twenty-second horizon
is about 3,757 subterms and the half-a-term bound only overrides it below 7,514
remaining. But a uuid or text key gets *actual keys*, capped at a hundred, and
a hundred **distinct** keys is 0.53 seconds at that rate: short of the horizon
by a factor of **38**. So the two key cases differ in kind and not in degree. An
integer key gets a frame and the lease lasts the twenty seconds it says; a
text key gets a lease that lasts until the workload has touched a hundred and
one distinct keys, which is amortisation only if the table is hot on few keys.
Nothing in the configuration distinguishes those two workloads - and the
heuristic, which does watch, watches *tables* rather than key spread. The
question that would settle it is one afternoon on a real cluster: for a
text-keyed table, what is the distinct-key rate? Below about 5 a second the cap
is slack.

## `eligible.py`, as run

```

============================================================================
1. the rules, run over chapter 17's seven tables
============================================================================

  accounts, postings  "written by the application, from any node", in the
                      ledger transaction; taken at the measured rate below
  sessions            "rewritten on nearly every request" - the same rate,
                      one write per request
  products            "one back-office path writes it" - taken as one price
                      change a minute
  events              "every node, at high volume" - the ledger rate again
  patients            the nodes in one jurisdiction, taken at a twentieth of
                      the ledger rate
  rates               "an operator, monthly" - one write per 30 days

  Writes per second at the chapter's own best measured rate:
  62.0 tps x 3.03 write statements = 187.9 statements per second,
  so about 376 per two-second window.

  table         key      sc  sources        lease
  ------------------------------------------------
  accounts      int      on        3           no
  postings      int      on        3           no
  sessions      int     off        1           no
  products     text     off        1           no
  events       uuid       -        3           no
  patients      int       ?        1    UNDECIDED
  rates        text      on        1           no

  and the rule that decided each one:

  accounts
     sequential consistency is `on`, and the key lease needs the third
       level
     3 nodes write this table, and the heuristic needs no other node
       modifying it in the window
  postings
     sequential consistency is `on`, and the key lease needs the third
       level
     3 nodes write this table, and the heuristic needs no other node
       modifying it in the window
  sessions
     below sequential consistency, so neither kind of lease is available
  products
     below sequential consistency, so neither kind of lease is available
     about 0.02 writes per 2 s window, and the heuristic needs 10 in a row
  events
     commit level `none`: no cluster number is taken, so there is no
       check-in to amortise
     and insert on a uuid key is not leased
  patients
     chapter 17 does not give this table's sequential consistency field,
       so the rule cannot be applied
  rates
     sequential consistency is `on`, and the key lease needs the third
       level
     fewer than 0.01 writes per 2 s window, and the heuristic needs 10 in
       a row

  granted 0, refused 6, undecided 1, of 7

  Zero. Not one table in the book's own worked schema can hold the
  heuristic's key lease, and no two of them are refused for the same
  reason:

    accounts, postings   the level is `on` and the key lease needs the
                         third one - AND more than one node writes
                         them, which the heuristic forbids by itself
    sessions             below sequential consistency entirely, so
                         neither kind of lease exists there
    products             the same, and a back-office path writing
                         one price a minute never produces ten
                         check-ins in two seconds either
    events               `none`: there is no check-in to amortise,
                         and an insert on a uuid key is not leased
    rates                the level is `on`, and an operator writing
                         monthly never produces ten check-ins in two
                         seconds
    patients             undecidable from the book

  That is not a criticism of the feature. It is a statement of what
  the feature is FOR, and the chapter says so in its own words - the
  heuristic is narrow on purpose. What the enumeration adds is how
  narrow: the target is a hot keyed table, at the top consistency
  level, written repeatedly from one node that is not the leader. A
  schema assembled to cover every shape of the LEVEL decision
  happens to contain no instance of it.

============================================================================
2. the whole decision space
============================================================================

Three statements, four key types, three consistency levels. Every
combination, with the heuristic's other conditions satisfied, so this
is the ceiling on what the rules can grant.

  block           1 of 36  ( 2.8%)
  capped_set      2 of 36  ( 5.6%)
  frame           1 of 36  ( 2.8%)
  refused        32 of 36  (88.9%)

  statement, key   sc off   sc on    sc leases  
  ----------------------------------------------
  insert int       -        -        block      
  insert uuid      -        -        -          
  insert text      -        -        -          
  insert other     -        -        -          
  update int       -        -        frame      
  update uuid      -        -        capped_set 
  update text      -        -        capped_set 
  update other     -        -        -          
  delete int       -        -        -          
  delete uuid      -        -        -          
  delete text      -        -        -          
  delete other     -        -        -          

  Two things the table makes obvious that the prose does not:

  * The consistency level is a GATE and not a parameter. Of the 36
    combinations, 32 are refused. 8 of those are refused BY THE
    LEVEL ALONE: the same statement on the same key type is leased
    one level up. The other 24 are refused by the statement or the
    key type, and no level rescues them.
  * A DELETE is refused at every level and on every key type. It is
    the only row of the statement table with no exceptions, which is
    worth knowing before designing around it.

============================================================================
3. the one-field change, and what chapter 16 says it costs
============================================================================

`accounts` and `postings` are the schema's near misses: integer keys,
written constantly, at sequential consistency `on` - one field short
of the level the key lease needs. So arm it. The chapter says arming
is a property of the table now rather than a global switch, which is
exactly one configuration field on one table.

  accounts   at sc=leases -> still refused
                 3 nodes write this table, and the heuristic needs no
                 other node modifying it in the window
  postings   at sc=leases -> still refused
                 3 nodes write this table, and the heuristic needs no
                 other node modifying it in the window

  Still refused, and now for the reason that was always the real one:
  chapter 17 answers question 3 for these tables as `more than one`
  source. The heuristic needs no other node modifying the table in
  the window. A table written from every node cannot hold a key
  lease at any level, and no configuration changes that - it is a
  property of the application's routing, which is chapter 17's
  question 3 and `ex/p1/17-second-writer`'s whole subject.

  And the field change is not free even where it works. Chapter 16's
  rule: a transaction runs at the strongest level among the tables it
  writes. Raising `accounts` to the third level raises every
  transaction that writes `accounts` - which in chapter 17's own
  transaction table is three of six:

    post a payment                      accounts, postings
    post a payment, and log it          accounts, postings, events
    sign in, and touch accounts         sessions, accounts

  So the lease is bought by making three transactions stronger, and
  what the third level costs against the second is **not published**
  anywhere in this book. Arming a lease to make writes cheaper, at
  the price of a level whose cost is unmeasured, is a trade an
  operator cannot currently evaluate. That is the finding, and it is
  a gap in the measurements rather than in the design.

============================================================================
4. which bound actually binds
============================================================================

Every grant carries two bounds: about twenty seconds of subterms, and
no more than half the subterms left in the term. For a uuid or text
key there is a third, and it is the one that matters: a hundred
actual keys.

  statements per second at the measured rate     187.9
  the 20 s horizon is therefore about            3757 subterms
  which the half-a-term bound overrides below     7514 remaining

  a capped set of 100 DISTINCT keys covers         0.532 s
  so against the horizon it is short by a factor of 38

  Which is the whole difference between the two key cases, and it is
  a difference in kind:

  * An INTEGER key gets a FRAME - a range - so the horizon is the
    binding bound and a lease lasts the twenty seconds it says.
  * A UUID OR TEXT key gets ACTUAL KEYS, so the lease lasts until the
    workload has touched a hundred and one distinct keys. If the
    workload spreads over keys, that is half a second at this rate
    and the lease is re-granted 38 times inside one horizon, which
    is not amortisation.

  And the case where it works is the realistic one, which is why the
  heuristic WATCHES rather than being asked: a hot table is usually
  hot on a few keys. A hundred keys rewritten repeatedly is a lease
  that lasts; a hundred keys written once each is a lease that
  expires before the grant is worth the request. Nothing in the
  configuration distinguishes those two workloads - only the
  heuristic's own observation does, and it observes TABLES rather
  than key spread.

  That is a question this book cannot answer and a real cluster could
  in an afternoon: for a text-keyed table, what is the distinct-key
  rate? Below about 5 distinct keys per second the cap is slack.

============================================================================
5. what this cannot show
============================================================================

* It encodes the rules AS THE CHAPTER STATES THEM. Where the chapter
  is approximate - 'about twenty seconds', 'up to a hundred' - the
  code is approximate in the same place, and where the chapter is
  silent the code refuses rather than guessing.
* No grant is observed. The book documents no read surface for the
  leader's lease registry, so nothing here or in refusals.sql can
  show that a lease was or was not granted. That is the single
  biggest limitation of this directory and refusals.sql says so in
  its own words.
* The write rates in part 1 are taken from how the chapter describes
  each table's workload, scaled by one measured throughput figure.
  They are the right order of magnitude and they are not
  measurements. Only `rates` and `products` depend on them at all -
  the other five are refused by rules that do not involve a rate.
* The thresholds are defaults. The chapter says each is
  configurable, and it also says there is no sensitivity study, so a
  cluster tuned differently decides differently and this file would
  have to be re-run with its numbers.
* `patients` stays undecided rather than being guessed at. One
  missing field in one table of the book, found the same way
  `ex/p1/17-six-tables` found the `rates` row: by encoding the
  procedure instead of reading the answer.

all assertions hold.
```

## How to run it

```sh
python3 eligible.py               # no arguments, no dependencies

psql -f refusals.sql -v below=<encoded, sc off> -v sc_on=<encoded, sc on>
```

## What to look for

- **In `eligible.py` part 1, the `why` block rather than the verdict column.**
  Seven `no`s is one line of output; seven *different* reasons is the finding.
  A feature refused once for one reason might be unlucky; refused seven times
  for six reasons it is aimed somewhere else.
- **That `patients` prints `UNDECIDED` and not a guess.** The field is missing
  from the book, not from the rules.
- **Part 3's two paragraphs are the operator's actual decision**, and they
  point in opposite directions: the lease is gated on a level, and raising the
  level reprices every transaction that touches the table. The second cost is
  unmeasured, so the decision cannot be made from this book.
- **Part 4's factor of 38.** It is the one place the chapter's own numbers,
  multiplied out, say something the chapter does not: for a non-integer key the
  cap binds first, and by a wide margin.
- **In `refusals.sql`, section 1 is the part that cannot be got wrong.** The
  key class comes out of `pg_constraint` and `pg_type`, so it is a catalogue
  fact rather than a reading of the chapter - and it reports a composite
  primary key as `composite`, a shape the chapter's table does not name at all.
- **Section 3 is the same rules as `eligible.py`, written in SQL.** Two
  independent implementations of one piece of prose that agree is a check on
  the reading; a disagreement would have meant one of them had misread
  something.
- **Section 4's three statements all succeed.** That is the point of the file:
  a refused lease is not an error, it is an absence.

## What it cannot show

- **No grant is observed, and nothing here can observe one.** This book
  documents no read surface for the lease registry on the leader, so nothing
  can confirm that a lease exists or that one does not. That is the single
  biggest limitation of this directory, both files say so, and
  `ex/p1/18-three-checkins` says the same thing in capitals about its own
  middle row.
- **The rules are encoded as the chapter states them.** Where the chapter is
  approximate - "about twenty seconds", "up to a hundred" - the code is
  approximate in the same place, and where the chapter is silent the code
  refuses rather than guessing.
- **The write rates in part 1 are derived from prose**, scaled by one measured
  throughput figure. They are the right order of magnitude and they are not
  measurements. Only `rates` and `products` depend on them at all; the other
  five are refused by rules that involve no rate.
- **The thresholds are configurable defaults with no sensitivity study**, which
  the chapter says itself. A cluster tuned differently decides differently, and
  this file would have to be re-run with its numbers.
- **Nothing here measures what a lease is worth.** The chapter records that the
  lease has no throughput measurement under contention at all;
  `ex/p1/18-amend-rollback` prices the one decision inside it that can be
  reasoned about without a measurement.
- **`refusals.sql` reads the gating field by pattern match**, and says before
  the verdicts that an empty match makes them worthless. Which field carries
  the third consistency level depends on the build.

## Source

The heuristic's conditions and thresholds, the statement-and-key-type table,
the twenty-second horizon, the half-a-term bound, the hundred-key cap, the two
lease kinds at two levels, the removal of the global arming knob, and that the
lease has no throughput measurement are chapter 18's §The lease, and what it
refuses, from `yt-cluster/pre-checkin.md`. The seven tables with their levels,
their question 3 answers and their workloads are chapter 17's. The
strongest-level rule is chapter 16's. The 62.0 tps is chapter 18's own best
measured row and the 3.03 statements is `ex/p1/18-three-checkins/prices.py`'s
estimate. `inet`, `pg_constraint`, `pg_type` and composite primary keys are
documented PostgreSQL. The encoded rules, the 36-combination enumeration, the
one-field experiment and the factor of 38 are this file's and are **derived**.
