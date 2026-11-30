# 22-cancel-before-flip - what a cancel restores, what it strands, and why the strandings are the only way back

**Class: Illustrative** - `cancel.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster, no container
runtime and no local PostgreSQL. Its run instructions are intact, so running
it is a matter of having the lab rather than of writing anything new. **No
output is shown in this directory**, and the reasoning below is marked as
reasoning wherever it is not something the chapter states outright.
**Requires:** four or more nodes, `NODES` and `TBL` in the environment, two
encoded placement rules naming **disjoint** sets, and - because this book
names neither - `JOB_SQL` and `CANCEL_SQL` from the operator. `ROWS` has to
be large enough that the fill can be caught in progress. On a successful run
it **deliberately leaves a partial copy on nodes that do not own the table**,
because that state is the subject.

**Chapter:** 1.22, *Changing the shape under load*
**Supports:** §A job is a row, for the states and the cancel allowed up to
the flip; §What a move does not do: delete, for the no-deletion rule, the
narrow definition of stale, and the purge that has to be asked for; §The
move: keep the old rule until the new side has the rows, for what the targets
are doing while the job is open.

## What it tests

### The claim the chapter makes, and the one it leaves out

The chapter says a cancel "is allowed up to the flip and rolls back to the
old owner, **which still holds everything**". That is a statement about the
old owner, and it is the half of the move that was never in doubt. The other
half has been filling itself for as long as the job ran.

*Reasoning.* Two chapter rules meet here and neither mentions the other. A
cancel rolls the ownership back; nothing is deleted without an explicit
purge. If both hold, then a cancel two-thirds of the way through a fill
leaves the rule where it started **and** leaves the copied rows on nodes that
never owned the table. A cancelled move would then not be a no-op: it would
create stale holders, by an operation whose entire purpose was to leave no
trace.

**That inference is exactly what phase 3 settles, and it can go either way.**
If the target nodes answer with the partial count they had reached, the
reading above is right. If they answer zero, the cancel path deletes what the
fill copied, the chapter's no-deletion rule has an unstated exception, and
everything below is wrong together. The second outcome is better for an
operator and worse for the book, and neither is currently known.

### Whether anything would ever clean them up

*Reasoning.* Stale is defined narrowly - "a row on a node the routing does
not place it on" - and after a cancel the rule is back where it started, so
the leftovers fit that definition exactly. Which is the good news: no new
mechanism is needed, because the cleanup job that reports stale rows summed
across members would find them and a purge would remove them. Two
consequences the chapter does not join up:

- A purge is **refused while the table is moving**, and a cancelled move is
  not moving. The refusal lifts exactly when the leftovers appear.
- Nothing **runs** the cleanup. A purge has to be asked for, so the default
  outcome of a cancelled move is that the leftovers stay.

### When they stop being current, which is better here than one chapter earlier

*Reasoning.* A target is in the fan-out while the move is open - chapter 19's
asymmetry, in the fan-out and out of the quorum denominator - and out of it
once the job closes. So its copy freezes when the cancel commits, and that
commit is a state transition on a row that keeps its history. Chapter 21's
stale holder goes stale at a moment nothing records; a cancelled move's
leftovers go stale at a moment that **is** recorded. The two chapters
describe the same hazard and only the later one can tell you when it started,
which is worth saying in the book rather than leaving for a reader to notice.

### The finding that changes how a purge should be read

*Reasoning, and the reason phase 4 exists.* A move that has flipped has no
inverse in the chapter: a split's inverse is a combine, and a move's inverse
is another move. Run that reverse move and what it costs depends entirely on
whether anybody tidied up. If the old holders still hold every row, the
targets of the reverse are *already complete* and the fill has nothing to
copy. If a purge has run, every row has to come back across.

| state after the first move | what the reverse fill must copy |
|---|---|
| no purge - the default | nothing |
| purged | the whole table |

If that holds, the leftovers are not litter: **they are the undo.** And the
rule the chapter leaves implicit becomes an operator's rule worth printing -
a purge is the commit of a move, and the window between the flip and the
purge is the only cheap way back. The chapter presents the purge as
housekeeping, a cleanup job that reports and deletes if asked, and does not
say that running it is the step that makes the move expensive to reverse.
**Phase 4 times both reverse moves**, and no number in this book stands
behind any of it.

### The one race the chapter does not close in words

A cancel is allowed up to the flip; the flip is a cluster transaction; there
is an interval in which both are in flight. *Reasoning:* the chapter gives
explicit states checked by the leader, and at most one active job per table
checked by that same leader, so the two transitions are on one row behind one
lock on one node - they serialise and exactly one wins. That is very likely
enough, and it is not said.

The reason to want it said is that the losing side differs. A cancel that
loses leaves a flipped move an operator asked to stop; a flip that loses
leaves a cancelled move whose targets matched and are now being detached.
Both are consistent. Only one of them is what the operator thought they had.

## How to run it

```sh
export NODES="host-a host-b host-c host-d"
export TBL=cancelled ROWS=500000
export CFG_BEFORE=... CFG_AFTER=...             # DISJOINT sets
export JOB_SQL="select id, state, reason from <the job table>
                 where target = 'public.cancelled' order by id desc limit 5"
