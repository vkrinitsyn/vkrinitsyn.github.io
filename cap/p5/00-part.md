---
layout: book
book: cap
lang: en
kind: part
part: 5
order: 500
title: "YUI: the cluster's face"
short_title: "YUI: the cluster's face"
onepage_title: "Part 5. YUI: the cluster's face"
permalink: /cap/5/
---

# Part 5. YUI: the cluster's face

Almost every operation in this system is a row in a table and almost every
status is a `select`, which is the right API and a poor interface. This part is
about `yui`, the interface: one binary that speaks PostgreSQL and SSH to the
cluster and HTTPS to a browser, with its Vue application built in. What it
reads and how it grades a node's own report; the configuration rows it writes,
and where a save overwrites more than it shows; what it runs on a host through
`ytctl`, and the minimum it needs to start. Sign-in through `signon` by a
strict rules file, and a session that carries a proof of possession, read
against the standards. Then the no-code forms and flows - the formats chosen,
the plan, approvals as a modelled process, levels applied to rows and fields -
which are in the repository and not yet in the binary, and what an audit trail
of the interface would need. It closes with the state of all of it on one
date, because this is the part of the system that changes fastest.

14 chapters. The author's original outline for this part is kept verbatim
in [the outline](../part_plan.md); the bullet-to-chapter mapping is in
[the plan](../PLAN.md) §4 Part 5.

<!-- nav -->
*[&larr; 4.21 Measured model quality, and the guardrail](../p4/21-measured-model-quality-and-the-guardrail.md) &middot; [up: Solving CAP](../README.md) &middot; [5.01 Why a cluster needs a face, and why SQL stays the API &rarr;](01-why-a-cluster-needs-a-face-and-why-sql-stays-the-api.md)*
<!-- /nav -->
