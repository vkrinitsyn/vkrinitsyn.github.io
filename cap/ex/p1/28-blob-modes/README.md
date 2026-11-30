# 28-blob-modes - a quiet run tests three modes out of five, because two of them are their failure mode

**Class: Illustrative** - `blob-modes.sh` needs a cluster and an object store.
**It was not run for this book**, because the authoring machine has neither. Its
run instructions are intact. **No output is shown in this directory**, and the
reasoning below is marked as reasoning wherever it is not something the chapter
states outright.
**Requires:** `NODES`, `TBL`, `OBJ_LS` - every blob assertion is at the store -
and one encoded rule per mode (`CFG_IGNORE` … `CFG_QUICK`). `SPILL` and
`RESTART_CMD` gate phases 1 and 5. **Phase 5 destroys a committed blob on
purpose**; phase 3 creates an orphan object; phase 1 can leave a node unable to
start if interrupted.

**Chapter:** 1.28, *Data flow: sources and destinations*
**Supports:** §Blobs leave, and nothing comes back - the whole section: the mode
table, both stated risks, the orphan cleanup's three conditions, the spill file
and its startup check, the size limit, and the credentials note.

## What it tests

### Finding 1: the happy path covers three modes out of five

*Reasoning.* `ignore`, `sync` and `copy` are fully described by where the bytes
end up, and a quiet run settles them. **`move` and `quick` *are* their failure
modes** - the chapter's entries for them are a lost commit and an orphan - so a
run that never rolls back after an acknowledgement and never loses the spill
directory has tested three modes and *listed* two.

And the matrix explains itself if the right column is read first:

> | mode | waits for the acknowledgement |
> |---|---|
> | ignore, sync, copy | no |
> | **move, quick** | **yes** |

The two modes that wait are exactly the two with stated risks. Waiting for an
acknowledgement is what creates a window in which the row's fate and the object's
fate can differ, so the column is the explanation rather than a coincidence.

### Finding 2: `quick`'s loss needs no node kill

The chapter names two routes - "if the node is lost before the acknowledgement,
**or a reboot clears the spill directory**". *Reasoning:* the second is far
cheaper. Write a large blob so the send is still pending, clear the spill
directory underneath it, and the end state is identical: a committed row whose
blob is gone.

So **the most alarming entry in the table is also the most testable**, and
reproducing it costs one `rm` rather than a kill at a particular instant.

What makes it worth the phase is not the loss but its shape: the row **committed**.
An application reading it gets a successful result and no blob, with nothing
anywhere recording that there once was one. `move`'s failure leaves an extra
object; `quick`'s leaves a hole.

### Finding 3: the orphan cleanup needs three negative tests, not one positive one

The cleanup deletes only when all three hold. *Reasoning:* phase 3 showing the
orphan disappear proves the conditions are **sufficient** and says nothing about
whether they are **checked** - and the chapter's reason for not shortening them is
a scenario in which deleting destroys the only copy of live data:

> Because a row can commit with this node left out, or with its commit lost on the
> way back, and the object is then the only copy, that check cannot be shortened.

| condition violated | how to construct it | difficulty |
|---|---|---|
| a member **does** hold a row of that key | roll back locally while the row commits elsewhere | hardest - needs a partition or a kill |
| a write of that key is **under way here** | hold a second write open across the ten-second window | easiest - run it first |
| the object is **a later write's** | roll back a move, then write the same key successfully within ten seconds | **the one worth the phase** |

The third is the only condition that protects against the cleanup destroying a
**successor's** data, and it is why "each write names itself on its object"
exists. A cleanup keyed on the object's name alone passes the first two and
destroys live data here - and the window is ten seconds, which is rare enough to
survive a test suite and common enough to happen.

### Finding 4: two queues in one chapter with opposite policies

| | bound | under pressure |
|---|---|---|
| the analytics queue | ten thousand rows | **drops silently**, never fatal |
| the blob spill | a size limit | **fails the statement**, with a clear error |

*Reasoning.* Same instinct about back-pressure, opposite answers - and the
difference is **which side of the commit they are on**. A sink runs after the
commit and may not fail it; a blob in `move` or `quick` is part of the write and
must.

