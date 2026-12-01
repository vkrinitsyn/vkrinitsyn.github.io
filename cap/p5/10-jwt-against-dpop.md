---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "10"
order: 510
title: "JWT against DPoP"
permalink: /cap/5/10-jwt-against-dpop/
---

# 10. JWT against DPoP

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> bearer tokens and proof of possession: the threat each answers, and which one
> an operator console needs.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A bearer token, and the single assumption under it**
2. **The console's session is a cookie, not a header**
3. **Where a bearer token is unavoidable: the path through the database**
4. **Proof of possession, as RFC 9449 defines it**
5. **What yui signs, field by field**
6. **A proof is bound to the target the client sent**
7. **One proof, one request**
8. **Which threat each mechanism answers**
9. **Proof of possession needs a secure context**
10. **The key is registered per login, in memory**
11. **A verifier that cannot mint**
12. **What an operator console actually needs**
13. **Where the argument fails**
14. **What follows**

*Projected at about 26 K characters across 14 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 5:

- standards (RFC 7519, RFC 9449), `arch1_22.md`

<!-- nav -->
*[&larr; 5.09 Sign-in through `signon`](09-sign-in-through-signon.md) &middot; [up: Part 5](00-part.md) &middot; [5.11 BPMN for approvals and processes &rarr;](11-bpmn-for-approvals-and-processes.md)*
<!-- /nav -->
