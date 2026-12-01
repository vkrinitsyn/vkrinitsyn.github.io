---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "11"
order: 311
title: "RLS against LABAC"
permalink: /cap/3/11-rls-against-labac/
---

# 11. RLS against LABAC

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> three places enforcement can live - Rust, SQL with optional RLS, or an SQL
> rewrite in `ytproxy` - and the trade each makes.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Enforcement is a deploy-time choice, not a property of LABAC**
2. **The decision is one Rust function; the three places differ in who calls
   it**
3. **Place one: the application asks, and nothing in the database changes**
4. **Place two: policies in SQL, and what schema_guard installs to make them
   work**
5. **Place three: ytproxy rewrites the parse tree, never the text**
6. **What rls means here: ytproxy switches the role, the extension locks it**
7. **The hole that made the lock necessary**
8. **No key in the database: why the token left the rls path**
9. **Seven places a value shows in PostgreSQL**
10. **What the lsr rewrite cannot see**
11. **What rls cannot do: a path back to its own table, and a role for every
    group**
12. **A hidden parent denies in both modes, and both return the same rows**
13. **Choosing: the table**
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

- `secrets.md` §Review: rls as a role switch
- `arch1_22.md`

<!-- nav -->
*[&larr; 3.10 Mapping roles to attributes](10-mapping-roles-to-attributes.md) &middot; [up: Part 3](00-part.md) &middot; [3.12 Declaring levels in the schema &rarr;](12-declaring-levels-in-the-schema.md)*
<!-- /nav -->
