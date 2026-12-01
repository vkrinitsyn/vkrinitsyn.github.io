---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "03"
order: 403
title: "The bindings: `DB`, `CH`, `SECRET`, DataFusion"
permalink: /cap/4/03-the-bindings-db-ch-secret-datafusion/
---

# 03. The bindings: `DB`, `CH`, `SECRET`, DataFusion

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> what a function can reach, and what it must not.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **A call runs in one namespace, as a module does**
2. **Every binding, and the condition each one is there under**
3. **A binding that failed to connect is a name that is not there**
4. **`DB`: one connection, reused, and the transaction is yours to end**
5. **One database, one role: there is no caller inside a function**
6. **`ETCD` is the whole key space, and only convention narrows it**
7. **`/secret/` cannot be reached through `ETCD`, and that is the design**
8. **`SECRET`: four methods, one column, three refusals**
9. **Rotation: check a presented value, never compare it**
10. **What the secret binding was actually measured to do**
11. **`CH`: rows configure it, and the password is not in the URL**
12. **DataFusion: a feature, a package, a scheduler - and a planner inside the
    function**
13. **`TRACE`, `RPPD_RUNTIME`, and two columns that reach nothing**
14. **There is no sandbox: what a function may do is what the process may do**
15. **Where the argument fails**
16. **What follows**

*Projected at about 28 K characters across 16 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `rppd/README.md` §§ClickHouse, Secrets, DataFusion

<!-- nav -->
*[&larr; 4.02 Server functions: Python next to the data](02-server-functions-python-next-to-the-data.md) &middot; [up: Part 4](00-part.md) &middot; [4.04 Testing a function, and `test(level)` &rarr;](04-testing-a-function-and-test-level.md)*
<!-- /nav -->
