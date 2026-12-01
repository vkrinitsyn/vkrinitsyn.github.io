---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "15"
order: 315
title: "Key rotation, revocation, recovery"
permalink: /cap/3/15-key-rotation-revocation-recovery/
---

# 15. Key rotation, revocation, recovery

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> rotation online, revocation with a retired node, and the recovery key the
> operator keeps.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Four things called rotation, and one that is not**
2. **Rotation's two rules: no chain, and one transaction**
3. **Re-sealing, and the confirmation without which the old version does not
   die**
4. **Measured: not one read failed across a rotation**
5. **Rotating a value, not the key that seals it**
6. **Retirement is a deletion and a rotation in one command**
7. **The honest converse: a retired node keeps what it already opened**
8. **Pause is not retirement, and re-approval is a fresh identity**
9. **Certificates are where revocation actually bites**
10. **The recovery key: the one key the cluster never sees**
11. **What each failure costs, and why it fails at boot**
12. **A key whose rotation rewrites the data**
13. **The app key is the link that does not rotate**
14. **Where the argument fails**
15. **What follows**

*Projected at about 31 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `secrets.md`, pillar 23

<!-- nav -->
*[&larr; 3.14 Filtering input and output](14-filtering-input-and-output.md) &middot; [up: Part 3](00-part.md) &middot; [3.16 Approvals as a flow &rarr;](16-approvals-as-a-flow.md)*
<!-- /nav -->
