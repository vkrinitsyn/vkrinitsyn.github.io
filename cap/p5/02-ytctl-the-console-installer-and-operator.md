---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "02"
order: 502
title: "`ytctl`: the console installer and operator"
permalink: /cap/5/02-ytctl-the-console-installer-and-operator/
---

# 02. `ytctl`: the console installer and operator

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> dependency and version checks, every command shown, `--batch` for unattended.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three modes in one binary, and no path between them**
2. **What it checks before it changes anything: GLIBC, PostgreSQL 14 to 19,
   and a binary that matches both**
3. **The eight steps of `--batch`, in the order it runs them**
4. **`--batch` is the primary mode because the primary caller is a script**
5. **"Shows every command it runs" means `-v`, `-n` and `--nosudo`, not the
   default**
6. **The exit code is the whole interface for an unattended run**
7. **The wizard is thirteen checks with a fix behind each, and the fifth is
   five checks of its own**
8. **The control TUI keeps its own encrypted configuration, and shares the row
   with the web UI**
9. **Uninstall is a mode of its own, and `--dry_run` does not reach it**
10. **`--copy`: a node cloned with `pg_basebackup`, in ten steps that each say
    how to undo them**
11. **Six locales, and an audit that proves only that the keys exist**
12. **What the nightly asserts about the installer, and what it never
    touches**
13. **The agentic walk: how the terminal interface got its first real test**
14. **Where the argument fails**
15. **What follows**

*Projected at about 30 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 5:

- pillar 25, `ytcluster_ui/README.md` §ytctl TUI

<!-- nav -->
*[&larr; 5.01 Why a cluster needs a face, and why SQL stays the API](01-why-a-cluster-needs-a-face-and-why-sql-stays-the-api.md) &middot; [up: Part 5](00-part.md) &middot; [5.03 The web UI, built in &rarr;](03-the-web-ui-built-in.md)*
<!-- /nav -->
