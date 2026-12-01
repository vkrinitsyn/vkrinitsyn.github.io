---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "04"
order: 304
title: "Admission, mutual TLS and the cluster's own CA"
permalink: /cap/3/04-admission-mutual-tls-and-the-clusters-own-ca/
---

# 04. Admission, mutual TLS and the cluster's own CA

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> an operator approves a node before it joins; certificates from the cluster's
> CA.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The gate is a configuration row, and it ships off**
2. **Unconfirmed: visible to everyone, counted by no one**
3. **The node keypair is the identity, and nothing replaces it quietly**
4. **The approval is a signed row, written as SQL on the leader**
5. **Who may approve is who may write the configuration table**
6. **What an approval protects against, and the one thing it cannot**
7. **Two more doors, and the record that arms them**
8. **A proof proves a key, not a channel**
9. **The CA is a cluster secret, one per master key version**
10. **One port, both protocols - and the three calls that stay plaintext**
11. **Across a link the upper countersigns the lower's CA; a lite node is
    admitted by its CA alone**
12. **What the operator reads, and the expiry nobody samples**
13. **What was run: a gate in the suite, a transport in one lab**
14. **Where the argument fails**
15. **What follows**

*Projected at about 30 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- pillar 23, `health.md`

<!-- nav -->
*[&larr; 3.03 Master key against node key](03-master-key-against-node-key.md) &middot; [up: Part 3](00-part.md) &middot; [3.05 SecretKV on the etcd KV &rarr;](05-secretkv-on-the-etcd-kv.md)*
<!-- /nav -->