export CANCEL_SQL="..."                         # cancel the newest open job
./cancel.sh
# REVERSE=1 PURGE_SQL=... also times the two reverse moves
# then drop the table and remove its yt_config row - it does not clean up
```

## What to look for

**Phase 3, and little else.** The original holders unchanged at `ROWS` and
owning the table again is the chapter's claim; if that fails nothing else
matters. The **targets' count is the experiment**: partial confirms the
reading above, zero refutes it.

**Phase 4's two elapsed times**, if it was asked for. A settle against a full
fill makes the purge a commit; two similar numbers mean the fill does not use
what is already there and the whole section is wrong.

**Whether the fill was caught at all.** If phase 2 never sees a target
partially filled, `ROWS` is too low and the run tested the post-flip refusal
instead - a different experiment, and the script says which one it got.

## What it cannot settle

**Everything marked *Reasoning* above is an inference from two or three
chapter sentences, not an observation.** The central one - that the targets
keep what they copied through a cancel - is assembled from a sentence about
rolling back to the old owner and a sentence about deleting nothing without a
purge. Neither says what happens to a partial fill. Until phase 3 runs
somewhere, this directory argues rather than reports.

**The reverse-move cost is a count of ranges, not a duration.** What copying
nothing versus copying everything is worth in time depends on the table, the
link and the chunk size. A purge that takes a minute against a reverse fill
that takes an hour makes the finding urgent; a two-second fill makes it a
curiosity. Phase 4 is the only thing that would tell.

**It assumes the cancel is clean about ownership.** The reading above has the
cancel restore the rule atomically, because the chapter says the rule is
written as a cluster transaction. If a cancel can leave the rule
half-installed, the state space is larger than anything described here and
the boundary race is the smaller of the two problems.

**The boundary race cannot be provoked from outside.** Issuing a cancel
inside the flip's transaction window needs a hook in the flip, which is a
harness and not a shell script.

## Source

Chapter 1.22, *Changing the shape under load* - §A job is a row; §The move:
keep the old rule until the new side has the rows; §What a move does not do:
delete. Chapter 1.21 for the stale holder whose freeze instant is unrecorded
and for the non-owner policies; `ex/p1/21-stale-holder/` is the same hazard
approached from before the move rather than after a cancelled one. Chapter
1.19 for the fan-out-without-denominator asymmetry that puts a target in the
fan-out while the job is open. `ex/p1/22-purge-keeps-last-copy/` is the purge
this directory's phase 4 depends on. The evidence tags for every claim the
chapter makes are in `p1/22_status.md`.
