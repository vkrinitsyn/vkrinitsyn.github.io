---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "03"
order: 303
title: "Master key against node key"
permalink: /cap/3/03-master-key-against-node-key/
---

# 03. Master key against node key

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> why there are two, how a node gets one, and what a retired node loses.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three keys, and the question each one answers**
2. **Why a master key at all, when every node already holds the app key**
3. **The node key is an identity, not a key store**
4. **The master key exists in two places only: memory, and a wrap**
5. **How a node gets it: a wrap in a replicated row**
6. **Wrap for the key we approved, not the key we found**
7. **Two doors, one approval: join and enroll**
8. **What a node keeps on disk, and what never leaves the database**
9. **A restart needs nothing from the network**
10. **Paused keeps its key; retired loses the next one, not the last one**
11. **What retirement cannot take back: the app key and module K**
12. **Status: built, tested, and not in the nightly**
13. **Where the argument fails**
14. **What follows**

*Projected at about 29 K characters across 14 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `secrets.md`, pillar 23

<!-- nav -->
*[&larr; 3.02 The chain of protection](02-the-chain-of-protection.md) &middot; [up: Part 3](00-part.md) &middot; [3.04 Admission, mutual TLS and the cluster's own CA &rarr;](04-admission-mutual-tls-and-the-clusters-own-ca.md)*
<!-- /nav -->
