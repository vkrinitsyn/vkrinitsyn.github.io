---
layout: book
book: cap
lang: en
kind: chapter
part: 4
chapter: "16"
order: 416
title: "Commuting patches: the row change that blocks nobody"
permalink: /cap/4/16-commuting-patches-the-row-change-that-blocks-nobody/
---

# 16. Commuting patches: the row change that blocks nobody

> **Planned - not written yet (step 2).** The chapter's contract, from the
> plan: the theory under the merge path of chapter 1.16 and under the document
> chapter that follows this one - a row change that is **transactional and
> blocks nobody**, which is a different idea from a lock held for a shorter
> time.
>
> The mechanism is a published library, `diff_doc` (`diff-doc-rs`), so the
> theory can be stated against something a reader can run. Its law is the whole
> chapter in one line: `Base + patch_A + patch_B` equals
> `Base + patch_B + patch_A` **whenever the two patches are disjoint**, and the
> later one is refused when they are not. Which is why the merge path of
> chapter 1.16 can let two writers touch one row without either waiting, and
> why it cannot do so when they touch the same path.
>
> What the chapter has to deliver: why three-way compare-apply is the right
> frame rather than last-writer-wins or a lock; what disjoint means on a map
> and on a list, and why list indices are the hard case - a deletion at an
> index below another patch's update is the shape that does not commute; the
> patch vocabulary beyond insert, update and delete, where **swap** and
> **clone** exist to make a patch smaller rather than to add expressiveness;
> what happens to the patch that is refused, and why refusing it is the design
> rather than a limitation; and the two places the cluster already uses it -
> each node's schema gate comparing its live schema with the leader's before
> any data is compared, and two writers changing the same `jsonb` document.
>
> The chapter is **theory with a reference implementation**, not a tour of an
> API. Chapter 4.17 is the document surface built on it; chapter 2.09 is the
> schema side; chapter 1.23's `diff_data` is the row-level cousin and is a
> different problem - it reconciles two databases after the fact, where this
> one keeps two writers from needing to be reconciled at all.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The law, and the condition that makes it one**
2. **Blocking nobody is not a lock held for less time**
3. **Three-way, because two images cannot tell a merge from an overwrite**
4. **A patch is hunks: a path, and one of six actions**
5. **On a map, disjoint is a test on paths**
6. **On a list, disjoint is index arithmetic - and a delete below an update is
   the shape that fails**
7. **Swap and clone shrink the patch, and cost it an extra path**
8. **Refusing is the design: the pair, the reason, and a SQL state that says
   do not retry**
9. **The same law over text, GNU patches and five other formats - and the wire
   that carries it**
10. **How the law is tested: paired cases, 3000 seeded rounds, and a 90%
    gate**
11. **Use one, shipped: the schema gate compares a node's schema with the
    leader's**
12. **Use two: documents - and the three places the cluster merges in its own
    code instead**
13. **Proven on real nodes, and what the first run found**
14. **Where the argument fails**
15. **What follows**

*Projected at about 27 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 4:

- `diff-doc-rs/README.md`, `diff-doc-rs/tests`, `cap.md` §3.3 merge rule

<!-- nav -->
*[&larr; 4.15 Hybrid clusters: PostgreSQL, MySQL, SQLite](15-hybrid-clusters-postgresql-mysql-sqlite.md) &middot; [up: Part 4](00-part.md) &middot; [4.17 Documents: MongoDB API, `jsonb`, and commuting patches &rarr;](17-documents-mongodb-api-jsonb-and-commuting-patches.md)*
<!-- /nav -->
