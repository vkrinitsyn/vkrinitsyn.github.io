# 23-schema-gate - the assertion is an equality, because a lower bound passes on the 305-report bug

**Class: Illustrative** - `schema-gate.sh` needs a cluster. **It was not run
for this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and -
because this book names neither - `STATS_SQL` and `SCHEMA_SQL`. `ALERT_SQL` is
optional. It **drops a column on one node out of band**, putting that node's
schema out of step with the cluster on purpose, and puts it back in phase 5.

**Chapter:** 1.23, *Divergence, and how a copy is repaired*
**Supports:** §Four false alarms, and one that fired three hundred times -
for what a wrong detector costs and the 305/25 incident; §The skip rule: do
not call a moving target divergent, for the family of gates this one belongs
to; §Detection is the apply, not a scanner, for what the sweep is doing when
the schemas disagree.

## What it tests

### One cause, one report - and why the number has to be exactly one

A missing column is one cause with a per-row appearance: every row on the node
that lacks it differs from its copies. A detector that walks rows would report
all of them. The chapter has already priced that behaviour, in the Jepsen
finding that fired hardest:

> The node had lost its record of nearly every subterm of that term, pulled
> them all again over rows that already held them, and read each as diverged:
> **305 divergence reports on one node and 25 rows blocked for audit.** Elle
> still found the history valid and every copy equal at the end - the data was
> fine; the *bookkeeping* was ruined.

And the lesson it draws: "**a wrong detector is expensive in a specific way.**
It blocks rows that were fine, it files critical alerts, it consumes an
operator's attention, and it looks exactly like a detector that is right."

*Reasoning, and it is the whole reason this directory is written the way it
is.* That means the obvious assertion is wrong. "At least one report" is
satisfied by the 305-report behaviour. So is "a difference was detected". Only
an **equality** separates a gate that stops at the schema from a detector that
walks every row and finds the same cause `ROWS` times:

| assertion | passes on a gate | passes on 305-report behaviour |
|---|---|---|
| "something was detected" | yes | **yes** |
| "at least one report" | yes | **yes** |
| `schema differences == 1` | yes | no |
| `divergent rows == 0` | yes | no |
| `rows blocked == 0` | yes | no |

`ROWS` defaults to 500 for the same reason: if a row-based report does fire,
the number should be unmistakably 500 and not something that could be read as
a rounding error.

### The half the lesson implies and does not state

*Reasoning.* One report is cheaper than 305 and is not yet actionable. Does
the report name **which column** on **which node**? On a table with sixty
columns across nine nodes that stops being pedantry, and it is the same
argument chapter 22 makes about a refused split having to *name* the table
that would diverge - a refusal an operator cannot act on has solved the cost
problem and not the attention problem. Phase 4 says to read the report's text,
not just its count.

### The control, which is one DDL statement away

*Reasoning, and it is what makes a clean phase 4 mean anything.* A gate that
reports nothing and a sweep that is not looking at this table produce the same
output. So phase 5 adds the column back: the schema matches again, but the
values on that node do not - every row there now holds a null label where the
others hold text. The same table, the same nodes, one `ALTER TABLE` apart, and
the two readings should be **opposites**:

| | phase 4, column missing | phase 5, column back and empty |
|---|---|---|
| schema differences | 1 | 0 |
| divergent rows | 0 | `ROWS` |

If both phases report nothing, the sweep is not looking at this table and
neither phase meant anything. That is the failure mode a single-phase version
of this check could not tell from success.

### And the zero from the other half of the chapter

`rounds` and `checked` must have moved against phase 1. A schema report of 1
with zero rounds is not a gate working - it is nothing happening, which is
exactly the healthy-looking zero that hid a repair that had never run.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=gated ROWS=500
export STATS_SQL="select rounds, checked, divergent, repaired, blocked
                    from <the repair counter surface>"
export SCHEMA_SQL="select ... from <the schema difference surface>"
export ALERT_SQL="..."        # optional, to count alerts filed
./schema-gate.sh
# then drop the table everywhere - and if the run was interrupted between
# phases 3 and 5, that is also how the dropped column goes away
```

Whether the schema report is a distinct surface or a row in the same one as
the counters is itself something a run finds out: chapter 23 says a missing
column is "reported as one schema difference rather than many divergent rows",
so something reports it, but **no relation is printed in this book.**

## What to look for

**Three equalities in phase 4**: schema differences `== 1`, divergent rows
`== 0`, blocked `== 0`.

**Whether the report names the column and the node.**

**Phase 5 reporting roughly `ROWS` divergent rows** - the control. Opposite
readings one DDL apart is the confirmation; two silent phases is the refutation.

**`rounds` and `checked` moving at all.**

**A refused `ALTER TABLE` in phase 2** would be its own finding: it would mean
the schema cannot be taken out of step this way and the gate is enforced at
DDL rather than at the sweep. The script stops and says so.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.** The equality-versus-lower-bound argument, the naming
requirement and the phase 5 control are reasoning about how to test the
claim - not results.

**It tests one shape of schema difference.** A dropped column is the easiest
to create and the easiest to reverse. A column of a different *type*, a
different default, a changed constraint, or a column present on both sides in
a different position are all schema differences the gate may or may not treat
the same way, and none of them are exercised here.

**It says nothing about the four false alarms themselves.** Those need a node
killed between a commit and its log record, a two-phase step cut off by its
deadline, a later term's write over an older term's missing tail, and records
held undecided - every one of which needs kill timing and term control. They
are the Jepsen suite's, and the chapter cites it rather than this directory.

**And it cannot reproduce the 305-report incident**, which is the thing it is
written in reaction to. That needed a node restarted from a kill taking a
write before it had read its own log files. What this directory borrows from
it is the lesson about assertion shape, not the scenario.

## Source

Chapter 1.23, *Divergence, and how a copy is repaired* - §Four false alarms,
and one that fired three hundred times; §The skip rule: do not call a moving
target divergent; §Detection is the apply, not a scanner; §The repair had
never once run, for the zero phase 4 also has to rule out. Chapter 1.22 for
the refused split that has to name the table, which is the same argument about
an actionable report. Part 4, *SGE: schema in a cluster*, is where a schema
difference stops being a detection problem and becomes a migration one.
`ex/p1/23-corrupt-and-heal/` is the row-level counterpart. The evidence tags
for every claim the chapter makes are in `p1/23_status.md`.
