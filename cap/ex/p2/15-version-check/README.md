# 15-version-check - the four steps, and the ordering nothing supplies

**Class: Simulated** - `order.py` is a self-contained program, no database, no
files touched, run on the authoring machine, and the output below is its real
output. It ports ONE function, `semver_parse` from `sge/src/dbm_files.rs`, so
it is evidence about the chapter's argument - that an ordering has to be chosen
- and never about rppd's code, which performs no comparison at all. Where the
port and the crate disagree the crate is right and `order.py` is to be
corrected against it. `gate.sh`'s two pure-shell helpers, `expand` and
`sortkey`, were run on their own over `order.py`'s fourteen spellings and give
the same expansion and the same lowest of the five nodes; **the rest of
`gate.sh` and both SQL files were not run and show no output at all.**
**Requires:** Python 3 for `order.py` - nothing else, no arguments, nothing
written. The authoring machine ran it as `python order.py` on Python 3.11.4.
For the other three files: a three-or-more-node lab with rppd's tables
installed and the service running, `psql` reaching **every** node, the module
configured so a `yt:snapshot` check can run, the privilege to write
`rppd_function` on the deploy node, and `NODES`, `ORIGIN`, `YX_DB`, `FN_ID`,
`LEVEL` and `CODE` in the environment. `gate.sh read` writes one check row and
nothing else; `gate.sh deploy` is the only step that writes a function.

**Chapter:** 2.15, *Server functions and schema version requirements*
**Supports:** the section *The check is a process requirement, and what it
takes to meet one* - the four steps, and that their assembly is **derived**: no
source states the procedure and nothing in either repository runs it. It also
carries the sentence from *The declaration is three columns* that
`min_schema_version` is a `varchar(80)` no code parses, and the section *While
a roll is open there is no one cluster version to compare against*, by having
step 1 ask for the number and print that nothing computes it.

## What it shows

**The gate the contract describes needs one number, and the number does not
exist.** `min_schema_version`'s description in `rppd.yaml` says the value is
checked against what the whole cluster has deployed before install, and unmet
means not installed with the reason in `error` - three behaviours, all
**design**. Step 1 of `gate.sh` is what gathering that number costs: a check
row on one node, then one connection per node to read its own `sge_history`,
because a node writes rows with `target` naming itself and reads only rows
naming itself (**shipped**, `sge/src/dbm_log.rs`). There is no cluster-wide
version to select, and the two instruments that do ask across nodes answer
*same or different*, never *which version* - and are refused outright while a
roll runs, is halted or has left a node pending (**shipped**,
`yt-cluster/sge_worker.md` section 7). Step 1 therefore prints the sge state
first and says that a check written in that window comes back refused.

**Then the ordering, which is where a deploy written in an afternoon goes
wrong.** `min_schema_version` is a `varchar(80)`, and `sge_history.version` is
a `varchar(80)` too (**shipped**, `sge/src/hl_table.yaml`). Compare them as
strings and the comparison is the collation's, not the schema's. `order.py`
runs sge's own rule beside byte order on the same fourteen spellings:

- **Eight of the thirty-six pairs come out in a different order.** `1.10`
  against `1.4`, `1.9` against `1.10`, `10` against `3`, and a pre-release
  against its release.
- **The lowest of a five-node cluster is a different node.** Nodes at `1.10`,
  `1.9`, `1.4`, `2.0.0-rc.1` and `1.4.2`: sge's rule says the lowest is `1.4`,
  byte order says `1.10`.
- **Two of five gate decisions flip, in both directions.** At
  `min_schema_version = 1.10` byte order *installs* a body onto a cluster whose
  lowest node is at `1.4` - the failure the declaration exists to prevent. At
  `1.4` it *refuses* a body every node could run, which is the failure that
  gets a gate switched off by whoever is on call.

That is the chapter's "sge's semver rule is the one to copy, and copying it
deliberately beats inheriting a string comparison by accident", executed. The
rule itself is **shipped** with its own unit test (`flyway_file_names_parse`,
`sge/src/dbm_files.rs`, which asserts the empty string as `0.0.0` and that a
version which is not one is still an error); that it is the rule a deploy
*should* copy is the chapter's **asserted** position, not the product's.

**Four spellings a `varchar(80)` holds are not versions at all**, and sge errors
on them rather than guessing. A deploy has to decide the same four cases, and
`2-compare-and-deploy.sql` decides them by refusing: a part that is not a number
makes the verdict `refuse: min_schema_version is not a version`. Nothing
supplies that decision, which is the point - the column accepts `v1.4` and `x.y`
today and nothing complains, because nothing reads it.

