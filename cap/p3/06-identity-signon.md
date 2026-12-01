---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "06"
order: 306
title: "Identity: `signon`"
permalink: /cap/3/06-identity-signon/
---

# 06. Identity: `signon`

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> accounts, argon2, sessions, what the tables keep, and what the design
> deliberately avoids.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **`signon` is a crate, and it solves half the problem**
2. **An account is one row, and both of its halves are optional**
3. **argon2id at the crate's defaults, and a password policy that is length
   and nothing else**
4. **One answer for every rejection**
5. **Sessions are rows, and the cookie is not one of them**
6. **No secret is compared in application code**
7. **A mailed code the database cannot read, and the key it takes from the
   cluster**
8. **What the schema keeps, and the one secret kept in the clear**
9. **The origin guard, and a browser mark that is not a boundary**
10. **Who the caller is, and the limits that depend on the answer**
11. **One check per request would be one replicated write**
12. **What this design deliberately avoids**
13. **What is tested, and from where**
14. **Where the argument fails**
15. **What follows**

*Projected at about 24 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md`, `signon/DESIGN.md` §§1-4

<!-- nav -->
*[&larr; 3.05 SecretKV on the etcd KV](05-secretkv-on-the-etcd-kv.md) &middot; [up: Part 3](00-part.md) &middot; [3.07 Authentication for machines &rarr;](07-authentication-for-machines.md)*
<!-- /nav -->
