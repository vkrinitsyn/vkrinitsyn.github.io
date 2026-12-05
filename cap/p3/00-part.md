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

Part 3 holds security to one aim: configuration stays simple, and nothing is
given up in flexibility for it. A protection is switched on by one row of the
configuration table or declared by one key in the schema file, and it is off
until it is. Where a framework already exists - PostgreSQL row-level security,
OAuth2, OIDC and SAML, an OPA policy server, the etcd key-value API, X.509
certificates and mutual TLS - the part uses it and extends it rather than
replacing it. And because `ytproxy` rewrites each statement before a node sees
it, an ad-hoc query is filtered by the same predicate as an application's, which
is also what lets a statement a language model writes run as the person who
asked. That guardrail is design, and the chapters say which parts are.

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
*[&larr; 2.17 Verified, and not built](../p2/17-verified-and-not-built.md) &middot; [up: Solving CAP](../README.md) &middot; [3.01 A threat model for a multi-writer cluster &rarr;](01-a-threat-model-for-a-multi-writer-cluster.md)*
<!-- /nav -->
