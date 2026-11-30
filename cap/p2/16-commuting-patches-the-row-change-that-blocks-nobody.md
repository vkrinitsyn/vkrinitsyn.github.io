---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "16"
order: 216
title: "Commuting patches: the row change that blocks nobody"
permalink: /cap/2/16-commuting-patches-the-row-change-that-blocks-nobody/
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
> API. Chapter 2.17 is the document surface built on it; chapter 4.09 is the
> schema side; chapter 1.23's `diff_data` is the row-level cousin and is a
> different problem - it reconciles two databases after the fact, where this
> one keeps two writers from needing to be reconciled at all.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 2:

- `diff-doc-rs/README.md`, `diff-doc-rs/tests`, `cap.md` §3.3 merge rule

<!-- nav -->
*[&larr; 2.15 Hybrid clusters: PostgreSQL, MySQL, SQLite](15-hybrid-clusters-postgresql-mysql-sqlite.md) &middot; [up: Part 2](00-part.md) &middot; [2.17 Documents: MongoDB API, `jsonb`, and commuting patches &rarr;](17-documents-mongodb-api-jsonb-and-commuting-patches.md)*
<!-- /nav -->
