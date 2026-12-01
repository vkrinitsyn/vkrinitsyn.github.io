---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "01"
order: 301
title: "A threat model for a multi-writer cluster"
permalink: /cap/3/01-a-threat-model-for-a-multi-writer-cluster/
---

# 01. A threat model for a multi-writer cluster

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> who the adversary is when every node accepts writes and every node holds the
> key material.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Every node writes, so every node holds the key material**
2. **Two threat models in one part: the box and the person**
3. **The one rule the rest of the part is checked against**
4. **The assets, and what losing each one costs**
5. **Seven roots, and every one of them is in an operator's hands**
6. **The adversaries, and what each one cannot do**
7. **Out of scope, said plainly: root and the postgres user**
8. **A stolen backup is ciphertext, and grep is how that is checked**
9. **A retired node keeps what it has already read**
10. **Admission is the boundary, and an approval is one comparison**
11. **Possession is not identity: what mutual TLS closed, and what it left**
12. **Who may change the cluster from inside a node**
13. **The default configuration has none of this**
14. **Where the argument fails**
15. **What follows**

*Projected at about 23 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- written
- `secrets.md` §The rule

<!-- nav -->
*[up: Part 3](00-part.md) &middot; [3.02 The chain of protection &rarr;](02-the-chain-of-protection.md)*
<!-- /nav -->
