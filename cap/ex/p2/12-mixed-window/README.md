# 12-mixed-window - the write that fails is the one from the node that is ahead

**Class: Simulated** - `window.py` is a self-contained program with no database,
no cluster and no socket. **It was run for this book and the output below is its
real output**, pasted as it came back. It models one rule and is evidence about
this chapter's argument, never about the product's code. `lab.sh`, the same
thing on a real party, **was not run**: the authoring machine has no PostgreSQL,
no container runtime and no cluster, so **no output is shown for it anywhere**.
**Requires:** for `window.py`, `python3` and nothing else - no arguments, no
environment, no network, and it is deterministic. For `lab.sh`: a three-node
lab, `psql` on the node you run it from, `NODE1` (the leader) `NODE2` `NODE3`
and `YX_DB` in the environment, and `mw_t` registered as a synced table between
its two halves.

**Chapter:** 2.12, *Why schema is the hard part of high availability*
**Supports:** the section *Replication is stricter than reading, and that is the
cluster's difference* - the asymmetry by origin, that a failed write leaves
nothing behind, and that nothing fails once every node has the change. Also
*Two schemas at once, for as long as the roll takes*, for the window being a
state the cluster is correctly in rather than a fault.

## What it shows

One nullable column, added to one member of a party at a time, with a write
offered from every origin in between. The rule being modelled is one line, and
it is the only thing in the program:

> a row carries every column of the node it was written on, and **a member
> never drops a column it does not have**

**Shipped**, decided 2026-10-12 and strict - `yt-cluster/sge_worker.md` section 6
and the *Today* section of `sge/rollout.md`. The consequence the chapter argues
from is that "backward compatible" is a statement about *reading* and
replication is stricter than reading: a nullable column the application never
sets still changes what a statement from that node names.

The three invariants the program checks are the ones a real cluster is asserted
against. **Tested** - `yt-cluster-lite/tests/topology/32_schema_change.sh`, its S2:
it records the id of every write that failed during a roll, asserts that no node
holds a row for any of them, and asserts that none failed more than thirty
seconds after the roll ended. That script is **held out of the nightly group
run** on the owner's call since 2026-10-12 and is run by hand meanwhile
(`topology/run_a.sh`, lines 145 to 147), so the rule is asserted by a check that
does not gate a build today. The program below does not change that; it shows
what the rule implies, on three members, with nothing hidden.

### The real output of `window.py`

```text
the mixed window, one nullable column, a party of 3
leader n1, roll order n2 then n3 then n1, the column added: note (nullable)
==============================================================
before the roll            | origin | names     | outcome
                           | n1     | 3 col     | commits on all 3
                           | n2     | 3 col     | commits on all 3
                           | n3     | 3 col     | commits on all 3
--------------------------------------------------------------
tick 1: alter table sc_t add column note   on n2 only
        n1: id+v+code
        n2: id+v+code+note
        n3: id+v+code
window: 1 of 3 migrated    | origin | names     | outcome
                           | n1     | 3 col     | commits on all 3
                           | n2     | 4 col     | fails: n1,n3 lack note
                           | n3     | 3 col     | commits on all 3
--------------------------------------------------------------
tick 2: alter table sc_t add column note   on n3 only
        n1: id+v+code
        n2: id+v+code+note
        n3: id+v+code+note
window: 2 of 3 migrated    | origin | names     | outcome
                           | n1     | 3 col     | commits on all 3
                           | n2     | 4 col     | fails: n1 lacks note
                           | n3     | 4 col     | fails: n1 lacks note
--------------------------------------------------------------
tick 3: alter table sc_t add column note   on n1 only
        n1: id+v+code+note
        n2: id+v+code+note
        n3: id+v+code+note
window closed: 3 of 3      | origin | names     | outcome
                           | n1     | 4 col     | commits on all 3
                           | n2     | 4 col     | commits on all 3
                           | n3     | 4 col     | commits on all 3
--------------------------------------------------------------
after the roll             | origin | names     | outcome
                           | n1     | 4 col     | commits on all 3
                           | n2     | 4 col     | commits on all 3
                           | n3     | 4 col     | commits on all 3
==============================================================
writes offered 15, committed 12, failed 3
I1 a failed write left no row on any member ....... PASS
I2 nothing failed once every node had the change .. PASS
I3 every committed write is on every member ....... PASS
==============================================================
the asymmetry, by origin:
  n1: 5 committed, 0 failed
  n2: 3 committed, 2 failed
  n3: 4 committed, 1 failed
an origin that has migrated fails while any member has not;
an origin that has not names only columns every member has.
```

### What the three numbers at the bottom are, and are not

They are a property of this model under this schedule, and nothing else:
fifteen writes offered because the program offers one per origin in five rounds,
three of them refused. **They are not a measurement of a cluster, and no source
publishes one.** How many writes fail across a real mixed window, as a share of
the offered load, is on this chapter's list of things to verify before
publication. Read the shape rather than the count: the failures are all from
origins that have migrated, they stop exactly when the last node has the
column, and the leader - migrated last - never fails a write at all.

