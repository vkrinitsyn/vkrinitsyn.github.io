# 13-the-audit-and-the-approval - the cluster's side of column encryption: the audit table and a job row the leader refuses

**Class: Verified** - the lines quoted below are the nightly's own log of the
`topology-3` suite in the run `20261204-080407` (2026-12-04 08:04 UTC, a
rerun), the section for the script `topology/34d_colenc.sh`, trimmed where
marked. The suite ran on a cluster built from the YT Cluster 1.21.11 package
in containers, and the script passed 9 checks, failed none; the suite as a
whole passed 473, failed none. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of `yt-cluster-lite/tests`, its
topology fixture (`topology/run_a.sh` runs this script in its third part) and
a YT Cluster package with column encryption, 1.21.7 or later.

**Chapter:** 3.13, *Column encryption*
**Supports:** the section *Apply, revert and rotate are cluster jobs, not a
migration script* - the leader approves a job row only when it carries the
proxy's parameters, the requester's level reaches the kind's, and the
signature is an approved store member's; and the section *What is built,
and what is covered* - the audit table on every node, append-only.

## What it shows

| case | what it checks | the chapter's status |
|---|---|---|
| C1 | the cluster's audit table is on every node, and its owner writes a row | **tested** |
| C2 | the audit table is append-only: a role granted UPDATE, DELETE and TRUNCATE on it is refused each, and the owner's row is still there | **tested** |
| C3 | a job row written without the parameters the proxy writes is refused | **tested** |
| C4 | a job row whose requester's level is below the kind's is refused - an apply needs 4, the requester has 3 | **tested** |
| C5 | a job row whose signer is not an approved member of the store is refused | **tested** |

C3 to C5 write the job row directly, not through the proxy - a row written
past the proxy, in the chapter's words. Each refusal comes from the leader.

## The run

```
───────── 34d_colenc.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== column encryption: the audit table and the jobs' approval ==
  OK   C1 [the audit table] is on every node
  OK   C1 its owner writes a row
  OK   C2 refused to a role that is not the owner: update [the audit table] set who = 'x'
  OK   C2 refused to a role that is not the owner: delete from [the audit table]
  OK   C2 refused to a role that is not the owner: truncate [the audit table]
  OK   C2 the owner's row is there still
  leader n3
  OK   C3 refused without ytproxy's params - [message cut]
  OK   C4 refused at a level below the kind's - [message cut]
  OK   C5 refused a row ytproxy did not sign - [message cut]
  ---- 9 passed, 0 failed ----
── 34d_colenc.sh: PASS (58 s)
[... other scripts cut ...]
---- topology: 473 passed, 0 failed ----
```

## What to look for

- **The refusal names the way in.** A row without the proxy's parameters is
  told that the job is requested through the proxy. The leader does not
  trust a row for being in the job table.
- **The level is checked twice.** The proxy checks it when the request is
  made; the leader checks it again on the row, so a row written with a
  level too low is refused even though it reached the table.
- **The signer must be approved.** A row signed with a key the operator never
  approved for a proxy is refused, whatever the row says.
- **An audit row cannot be taken back.** Grants on the audit table do not
  open it to update, delete or truncate.

## What it cannot show

- **A job that runs.** No case approves a job and runs its batches; nothing
  here seals a value, compacts a table or reports which nodes compacted. No
  public check runs an apply and its compaction.
- **The proxy.** The script writes the job rows itself. The proxy's side -
  the request, the sealing, the opening, the batches - is its unit tests',
  in `ex/p3/13-the-proxys-own-tests/`, and those tests were not in a run read.
- **The age limit and one job per table.** Both are **shipped**, from the
  proxy's README and the job layer; no case checks them.

## Source

The cases and the run are the nightly's `topology-3` log of the run
`20261204-080407`; what each case checks is read from the header and the cases
of `yt-cluster-lite/tests/topology/34d_colenc.sh` (PolyForm Noncommercial), listed
in `topology/run_a.sh`'s third part. The log lines are the script's own output,
quoted as it printed them, with one uuid cut.
