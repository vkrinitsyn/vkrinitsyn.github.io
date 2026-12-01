---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "20"
order: 420
title: "LLM as glue"
permalink: /cap/4/20-llm-as-glue/
---

# 20. LLM as glue

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> `yt_llm()`: plain language to PostgreSQL SQL, ClickHouse SQL or a DataFusion
> script, chosen by where the data lives; the catalog goes to the model, never
> a row.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The call, and what the caller still owns**
2. **Three lists, one per engine**
3. **The catalog goes to the model, never a row**
4. **The model picks tables; the node picks the engine**
5. **Never a partial number**
6. **What a shard does to a question**
7. **Two flows, one switch**
8. **One model per purpose, and why ClickHouse needs its own**
9. **Every statement is checked before a row is read**
10. **Who the statement runs as, and where the rows come from**
11. **No time limit, and a cancel that reaches the model**
12. **The answer is kept, so the rows ask no model**
13. **The model box, and the cluster's side of it as rows**
14. **Where the argument fails**
15. **What follows**

*Projected at about 29 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `llm/agent.md`, `llm/llm2.md`, `yt/llm.md`, `yt-cluster-tests/llm/report.md`

<!-- nav -->
*[&larr; 4.19 Service discovery: DNS](19-service-discovery-dns.md) &middot; [up: Part 4](00-part.md) &middot; [4.21 Measured model quality, and the guardrail &rarr;](21-measured-model-quality-and-the-guardrail.md)*
<!-- /nav -->
