---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "10"
order: 310
title: "Mapping roles to attributes"
permalink: /cap/3/10-mapping-roles-to-attributes/
---

# 10. Mapping roles to attributes

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> roles to key ranges, subject id and version in the token.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Two mappings, not one: a role onto a key range, a claim onto a subject**
2. **A role is a name, re-read on every request**
3. **`role_permissions`: a range of keys in one key space**
4. **Adjacent grants cover together: what `permits` decides**
5. **The TOML file is a working backup, and it can be out of step**
6. **A mapping rule reads one claim and gives four things**
7. **The subject is the result; the version is its identity**
8. **Named levels: the highest rule, and a person's own row above it**
9. **A ceiling caps actions, not levels; no rule means no subject**
10. **The token carries an account, a version and the levels asked**
11. **A level asked lives in the session, never in the shared ids**
12. **Groups change at the provider: five people, two modes, the old token
    refused**
13. **Three consumers, three staleness windows**
14. **Where the argument fails**
15. **What follows**

*Projected at about 27 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md` §permissions, `arch1_22.md`

<!-- nav -->
*[&larr; 3.09 LABAC defined](09-labac-defined.md) &middot; [up: Part 3](00-part.md) &middot; [3.11 RLS against LABAC &rarr;](11-rls-against-labac.md)*
<!-- /nav -->
