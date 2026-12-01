---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "09"
order: 309
title: "LABAC defined"
permalink: /cap/3/09-labac-defined/
---

# 09. LABAC defined

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> levels and attributes; why a level, and what it buys over plain ABAC.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **LABAC ships in signon and is tested there; everything outside signon is
   dated separately**
2. **Seven tables are the whole model**
3. **An attribute says which rows; a level says how far up**
4. **The subject is what labac knows of a person**
5. **The action scale is cumulative; the ceiling caps it and no named level**
6. **Named levels: `sal`, and any other name a table declares**
7. **A level asked for is never above your own**
8. **The evaluator takes the highest matching entry, then caps it**
9. **An entry on `*` crosses every department, and the level still holds**
10. **What a level buys over plain ABAC: one comparison instead of a list of
    ids**
11. **The same six numbers read as what people decide**
12. **OPA answers a named level when clearance lives elsewhere**
13. **Six people, four tables: the model as a fixture**
14. **Where the argument fails**
15. **What follows**

*Projected at about 28 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md` §LABAC, `schema_labac.yaml`

<!-- nav -->
*[&larr; 3.08 SSO: OAuth2, SAML and the broker](08-sso-oauth2-saml-and-the-broker.md) &middot; [up: Part 3](00-part.md) &middot; [3.10 Mapping roles to attributes &rarr;](10-mapping-roles-to-attributes.md)*
<!-- /nav -->
