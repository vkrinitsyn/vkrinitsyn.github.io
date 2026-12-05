# 15-two-keys-in-one-column - the one rotation that rewrites rows, beside one that does not

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no database, no proxy and no store. It was run on the
authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models a table of eight rows whose column is sealed, two
column keys kept as store secrets under a master key, and a group naming
the column's current key and, while it rotates, the previous one. It runs a
master key rotation and then the column's own rotation as a job in batches,
and counts which bytes changed. Its cipher is a toy built from SHA-256 so
that it needs only the standard library; it is not the proxy's cipher and
protects nothing. Its table, keys and group are its own. It is evidence
about the argument, not about `ytproxy`.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.15, *Key rotation, revocation, recovery*
**Supports:** the section *A key whose rotation rewrites the data* - the
group naming both keys while the job runs, each value naming its key in
clear so that rows under either key read during the job, the job opening
with the previous key and sealing with the new one, and a master key
rotation leaving the column's rows untouched.

## What it shows

1. **A master key rotation.** The two store envelopes that hold the column
   keys are re-sealed under v2; not one of the eight rows changes.
2. **The column's rotation.** The group names `note_key_b` and, as the
   previous key, `note_key_a`. Batches of three rewrite the rows; after each
   batch some rows name `b` and some `a`, and every row reads, each opened
   with the key it names.
3. **The end.** All eight rows changed and name `b`; the job changed none of
   the store's envelopes. The model then drops the previous key from the
   group, its own choice once no row names it.

## The run

```
$ python -I model.py
group: {'column': 'app.public.crates.note', 'secret': 'note_key_a'}
rows : 8, each naming note_key_a

== a master key rotation: v1 -> v2, the store's envelopes re-sealed
store envelopes changed: 2 of 2
column rows changed    : 0 of 8

== the column's rotation: note_key_a -> note_key_b, as a job
group: {'column': 'app.public.crates.note', 'secret': 'note_key_b', 'previous': 'note_key_a'}
batch 1: the key each row names, a or b: bbbaaaaa; every row reads: True
batch 2: the key each row names, a or b: bbbbbbaa; every row reads: True
batch 3: the key each row names, a or b: bbbbbbbb; every row reads: True
column rows changed    : 8 of 8
group: {'column': 'app.public.crates.note', 'secret': 'note_key_b'}
store envelopes changed by the job: 0 of 2
```

The output is shown in full.

## What to look for

- **"column rows changed: 0 of 8"** after the master key rotation and
  **"8 of 8"** after the job. The column key sits under the master key as a
  store secret; only its own rotation reaches the rows.
- **"bbbaaaaa".** Two keys in one column at once, which is why each value
  carries its key's name.

## What it cannot show

- **That `ytproxy` and the cluster behave so.** The job's path - requested
  through `ytproxy`, approved by the leader, run batch by batch - is
  chapter 13's. The one public check on a rotate job is the leader's refusal
  of a job row that no approved proxy signed, **tested** in the nightly run
  of 2026-12-04: `ex/p3/13-the-audit-and-the-approval/`. No public script
  reads a column across the two keys; the proxy's own tests are not in a run
  read, `ex/p3/13-the-proxys-own-tests/`.
- **The level.** The job runs for a requester at level 1, who is handed no
  plain value; the model has no requester and no levels. The groups' JSON
  and the level are `signon` 1.2.0's, **shipped**.
- **The use count.** The bound that says when to rotate a column key is not
  in the model.
- **The envelope's binding.** A real column envelope is bound to its column,
  key and row; the toy is not. Chapter 13's figure of the envelope has it.

## Source

`model.py` in this directory. The mechanism is the chapter's section on a key
whose rotation rewrites the data, and chapter 13's on the jobs.
