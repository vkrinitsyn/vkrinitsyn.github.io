---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "01"
order: 501
title: "Why a cluster needs a face, and why SQL stays the API"
permalink: /cap/5/01-why-a-cluster-needs-a-face-and-why-sql-stays-the-api/
---

# 01. Why a cluster needs a face, and why SQL stays the API

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> every operation is a row; the UI is a view over that, never a second control
> plane.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **SQL answered the API question and left the interface question open**
2. **Three views and 29 functions: everything a face has to draw**
3. **The UI's reads are five queries, printed in its own README**
4. **The face is a PostgreSQL client, and the connection is the whole
   integration**
5. **The database's own metadata is the form definition**
6. **Two faces over one row: a terminal and a browser that must not disagree**
7. **The UI was replaced wholesale, and the cluster did not notice**
8. **The console's own state is an encrypted blob, and two tools write it**
9. **What the web UI calls a job is not a row, and does not survive a
   restart**
10. **Re-typing an operation's SQL is how a view becomes a second control
    plane**
11. **Four routes that print and return 200, and a dialog that reports
    success**
12. **What the face is today: six views, four of them a door**
13. **Where the argument fails**
14. **What follows**

*Projected at about 22 K characters across 14 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 5:

- pillar 22, `ytcluster_ui/README.md`

<!-- nav -->
*[up: Part 5](00-part.md) &middot; [5.02 `ytctl`: the console installer and operator &rarr;](02-ytctl-the-console-installer-and-operator.md)*
<!-- /nav -->
