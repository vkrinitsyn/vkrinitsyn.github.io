---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "13"
order: 313
title: "Column encryption"
permalink: /cap/3/13-column-encryption/
---

# 13. Column encryption

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> groups that encrypt columns; transparent column encryption as a subproject.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Encryption is declared by a group, not by a table**
2. **What the group's JSON says about each column**
3. **The declaration holds a secret's name, never a key**
4. **`enc` is a second level, beside `sal`**
5. **Cumulative levels are weak separation of duties, and that was the
   decision**
6. **The envelope binds a value to its column, its key and its row**
7. **The column map refuses before a session starts**
8. **What the database and the cluster give up on an encrypted column**
9. **Apply, revert and rotate are cluster jobs, not a migration script**
10. **A column is not encrypted until the older plaintext is gone**
11. **Refusal is the default answer, and a value that will not open ends the
    session**
12. **What is built, what is covered, and what is not published**
13. **Where the argument fails**
14. **What follows**

*Projected at about 28 K characters across 14 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md` §`labac_groups`, `secrets.md` §Subproject

<!-- nav -->
*[&larr; 3.12 Declaring levels in the schema](12-declaring-levels-in-the-schema.md) &middot; [up: Part 3](00-part.md) &middot; [3.14 Filtering input and output &rarr;](14-filtering-input-and-output.md)*
<!-- /nav -->
