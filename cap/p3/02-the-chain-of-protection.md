---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "02"
order: 302
title: "The chain of protection"
permalink: /cap/3/02-the-chain-of-protection/
---

# 02. The chain of protection

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> roots, master key, node key, application key - what wraps what, and what a
> compromise of each costs.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **There is no single root: seven of them, each held somewhere different**
2. **The four links inside the cluster, in order**
3. **A wrap is not an envelope, and the AAD says where each one belongs**
4. **No chain: `MK_(n+1)` is never sealed under `MK_n`**
5. **Why a master key at all, when every node already has the app key**
6. **Module `K` is a second store, and the app key cannot be taken back**
7. **The app key's own root: a key file, or the hash of a typed word**
8. **The master key is wrapped for `ytproxy` as it is for a node**
9. **What the loss of each link costs**
10. **What the chain does not protect against, stated**
11. **Fail at boot, not at first read: the canary**
12. **Off unless configured, mandatory for a hierarchy**
13. **Where the argument fails**
14. **What follows**

*Projected at about 26 K characters across 14 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `secrets.md` §§Roots, YT Cluster
- pillar 23

<!-- nav -->
*[&larr; 3.01 A threat model for a multi-writer cluster](01-a-threat-model-for-a-multi-writer-cluster.md) &middot; [up: Part 3](00-part.md) &middot; [3.03 Master key against node key &rarr;](03-master-key-against-node-key.md)*
<!-- /nav -->
