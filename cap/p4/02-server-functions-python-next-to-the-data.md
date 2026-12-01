---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "02"
order: 402
title: "Server functions: Python next to the data"
permalink: /cap/4/02-server-functions-python-next-to-the-data/
---

# 02. Server functions: Python next to the data

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> `rppd`: triggers on insert, update, delete; kwargs; what a function requires
> of the schema.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A function is a row, and its tables come from one file**
2. **Two dispatch paths, and the cluster build has only one**
3. **The row is visible, because the commit already happened**
4. **What a call is handed, and what it is not**
5. **`schema_table` decides what fires a function, `topic` decides what queues
   behind it**
6. **Where it runs: one instance per database, and a master that is a row**
7. **Deploying a function: paste the code, or name a commit**
8. **`required_version`: what a function demands of the schema**
9. **The execution log, and the error it reported instead**
10. **The interpreter is the process: no sandbox yet**
11. **The ceiling is `max_db_connections`, and the GIL sits under it**
12. **What is tested, and what the tests had to fix first**
13. **Where the argument fails**
14. **What follows**

*Projected at about 32 K characters across 14 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `rppd/README.md`

<!-- nav -->
*[&larr; 4.01 The glue moved into the database](01-the-glue-moved-into-the-database.md) &middot; [up: Part 4](00-part.md) &middot; [4.03 The bindings: `DB`, `CH`, `SECRET`, DataFusion &rarr;](03-the-bindings-db-ch-secret-datafusion.md)*
<!-- /nav -->
