---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "06"
order: 406
title: "etcd API v3 as the cluster's key-value store"
permalink: /cap/4/06-etcd-api-v3-as-the-clusters-key-value-store/
---

# 06. etcd API v3 as the cluster's key-value store

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> a standard interface instead of a bespoke one; what is supported and what
> will not be.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The surface answers on the node's own port, and only where it is switched
   on**
2. **The interface is not ours to change: etcd's protos, byte for byte,
   weekly**
3. **Proven from outside, with a client that knows nothing about this server**
4. **The supported surface, service by service**
5. **There are no revisions, so there is no replay**
6. **Calls that answer and do nothing, and why that is the honest shape**
7. **Cluster, election and storage: the three it will not do, and who does
   them**
8. **Two prefixes under which a key is not a key**
9. **A key's reach is configuration, not convention**
10. **One node decides leases and locks, and records it before it answers**
11. **Cluster sequences without a new service: a queue pair carries them**
12. **Authentication is signon's, and this cluster has not turned it on**
13. **Every error carries a code; only its text has a language**
14. **Where the argument fails**
15. **What follows**

*Projected at about 28 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `etcd/README.md`

<!-- nav -->
*[&larr; 4.05 Cadence, circuit breaker, traffic shaper](05-cadence-circuit-breaker-traffic-shaper.md) &middot; [up: Part 4](00-part.md) &middot; [4.07 Queues with order and delivery guarantee &rarr;](07-queues-with-order-and-delivery-guarantee.md)*
<!-- /nav -->