So phase 6's assertion is the inverse of `ex/p1/28-one-feeder/` phase 5's: here a
silent success is the failure. And its third check is the subtle one - the limit
counts "what is waiting **and** what is in flight", so filling it with blobs that
have been sent but not acknowledged must still refuse the next statement. **A
limit counting only what is waiting passes a simple test and overruns under
concurrency.**

### Phase 1 is the cheapest test in the chapter, and the pass is a refusal

> the feature **refuses to start** if it cannot read back a test file

*Reasoning.* It costs one permission change and one restart, and needs no object
store at all. The shape is this part's recurring one: **the pass is a refusal**. A
feature that starts anyway and fails later at the first blob is strictly worse,
because the failure then arrives on a committed write.

Three cases, and only the third is what the chapter actually specifies: the
directory missing, the directory not writable, and **a written file that cannot be
read back** - which a permission check alone would miss, and which is the case
that matters on a filesystem that "may be memory".

### One observation about `copy` that the matrix makes and the prose does not

*Reasoning.* `copy` is the only mode where the bytes are in **both** places, so it
is the only one where the two can **disagree** - and nothing in this chapter
reconciles them, because chapter 23's repair does not look at an object store
either. `ignore` has the mirror-image oddity: it is the only mode where the blob
is not on every holder, so a read on another node returns a row with no bytes.
Correct, and it will surprise somebody.

## How to run it

```sh
export NODES="host-a host-b host-c" TBL=docs
export OBJ_LS="..." SPILL=/var/lib/pg/spill
export CFG_IGNORE=... CFG_SYNC=... CFG_COPY=... CFG_MOVE=... CFG_QUICK=...
export RESTART_CMD="..." SIZE_LIMIT=...
./blob-modes.sh
```

## What to look for

**Phase 3's object after fifteen seconds.** Gone is the pass; the orphan itself is
the contract, not a defect.

**Phase 4(b)'s object surviving while a write is open.** Present is the pass.

**Phase 5's row count of 1 with no bytes and no object.** The documented outcome,
reproduced.

**Phase 6's failure, with a message that names the limit.**

**In phase 2, `ignore` leaving bytes on one node only.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Nothing is measured.** The chapter has no numbers for the blob upload and
neither does this.

**Condition (a) of the cleanup is not run.** It needs a row committing with this
node left out, which means a partition or a kill at a particular instant - the
Jepsen-shaped work chapters 23 and 24 draw on, not a shell script.

**Condition (c) is described and only half-checkable.** Asserting it needs the
object's own write identity read from the store's metadata, and whether that is
exposed depends on the implementation. Without it, the phase hopes rather than
asserts - and (c) is the condition whose violation destroys live data.

**Phase 1 cannot distinguish "refuses to start" from "starts with the feature
off".** The chapter does not distinguish them either, and they are materially
different: the second is a node that looks healthy and silently stopped offloading.
The script says to read the log.

**It needs five encoded rules**, and this book prints no field layout for
`CfgTabl`. A wrong encoding produces a run where every mode behaves identically
and every phase passes.

**It does not test large objects**, which are out of scope for the reason that
explains the whole boundary: "they are not rows a synchronisation trigger sees."

**It does not check the credentials, deliberately.** "A setting names a secret and
the keys never appear in a configuration value" is a checkable negative and Part 3
owns it. A script that grepped configuration rows for secrets and printed its
findings would be the worst possible way to handle them, so phase 7 says the scan
exists and stops.

## Source

Chapter 1.28, *Data flow: sources and destinations* - §Blobs leave, and nothing
comes back; §The analytical side, and three choices worth stealing, for the
contrasting queue policy; §Where the argument fails, for both stated risks.
Chapter 1.03 for refusal-with-a-message, which phase 6 checks. Chapter 1.23 for
the repair that does not look at an object store, which is why `copy`'s two
copies have no reconciler. `ex/p1/28-one-feeder/` phase 5 is the opposite queue
policy in the same chapter. The evidence tags for every claim the chapter makes
are in `p1/28_status.md`.
