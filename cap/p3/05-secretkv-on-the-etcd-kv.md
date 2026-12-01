---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "05"
order: 305
title: "SecretKV on the etcd KV"
permalink: /cap/3/05-secretkv-on-the-etcd-kv/
---

# 05. SecretKV on the etcd KV

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> secrets kept encrypted in the cluster, readable only on approved nodes - no
> separate vault.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **"SecretKV" names a mirror; the store is a config table**
2. **Eight row kinds, one of which never leaves the database**
3. **The envelope, and the four substitutions its AAD refuses**
4. **"Readable only on approved nodes" is the wrap, not the mirror**
5. **`/secret/` is local, read-only, and never broadcast**
6. **Where the plaintext is, place by place**
7. **Authorization is the path a value takes, because loopback is not
   identity**
8. **A function's list of secret names is its grant**
9. **A consumer that is not a node: ytproxy enrolls through the KV**
10. **A secret named is not a secret set: the bridge's password**
11. **Rotating a value while both of them are accepted**
12. **What the operator sees, and what no query returns**
13. **Off unless configured, and mandatory in a hierarchy**
14. **Where the argument fails**
15. **What follows**

*Projected at about 31 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `secrets.md` §etcds, pillar 14

<!-- nav -->
*[&larr; 3.04 Admission, mutual TLS and the cluster's own CA](04-admission-mutual-tls-and-the-clusters-own-ca.md) &middot; [up: Part 3](00-part.md) &middot; [3.06 Identity: `signon` &rarr;](06-identity-signon.md)*
<!-- /nav -->
