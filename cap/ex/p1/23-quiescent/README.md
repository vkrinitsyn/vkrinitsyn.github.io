# 23-quiescent - a check built so it cannot pass for the wrong reason

**Class: Illustrative** - `quiescent.sh` needs a cluster and a long wait. **It
was not run for this book**, because the authoring machine has no cluster, no
container runtime and no local PostgreSQL. Its run instructions are intact, so
running it is a matter of having the lab rather than of writing anything new.
**No output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** two or more nodes, `NODES` and `TBL` in the environment, and -
because this book names neither the counters nor the triggers - `STATS_SQL`
and `SET_TRIGGER_SQL`. `AGE_SQL` is optional and shortens an otherwise
production-length wait. It **corrupts a row on purpose** and then deliberately
leaves the table alone.

**Chapter:** 1.23, *Divergence, and how a copy is repaired*
**Supports:** §Self-healing was write-driven, not time-driven - the whole
section: the queue-driven scan, the table that stayed stale indefinitely, the
second pass over configured tables, first sight starting the clock, and the
live check built so it can only pass for the right reason.

## What it tests

### The defect was found by a question, not by a test

The chapter is explicit about where this came from: "Found while answering a
plain question - *is stale data recoverable eventually?* The answer was yes,
but only if something writes to the table again." The due-work scan iterated
the queue, the queue holds rows written on *this* node, and a node that merely
**missed** rows has nothing queued - so no round ran, no sweep happened, and
"a quiescent table stayed stale indefinitely, and the staleness was invisible
by the same zero that hid the repair."

*Reasoning.* That is a failure no amount of running the existing suite would
have surfaced, because every check in it writes to the table it is checking.
The write is how you set up the scenario, and the write is also what hid the
bug. A test estate assembled the obvious way has a blind spot exactly the
shape of this defect.

### The ordering is the design, and the chapter states the rule

> The live check for this is built so it **can only pass for the right
> reason**: the row-count trigger is set out of reach so that *only* the age
> path can fire, and the table is never written again after a row is corrupted
> out of band.

The script follows that in four steps whose order is not interchangeable:

| step | and what skipping it would cost |
|---|---|
| 1. put the row-count trigger out of reach | the corruption is itself a change; a default trigger could fire on it, and the sweep would not be attributable to age |
| 2. corrupt one row out of band | a write through the cluster would be replicated and agreed |
| 3. write nothing to the table again | the queue would have work, and the *old* code path would have passed too |
| 4. wait for the age trigger | - |

Step 1 before step 2 is the part worth stating, and phase 1 **exits** if the
trigger cannot be put out of reach rather than carrying on - a run whose pass
cannot be attributed to the age path is not a weaker version of this
experiment, it is a different one.

*Reasoning.* That is the transferable lesson here, and it is about test design
rather than about repair: most checks can pass for a reason other than the one
they are named after, and this one is constructed so that it cannot. The
chapter says so in a single clause and then moves on; it is the most reusable
sentence in the section.

### Four clauses in the expected reading, and the last is the easy one to skip

The chapter's expected result is "sweep, split, one divergent, one repaired,
**nothing else disturbed**". Phase 5 checks all four, and the row counts per
node are what makes the fourth real: a sweep that repaired by over-copying
would also leave the row correct. Note also that `divergent` and `repaired`
should each be up by **exactly one**, not at least one - more than that means
the sweep found differences this script did not create, and then the run is
about something else.

### The negative result needs care

*Reasoning.* The age path is meant to be slow, and deliberately so: the
chapter says first sight starts the clock rather than sweeping immediately,
"because otherwise every restart would sweep every table at once: a thundering
herd at the moment the cluster is least settled." So a run that ends with the
row still wrong may simply have been too short - and that looks exactly like
the defect the fix was for. `WAIT` defaults to 900s for that reason, and the
script says to raise it before concluding anything.

## How to run it

```sh
export NODES="host-a host-b host-c"
export TBL=quiet WAIT=1800
export STATS_SQL="select rounds, checked, divergent, repaired, blocked
                    from <the repair counter surface>"
export SET_TRIGGER_SQL="insert into public.yt_config (module, name, value)
                          values ('A', '...%s...', '<a huge row count>')
                        on conflict (module, name) do update
                          set value = excluded.value"
export AGE_SQL="..."     # optional - read or shorten the age period
./quiescent.sh
# then drop the table, and put the row-count trigger back if that setting is
# not per-table
```

`SET_TRIGGER_SQL` takes `%s` for the table name. Chapter 23 describes the two
triggers - a row-count one and an age one - and chapter 16 is per-table
configuration, but **no setting name for either is printed in this book**,
which is why the script requires the statement rather than composing it.

## What to look for

**That phase 1 succeeded.** Everything downstream depends on the row trigger
being out of reach *before* the corruption, and a run where phase 1 failed has
been stopped on purpose.

**`divergent` and `repaired` each up by exactly one.**

**The per-node row counts unchanged from phase 0** - "nothing else disturbed".

**`WAIT` before drawing a conclusion from a still-wrong row.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.** The blind spot in a write-driven test estate, and the claim
that step 1 must precede step 2, are reasoning about the experiment's design.

**It cannot distinguish the fix from a slow lab.** A pass proves the age path
fired. A failure is ambiguous between "the age path does not fire" and "the
wait was shorter than the age period", and the script can only tell you to
raise `WAIT`. Reading the configured period through `AGE_SQL` narrows that,
which is the only reason that variable exists.

**It does not test the two details the chapter attaches reasons to.** That a
queue-driven round stamps the clock too, so a busy table is not swept twice,
needs a busy table and two observations of the clock. And that first sight
starts the clock rather than sweeping immediately needs a restart of the whole
cluster with many configured tables, watching for a thundering herd that
should not arrive. Both are real checks and neither is this one.

**The corruption is one row on one node.** The quiescent path is what is under
test, not the recovery shapes, so the simplest repairable case was chosen
deliberately. The tie is `23-split-vote-blocked`'s.

## Source

Chapter 1.23, *Divergence, and how a copy is repaired* - §Self-healing was
write-driven, not time-driven; §The repair had never once run, for the zero
that hid both defects; §The vote, the repair, and the row that is blocked.
Chapter 1.16 for per-table configuration, where the two triggers are set.
`ex/p1/23-corrupt-and-heal/` is the same repair reached by the row path
instead, and running both is how the two triggers are told apart. The evidence
tags for every claim the chapter makes are in `p1/23_status.md`.
