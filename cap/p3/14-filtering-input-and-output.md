---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "14"
order: 314
title: "Filtering input and output"
permalink: /cap/3/14-filtering-input-and-output/
---

# 14. Filtering input and output

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> what `ytproxy` may rewrite on the way in and redact on the way out.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Why the plain value may exist only in the proxy**
2. **The rewrite happens on the parse tree, never on the text**
3. **The way in was always rewritten; the way out was only forwarded**
4. **The filter reaches what the statement names, and nothing else**
5. **Failing closed is a list of refusals, and the list is the design**
6. **The statements ytproxy answers itself and never passes on**
7. **Sealing on the way in: a literal, a Bind, and a key taken first**
8. **Opening on the way out: a pack that carries the statement's own tag**
9. **The envelope's AAD, and what the CHECK cannot prove**
10. **What the column can no longer do - in the database, and in the cluster**
11. **A refusal is three texts: the client's, the log's and the audit's**
12. **Keys live in the session, not in the pool**
13. **Status: built and unit-tested, absent from the end-to-end check**
14. **Where the argument fails**
15. **What follows**

*Projected at about 28 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `secrets.md` §Review: encryption in ytproxy

<!-- nav -->
*[&larr; 3.13 Column encryption](13-column-encryption.md) &middot; [up: Part 3](00-part.md) &middot; [3.15 Key rotation, revocation, recovery &rarr;](15-key-rotation-revocation-recovery.md)*
<!-- /nav -->