That last line is the operationally useful one. The roll order puts the leader
last, so the node most applications write through is the node whose writes keep
committing for the whole window. **Shipped** - the order is the origin, then the
followers, the leader last, `sge_worker.md` section 5.

### What a real cluster says when the write fails

The refusal is the ordinary party refusal, not a schema error. **Shipped**, the
format strings are in `ytserv/locales/en.yml`:

| line 1226 | `no response from any nodes on PREPARE` |
| line 1227 | `YT-E1831 party short: %{received} of %{sent} member(s) committed, %{need} needed - a member left the party at its statement (stopped?) - retry` |
| line 1228 | `no response from any nodes` |

These are the format strings as the locale file holds them, cited so that a
reader knows what to grep for. **No captured transcript appears anywhere in
this directory**, because nothing here was run against a server.

### The operator's obligation, and the design that would remove it

For the length of a roll, either pause writes to the changing table or let the
application retry. **Shipped** instruction, `sge_worker.md` section 6; there is
no cluster-side quiesce of a single table. A forced roll with writes to the
changed tables paused is **design**, decided 2026-12-01 in `sge/rollout.md`
answer 8, alongside the relaxation of the strictness rule itself - answer 7,
where a member that has not migrated would drop a column the roll's diff names as
new, but only while the row holds that column's default or NULL. Nothing of
either is built.

## How to run it

The simulation, which is what the output above came from:

```sh
python3 window.py
```

No arguments, no environment, no network. It prints the same thing every time.

The lab half, which was not run:

```sh
export NODE1=... NODE2=... NODE3=...        # NODE1 is the leader
export YX_DB=app
sh lab.sh                                   # creates mw_t on all three, stops
# register public.mw_t as a synced table, then:
REGISTERED=1 sh lab.sh
```

It stops after creating the table on all three nodes, because registering a
table is the operator tool's job and not this script's to guess;
`yt-cluster-lite/tests/it_init.sql` is the reference for what a fresh node needs. It
drops `mw_t` on all three at the end, changes no configuration row and restarts
nothing.

## What to look for when `lab.sh` is run

- **The failures are all from migrated origins.** A write offered from a node
  that has not migrated commits throughout - that is the asymmetry, and it is
  the half a reader is most likely to get backwards.
- **`I1 ... PASS` with a non-empty id list.** A pass over an empty list means no
  write failed, which on a real cluster means the window was missed, not that
  the rule is wrong. The script prints the ids so the two cannot be confused.
- **Every line of the `after the roll` block saying committed.** That is I2, and
  a single failure there is the interesting result in this directory.
- **The error text.** If a failed write reports something other than a party
  refusal - a parse error, say, or a constraint - the mechanism is not the one
  modelled here and the finding belongs in the chapter, not in this README.

## What it cannot show

**`window.py` is not the product.** It models one rule in about a hundred lines
and gets the right answer by construction. It cannot discover that the rule is
implemented differently, that the refusal arrives as a different error, or that
a particular PostgreSQL version behaves unexpectedly. Only `lab.sh` on a real
party can, and it has not been run.

**Neither half times anything.** The length of the mixed window is the quantity
this chapter says no source publishes, and a model with ticks instead of seconds
cannot supply it. The lower bound the chapter derives - a roll is serial, so the
window is at least the sum of the per-node runs, plus 30 s for each node that is
away - is **derived** from the mechanism in `sge_worker.md` section 5 and is not
measured here.

**It uses INSERT only.** `32_schema_change.sh` also asserts UPDATE and DELETE
after a column has been dropped, because those send only the changed and key
columns and the dropped-column defect it found behaved differently for each
(`yt_cluster.c`, deb 1.18.84). That belongs to `ex/p2/12-expand-contract/`.

**It says nothing about ordering.** Which side of a subterm a migration lands on
is the harder problem and is **not built** - `sge_worker.md` section 10 and
`yt-cluster/rdbm.md` section 3, a file headed "Analysis only - nothing here is
implemented". A model of column shape cannot speak to it.

## Source

`yt-cluster/sge_worker.md` section 0, section 5 and section 6 - the one rule, the
roll order, the strictness decision of 2026-10-12, the two things that hold, and
the operator's obligation. `yt-cluster-lite/tests/topology/32_schema_change.sh` - its
header states the mixed-window write rule in full, and its S2 is the assertion
this program's I1 and I2 model; `topology/run_a.sh` lines 145 to 147 for the hold
of 2026-10-12. `ytserv/locales/en.yml` lines 1226 to 1228 for the refusal's
format strings. `sge/rollout.md`, *Today* and answers 7 and 8, for the design
that would relax the rule and the forced roll with writes paused, both dated
2026-12-01 and unbuilt. `yt-cluster-lite/tests/it_init.sql` for what a fresh node
needs. `ex/README.md` defines the four classes.
