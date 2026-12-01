---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "09"
order: 509
title: "Sign-in through `signon`"
permalink: /cap/5/09-sign-in-through-signon/
---

# 09. Sign-in through `signon`

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> `--sso`, and what the UI is allowed to know.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **What yui's own login is, and why `--sso` exists**
2. **One flag, and the doors it closes**
3. **The file is the whole policy, and it is read before anything else**
4. **A rule names an address or a role, and the first one decides**
5. **Five groups, and the scope three of them must state**
6. **The accounts become rows in yui's own database**
7. **The providers are the environment's, and three of them need a mail
   relay**
8. **The rules name addresses, so the address must be vouched for**
9. **Every request asks signon again**
10. **A cookie, not a bound token: the origin guard stands in for DPoP**
11. **What the interface is allowed to know**
12. **signon's data key comes from yui's key file**
13. **What is tested, and on what**
14. **Where the argument fails**
15. **What follows**

*Projected at about 27 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 5:

- `ytcluster_ui/README.md` §Sign-in, `sso.sample.toml`

<!-- nav -->
*[&larr; 5.08 The no-code plan](08-the-no-code-plan.md) &middot; [up: Part 5](00-part.md) &middot; [5.10 JWT against DPoP &rarr;](10-jwt-against-dpop.md)*
<!-- /nav -->