**And `R` is not ordered at all, which is why there are two columns.**
`schema_git_tag` is identity, not ordering: a repeatable `R` script runs again
whenever its content changes and its content can change inside one version, so
no version number says which `R` ran (**shipped**, the column's own description
and `required_version`'s). Part 4 of the output has no "lowest tag" line to
print, and the only comparison a tag admits is equality - so one node at a
different `R` revision refuses under `R` and under `B` and is invisible under
`V`.

**The refusal is zero rows updated, because there is no other one.** The
documented deploy statement is one UPDATE (**shipped**, `rppd/README.md`), and
step 3 is that statement with the comparison moved into its WHERE. rppd writes
no reason for these columns and reads none of them: none of the three names is
in either of the loader's two column lists, and the row the loader builds has
no field for them (**shipped**, `rppd/rppd/src/rd_fn.rs`). The `error` column
the contract names is safe to write into from outside - rppd clears only its own
two reasons - but rppd never selects `error`, so a reason written there holds
nothing back. A deploy's refusal has to be the deploy's own, in its own exit
code.

**Step 3 also arms the one check that does fire.** `test_level` set with
`test_timestamp` nulled makes the master run the code's `test(level)` on this
deploy (**shipped** and **tested**, `yt-cluster-lite/tests/topology/92e_rppd_test.sh`
T1 and T3). What it does not do is refuse: rppd writes the stamp after updating
the log row with no reference to the outcome (**shipped**,
`rppd/rppd/src/rd_test.rs`), so step 3b reads the log row and the deploy decides.
`ex/p2/15-test-level/` is that half on its own.

**Step 4 is a GRANT and not a procedure.** Whoever may write `rppd_function`
decides which code runs and which secrets it may open, and rppd's own column
descriptions state that as the boundary rather than as advice (**shipped**,
`rppd/rppd/rppd.yaml`). Everything in steps 1 to 3 is one role's SQL, so the
gate is exactly as strong as who holds that role - which is the honest limit of
a check assembled out of SQL.

## `order.py`, as run

```
==========================================================================
Part 1 - what sge's rule makes of a version string
==========================================================================

A port of semver_parse, on the spellings a varchar(80) can hold. `grown`
is what the short form expands to; `key` is the precedence that orders it.

  written      grown        key or the error
  ""           0.0.0        0.0.0
  3            3.0.0        3.0.0
  1.4          1.4.0        1.4.0
  1.4.0        1.4.0        1.4.0
  1.4.2        1.4.2        1.4.2
  10           10.0.0       10.0.0
  1.10         1.10.0       1.10.0
  1.9          1.9.0        1.9.0
  2.0.0-rc.1   2.0.0-rc.1   2.0.0  pre-release, so below 2.0.0
  2.0.0        2.0.0        2.0.0
  1.4.2.1      -            ERROR not three numbers: 1.4.2.1
  x.y          -            ERROR not a number: x
  .5           -            ERROR not three numbers: .5.0.0
  v1.4         -            ERROR not a number: v1

  Four of these are not versions, and sge says so rather than guessing:
  an error from semver_parse ends the migration where sge reads it. A
  deploy comparing min_schema_version has to decide the same four cases
  for itself, because nothing decides them for it.

==========================================================================
Part 2 - the same strings in byte order
==========================================================================

Byte order is what a deploy gets without choosing: Python's `<` on two
strings, `C` collation in PostgreSQL, `sort` in a shell. Another
collation can order these differently again, which is the point: the
column's type supplies an answer and it is not the schema's answer.

  by sge's rule : 1.4  1.4.0  1.4.2  1.9  1.10  2.0.0-rc.1  2.0.0  3  10
  by byte order : 1.10  1.4  1.4.0  1.4.2  1.9  10  2.0.0  2.0.0-rc.1  3

  pairs the two orders disagree about: 8 of 36
    3            vs 10           sge: 3            lower; bytes: 10
    1.4          vs 1.10         sge: 1.4          lower; bytes: 1.10
    1.4.0        vs 1.10         sge: 1.4.0        lower; bytes: 1.10
    1.4.2        vs 1.10         sge: 1.4.2        lower; bytes: 1.10
    10           vs 2.0.0-rc.1   sge: 2.0.0-rc.1   lower; bytes: 10
    10           vs 2.0.0        sge: 2.0.0        lower; bytes: 10
    1.10         vs 1.9          sge: 1.9          lower; bytes: 1.10
    2.0.0-rc.1   vs 2.0.0        sge: 2.0.0-rc.1   lower; bytes: 2.0.0
==========================================================================
Part 3 - the gate, run both ways
==========================================================================

The quantity a gate honouring rppd.yaml's contract needs is "what the
WHOLE cluster has deployed", and the lowest of the nodes is the only
reading of it that is safe: a body must not run on the node that is
furthest behind. Five nodes mid-roll, and one function's declared
minimum, decided by each ordering.

  the nodes:
    n1  sge_history's highest version: 1.10         -> 1.10.0
    n2  sge_history's highest version: 1.9          -> 1.9.0
    n3  sge_history's highest version: 1.4          -> 1.4.0
    n4  sge_history's highest version: 2.0.0-rc.1   -> 2.0.0-rc.1
    n5  sge_history's highest version: 1.4.2        -> 1.4.2

  lowest by sge's rule : 1.4
  lowest by byte order : 1.10

  They are not the same node. A deploy that took the byte-order answer
  would believe the cluster is further ahead than it is.

  min_schema_version     sge rule   bytes
  1.4                    install    refuse     <- differ
  1.4.2                  refuse     refuse
  1.9                    refuse     refuse
  1.10                   refuse     install    <- differ
  2.0.0                  refuse     refuse

  Two of the five rows differ, and they differ in both directions. At
  1.10 byte order installs a body onto a cluster whose lowest node is at
  1.4 - the failure the declaration exists to prevent. At 1.4 it refuses
  a body every node could run, which is the failure that gets the gate
  switched off.

==========================================================================
Part 4 - and R is not ordered at all
==========================================================================

schema_git_tag is the other half, and required_version says which half
applies: V, R, B or NULL (rppd/README.md, "What a function requires of
the schema"). A tag is identity, not ordering, because a repeatable R
script runs again whenever its content changes and its content can
change inside one version - so no version number says which R ran. The
only comparison a tag admits is equality.

    n1  sge_history's script_tag: v1.4-r7    same
    n2  sge_history's script_tag: v1.4-r7    same
    n3  sge_history's script_tag: v1.4-r6    DIFFERS
    n4  sge_history's script_tag: v1.4-r7    same
    n5  sge_history's script_tag: v1.4-r7    same

  declared schema_git_tag : v1.4-r7
  every node agrees       : no

  required_version = 'R' : refuse - one node ran a different R
  required_version = 'V' : the Part 3 answer, which says nothing of r6
  required_version = 'B' : refuse, because R refuses
  required_version NULL  : install, which is what every row holds today

  There is no "lowest tag" line to print here, and that absence is the
  whole reason the declaration has two columns instead of one.
```

## How to run it

The model, which is what the output above is:

```sh
python3 order.py
```

No database, no arguments, nothing written. It prints the grammar, the two
orderings, the gate decided both ways, and the tag that is not ordered.

The four steps against a real cluster, which were **not** run:

```sh
export NODES="n1 n2 n3" ORIGIN=n1 YX_DB=app
export FN_ID=12 LEVEL=1 CODE=./body.py

sh gate.sh read                      # step 1: one check row, then every node
export CLUSTER_LOWEST=1.4            # what step 1 printed
export CLUSTER_TAG=v1.4-r7           # empty if the nodes disagree
sh gate.sh compare                   # step 2: the verdict only, no UPDATE
sh gate.sh deploy                    # steps 2 and 3: the gated UPDATE
sh gate.sh grants                    # step 4: who may write the table
```

`CODE` is the body being deployed; this directory ships none, because the body
is the reader's and `ex/p2/15-test-level/` has one. The two SQL files run on
their own as well:

```sh
psql -X -h "$ORIGIN" -d app -v check_id=0 -f 1-read-every-node.sql
```

`1-read-every-node.sql` reads and writes one check row. Only
`2-compare-and-deploy.sql` writes a function, and it commits in one
transaction so a refusal leaves the row exactly as it was.

## What to look for when it is run

- **The sge state printed before the check row.** `rolling` or `halted` means
  the check is refused, and the four steps cannot be run in that window at all.
  That refusal is the finding, not an obstacle to work around.
- **A node with no history, or a version nothing can parse.** `gate.sh` prints
  `?` for it and sorts it first on purpose: a node nobody can read is the node
  furthest behind. A gate that treated it as ahead would be worse than no gate.
- **`CLUSTER_LOWEST` against the highest version any node reports.** If every
  node agrees, the roll is finished and this is the easy case. The interesting
  run is one taken mid-roll, where they do not - and where the check row would
  have refused to tell you.
- **Zero rows updated from step 3.** That is the refusal. Anything that prints
  a reason is this directory's SQL printing it, not the product.
- **`error` on the function row after a refusal.** It will be unchanged. rppd
  clears only `RPPD-E175` and `RPPD-E176`, so a deploy may write its own reason
  there and keep it - and rppd will never read it back.
- **The test's log row after a deploy that passed the gate.** A non-null
  `error_msg` with `test_timestamp` set is the exact state the chapter is
  about: a mismatch detected, reported, stamped, and acted on by nobody.
- **The GRANT list differing between nodes.** Where `rppd_function` is a plain
  local table, as both public cluster checks say it is, its grants are per node
  too, and a node where one more role may write it is a node where the gate is
  weaker.

## What it cannot show

- **A product refusal.** There is none. Everything in steps 2 and 3 is the
  deploy's own SQL, and the chapter says so: rppd keeps the three columns and
  reads none of them.
- **That this is the right procedure.** The assembly is **derived** and no
  source states it. The requirement behind it is the author's own undated
  article (`cap/p4old/06`, closing section on CI/CD, item 5), written for a
  single database, naming the product by its older name, with no measurement in
  it - the weakest kind of source this book cites, and the chapter says that
  too.
- **Anything about rppd running.** `order.py` touches no database, and no node
  answered anything in this directory. There is no timing, no row count and no
  psql banner anywhere in it.
- **PostgreSQL's own answer to the string comparison.** Byte order here is
  Python's `<`, which is what `C` collation gives. Another collation can order
  these strings differently again; that it is not the schema's order either way
  is the claim, and a run on a real database under a real collation is the
  thing worth adding to this directory.
- **The one artifact that would carry both facts on one line.** sge 2.6.0,
  built 2026-12-01 and not released, starts a YAML snapshot with a mark holding
  the last `V` version applied and the tag the `R` scripts last ran with
  (**shipped** in that build, `sge/rollout.md`, `sge/README.md`). That is
  exactly what step 1 gathers the hard way, per database. Nothing reads it into
  `rppd_function`, and this directory does not pretend to.
- **Node against node.** What one node has deployed measured against its peers
  is the reserved compatibility chapter's axis, and the chapter hands it over
  rather than borrowing it.

## Source

`rppd/rppd/rppd.yaml` for the three columns and their descriptions - the
cluster-wide check before install, unmet meaning not installed with the reason
in `error`, the tag as identity and not ordering, `required_version`'s four
values, and the statement that this table's GRANTs are the boundary.
`rppd/README.md`, *What a function requires of the schema*, for the same table
of four values and the sentence that rppd only keeps these columns and reads
none of them; *Usage* and *Test a function* for the deploy statement step 3 is
built on. `rppd/release-notes/0.2.19.md` of 2026-11-04 for `required_version`
as a column of a function, stored only, and
`rppd/rppd-pg-c/pg_setup.sql` for the column comment repeating it.

`rppd/rppd/src/rd_fn.rs` for the loader's ten always-read columns and its
seventeen optional ones, with the comment saying why the second group exists -
none of the three names is in either list, and neither is `error`.
`rppd/rppd/src/rd_config.rs` (`held_back_errors`) for the clear scoped to
`RPPD-E175` and `RPPD-E176`, which is what makes `error` safe to write into
from a deploy. `rppd/rppd/src/rd_test.rs` for the stamp written whatever the
outcome.

`sge/src/dbm_files.rs` for `semver_parse`, which `order.py` ports, and for
`flyway_file_names_parse`, the unit test that asserts the empty string as `0.0.0`
and an unparseable version as an error. `sge/src/dbm_log.rs` (`load_ok`) for a
database's version read as the highest its history holds per target and catalog.
`sge/src/hl_table.yaml` for `sge_history`'s columns - `target`, `version` as a
`varchar(80)`, `script_tag`, `source_type` and `ok`. `sge/README.md`, *Schema
snapshot restriction notice*, and `sge/rollout.md` section on 2.6.0 for the
snapshot's mark and for 2.6.0, published 2026-12-02.

`yt-cluster/sge_worker.md` section 7 for `yt_info('E')`'s `sge` row, for each
node's `sge_history` holding that node's part only, for the check row's three
kinds and its `yt:same` / `yt:differs` outcome, for the 30-second no-answer
rule, and for checks being refused with `yt:failed` while a roll runs, is
halted or is left pending. Section 8 for a `yt:failed` row blocking the next
migration by design.
`yt-cluster-lite/tests/topology/92e_rppd_test.sh` for the deploy-triggered test
(T1, T3) and for `required_version` arriving one character wide and NULL unless
set (T7); `92_rppd.sh` and `92e_rppd_test.sh` both for the statement that
`rppd_function` is a plain local table on the cluster.

`cap/p4old/06-migrating-from-flyway-and-liquibase.md`, closing section on
CI/CD, item 5 - the requirement that an application's code be checked against
its database's version. **Asserted**: the author's own article, undated,
written for a single database before the cluster existed, with no mechanism and
no measurement in it.

Chapter 2.15 for the argument. `ex/p2/15-declare/` for the two sides of the
declaration side by side, `ex/p2/15-held-back/` for the one gate of this shape
that is built, `ex/p2/15-test-level/` for step 3's check on its own, and
`ex/p2/14-check-row/` for the check row this directory's step 1 writes.
