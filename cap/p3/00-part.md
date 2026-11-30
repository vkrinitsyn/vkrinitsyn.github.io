---
layout: book
book: cap
lang: en
kind: part
part: 3
order: 300
title: "Security: LABAC"
short_title: "Security: LABAC"
onepage_title: "Part 3. Security: LABAC"
permalink: /cap/3/
---

# Part 3. Security: LABAC

Every node accepts writes, so every node holds key material: that is the threat
model, and it is harsher than a single-primary one. The chain of protection from
root to master key to node key to application key, and what the loss of each
costs. Secrets kept encrypted inside the cluster, readable only on nodes an
operator approved. Identity, single sign-on and machine accounts. Then LABAC -
leveled attribute-based access control - its model, its mapping from roles, and
the three places enforcement can live: in Rust, in SQL beside row-level
security, or as a rewrite in the proxy, each with a different thing to lose.
Column encryption, filtering on the way in and out, key rotation, approvals as a
modelled flow, and an audit record meant to be read. Parts of this are design
rather than product, and the chapters say which.

19 chapters. The author's original outline for this part is kept verbatim
in [the outline](../part_plan.md); the bullet-to-chapter mapping is in
[the plan](../PLAN.md) §4 Part 3.

<!-- nav -->
*[&larr; 2.21 Measured model quality, and the guardrail](../p2/21-measured-model-quality-and-the-guardrail.md) &middot; [up: Solving CAP](../README.md) &middot; [3.01 A threat model for a multi-writer cluster &rarr;](01-a-threat-model-for-a-multi-writer-cluster.md)*
<!-- /nav -->
