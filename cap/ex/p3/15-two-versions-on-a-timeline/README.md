# 15-two-versions-on-a-timeline - a rotation in ticks: publish, wait for every holder, re-seal, retire last

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no cluster, no store and no cryptography. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It plays one rotation of a master key over four nodes and 120
sealed values, twice: once by the chapter's rules, and once by a leader of
its own that it calls eager, which re-seals as soon as it has published and
retires the old version as soon as the pass ends. Its nodes, values, ticks
and row names are its own. It is evidence about the argument, not about
`ytserv`.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.15, *Key rotation, revocation, recovery*
**Supports:** the sections *Rotation's two rules: no chain, and one
transaction* - the new version published with every wrap in one transaction,
and a box that held version 1 and every row unable to derive version 2; and
*Re-sealing, and the confirmation without which the old version does not
die* - no re-seal until every holder confirmed, batches, a put during the
pass skipped, a kill mid-pass losing nothing, and the old version retired
only when no envelope names it and the overlap has passed, its recovery wrap
kept. Also the row of *What each failure costs, and why it fails at boot* in
which a wrap of the new version is missing on one node until the leader's
backlog rewrites it.

## What it shows

1. **The publication.** One transaction writes the four node wraps of v2,
   the recovery key's wrap, v2's canary and the version number. Three nodes
   open their wraps at once. n4's wrap of v2 does not open until the
   leader's backlog rewrites it at tick 4 - the failure table's missing
   wrap, played as a delay.
2. **The wait.** By the rules the pass does not begin while n4 has not
   confirmed v2. It begins at tick 4, when every holder has.
3. **Batches, a kill and a put.** Batches of 50, the chapter's default. The
   leader dies during its batch at tick 5; nothing of that batch committed,
   and n2, now leading, finds envelopes older than the current version and
   resumes. A put at tick 6 is sealed under v2, and the pass skips it.
4. **The old version last.** At tick 7 no envelope names v1, but the
   overlap, 8 ticks from the publication in this model, has not passed; v1
   is retired at tick 9, in one transaction that keeps the recovery key's
   wrap, and every node drops it on apply. Not one of 88 reads failed.
5. **The eager leader.** The same timeline with neither wait: values are
   re-sealed under v2 while n4 cannot open v2, and v1 is retired at tick 3
   with n4 holding no version at all. Four reads on n4 fail.
6. **No chain.** From v1 and every row, closing over what is sealed under
   what it knows, a box derives v2 only in a design that seals v2 under v1.

## The run

```
$ python -I model.py
== by the chapter's rules
t= 0  holds  n1:v1 n2:v1 n3:v1 n4:v1
t= 1  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1
            publish v2 in one transaction: 7 rows - 4 node wraps, the version number, v2 canary, v2 wrap for the recovery key
            confirmed v2: 3 of 4 - the pass waits
t= 2  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1
            confirmed v2: 3 of 4 - the pass waits
t= 3  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1
            confirmed v2: 3 of 4 - the pass waits
t= 4  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1+v2
            the backlog rewrites n4's wrap of v2
            the pass begins
            batch on n1: 50 re-sealed, 70 left
t= 5  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1+v2
            the leader dies in its batch: nothing of it committed
            n2 leads, finds envelopes older than v2, resumes the pass
t= 6  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1+v2
            a put lands, sealed under v2: the pass skips it
            batch on n2: 50 re-sealed, 20 left
t= 7  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1+v2
            batch on n2: 20 re-sealed, 0 left
            no envelope names v1; the overlap has 2 tick(s) to go
t= 8  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1+v2
            no envelope names v1; the overlap has 1 tick(s) to go
t= 9  holds  n1:v2 n2:v2 n3:v2 n4:v2
            v1 retired in one transaction, deleting v1 canary, v1 wrap for n1, v1 wrap for n2, v1 wrap for n3, v1 wrap for n4
            v1 wrap for the recovery key kept; every node drops v1 on apply
t=10  holds  n1:v2 n2:v2 n3:v2 n4:v2
reads 88, failed 0

== an eager leader
t= 0  holds  n1:v1 n2:v1 n3:v1 n4:v1
t= 1  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1
            publish v2 in one transaction: 7 rows - 4 node wraps, the version number, v2 canary, v2 wrap for the recovery key
            the pass begins (nobody asked who holds v2)
            batch on n1: 50 re-sealed, 70 left
t= 2  holds  n1:v1+v2 n2:v1+v2 n3:v1+v2 n4:v1
            batch on n1: 50 re-sealed, 20 left
t= 3  holds  n1:v2 n2:v2 n3:v2 n4:none
            batch on n1: 20 re-sealed, 0 left
            v1 retired in one transaction, deleting v1 canary, v1 wrap for n1, v1 wrap for n2, v1 wrap for n3, v1 wrap for n4
            v1 wrap for the recovery key kept; every node drops v1 on apply
t= 4  holds  n1:v2 n2:v2 n3:v2 n4:v2
            the backlog rewrites n4's wrap of v2
t= 5  holds  n1:v2 n2:v2 n3:v2 n4:v2
t= 6  holds  n1:v2 n2:v2 n3:v2 n4:v2
            a put lands, sealed under v2: the pass skips it
t= 7  holds  n1:v2 n2:v2 n3:v2 n4:v2
t= 8  holds  n1:v2 n2:v2 n3:v2 n4:v2
t= 9  holds  n1:v2 n2:v2 n3:v2 n4:v2
t=10  holds  n1:v2 n2:v2 n3:v2 n4:v2
reads 88, failed 4
  t= 1 n4 cannot open value 017: v2 not held
  t= 2 n4 cannot open value 030: v2 not held
  t= 3 n4 cannot open value 115: v2 not held
  t= 3 n4 cannot open value 043: v2 not held

== what a box that held v1 and every row can derive
the chapter's rule             -> derives v2: False
a chain (v2 sealed under v1)   -> derives v2: True
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **"confirmed v2: 3 of 4 - the pass waits".** The rule that makes the
  re-seal safe is the wait, not the batch size.
- **"nothing of it committed".** A batch is one transaction, so a kill
  leaves every value under one version or the other, and the next leader's
  test for an unfinished pass is simply an envelope older than the current
  version.
- **"n4:none" in the eager run.** The failure the rules prevent is a node
  left holding no version a value is sealed under.

## What it cannot show

- **That `ytserv` behaves so.** The store's own rotation is asserted by
  `topology/34_skv_store.sh` K12, which observes the end state - every node
  on version 2, version 1 retired, no read failed - and not the order shown
  here; it is described in `ex/p3/02-versions-overlap/`. The order is
  **shipped**, as the design states it.
- **Time.** A tick is the model's unit; the overlap's default is 300
  seconds, and nothing here or in any public script times a pass.
- **Cryptography, and why a wrap would not open.** A wrap here is "ok" or
  "missing"; the model does not say what makes one missing.
- **The certificates.** With `peer_tls`, a node also confirms its
  certificate of the new version; the model leaves the transport out.

## Source

`model.py` in this directory. The steps and the defaults it uses are the
chapter's sections on rotation's two rules and on re-sealing; the overlap
picture of chapter 3.02 is Figure 3.02.3.
