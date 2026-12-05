# 15-what-retirement-reaches - a retired member, a paused one, and the values the retired one already read

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no cluster, no store and no cryptography. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models four members of a store, a, b, c and d, two
secrets, and the rows the chapter names in words - approval records, kept
public keys, wraps, certificates, canaries, a CA per version - and walks a
retirement, a pause, a value's rotation and a re-approval, saying at each
step what each member opens, what it has already read and whether its peer
calls are answered. Its members, secrets and row names are its own. It is
evidence about the argument, not about `ytserv`.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.15, *Key rotation, revocation, recovery*
**Supports:** the sections *Retirement is a deletion and a rotation in one
command* - one transaction deletes and rotates, and a hand-edited deletion
rotates nothing; *The honest converse: a retired node keeps what it already
opened* - and the procedure of retiring and then rotating each value that
matters; *Pause is not retirement, and re-approval is a fresh identity*; and
*Certificates are where revocation actually bites* - a data call refused, the
three calls a node without a certificate needs still answered.

## What it shows

1. **A hand-edited deletion**, on a copy of the store: d's approval record
   gone, the version unchanged, d's wrap still there, and the key view
   saying that a rotation is due.
2. **A pause.** c keeps its approval record and its versions.
3. **The retiring command.** One transaction deletes d's approval record,
   kept public key, wrap and certificate, lists its key as revoked, and
   publishes v2 with a wrap and a certificate for every approved member - c
   included, paused or not - the recovery key's wrap, a canary and a CA. The
   command's sentence is printed. A value put under v2 opens on a and b and
   not on d.
4. **The seat.** With TLS required, d's data call is refused; the join
   request, enrollment and the anonymous ping still answer, and enrollment
   leaves a pending entry and nothing more.
5. **The resume.** c opens the v2 wrap written while it was paused, with no
   operator.
6. **What stays read.** Once v1 retires, d's two old values are still what
   it read before; no row the cluster writes or deletes takes them back.
7. **The value's rotation.** While `db_password` rotates both values are
   accepted; after the discard, d's copy is not. `api_token`, not rotated,
   is still the value d read.
8. **Re-approval**, with the key d still has: a new approval record, a wrap
   of the live version only, the revocation entry gone, a data call
   answered.

## The run

```
$ python -I model.py
-- the start: v1, two secrets, four members
   a          holds v1     opens api_token=old-api-token; db_password=old-db-password
   b          holds v1     opens api_token=old-api-token; db_password=old-db-password
   c          holds v1     opens api_token=old-api-token; db_password=old-db-password
   d          holds v1     opens api_token=old-api-token; db_password=old-db-password

== a hand-edited deletion of d's approval record (on a copy)
   version still v1; d's wrap still there: True; the key view says a rotation is due: True

== c paused for maintenance
   c's approval record kept: True; its versions kept: v1

== the retiring command for d, one transaction
   deleted: approval record of d, kept public key of d, v1 certificate for d, v1 wrap for d
   written: the version number, v2 CA, v2 canary, v2 certificate for a, v2 certificate for b, v2 certificate for c, v2 wrap for a, v2 wrap for b, v2 wrap for c, v2 wrap for the recovery key
   listed as revoked: key-d
   printed: d can still open every envelope it already has;
            protecting the older values means changing them
-- after it, with a value put under v2
   a          holds v1+v2  opens api_token=old-api-token; db_password=old-db-password; report_key=new-report-key
   b          holds v1+v2  opens api_token=old-api-token; db_password=old-db-password; report_key=new-report-key
   c (paused) holds v1     opens api_token=old-api-token; db_password=old-db-password; report_key: v2 not held here
   d          holds v1     opens api_token=old-api-token; db_password=old-db-password; report_key: v2 not held here

== d's peer calls, with TLS required
   a data call     refused - its key is on the revocation list
   join request    answered - a door open without a certificate
   enrollment      answered - a door open without a certificate
   anonymous ping  answered - a door open without a certificate
   enrollment leaves d a pending entry, and nothing more until an operator approves

== c resumes
   c holds v2, from the wrap written while it was paused: True; re-armed with no operator

== v1 retired once the pass is done (the timing is the other example's)
-- after v1 retires, the members
   a          holds v2     opens api_token=old-api-token; db_password=old-db-password; report_key=new-report-key
   b          holds v2     opens api_token=old-api-token; db_password=old-db-password; report_key=new-report-key
   c          holds v2     opens api_token=old-api-token; db_password=old-db-password; report_key=new-report-key
   d, retired, has already read: api_token=old-api-token, db_password=old-db-password
   no row the cluster writes or deletes takes that back

== a value's rotation of db_password
   while it rotates the check accepts the old value: True, and the new: True
   after the discard, d's copy is accepted: False
   api_token was not rotated: d's copy of it is still the value in use

== d approved again, with the key it still has
   a new approval record; wraps of live versions only: v2 wrap for d
   its key on the revocation list: False; a data call: answered
   d opens: api_token=old-api-token; db_password=new-db-password; report_key=new-report-key
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **"report_key: v2 not held here" on d.** Retirement protects what is
  written next, and only that.
- **"d, retired, has already read".** The converse, as a set of plain values
  the model never removes, whatever the rows do.
- **"after the discard, d's copy is accepted: False"** beside
  **"api_token was not rotated"**. The remedy is per value: one rotation per
  secret d could read.
- **c's line after the resume.** A pause costs nothing to undo; the wrap of
  a version published while c was away was written for it because its
  approval record was kept.

## What it cannot show

- **That `ytserv` behaves so.** The store's retirement, its printed sentence,
  the revocation entry and the re-approval are asserted by
  `topology/34_skv_store.sh` K13, which the nightly does not run; it is
  described in `ex/p3/01-retired-node/`. K13 does not assert the
  certificates' deletion, which is the design's, **shipped**; the old CA and
  certificates deleted after a rotation are asserted by the public mutual-TLS
  script, described in `ex/p3/04-mutual-tls-script/`.
- **A pause in the store.** No public script aims at a pause; the
  re-admission by proof after a restart is `ex/p3/03-readmitted-by-proof/`.
- **The re-seal and its timing.** The model retires v1 in one step; the order
  is `ex/p3/15-two-versions-on-a-timeline/`.
- **A value's rotation as the store runs it.** Its timers and its check are
  chapter 05's, in `ex/p3/05-value-rotation/`.
- **Without `peer_tls`.** The model's seat is the TLS case; without it a
  retired node loses its wraps and its approval, and the peer transport is
  plaintext.

## Source

`model.py` in this directory. The steps are the chapter's sections on
retirement, its converse, pause and re-approval, and certificates.
