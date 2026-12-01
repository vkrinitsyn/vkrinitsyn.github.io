---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "08"
order: 308
title: "SSO: OAuth2, SAML and the broker"
permalink: /cap/3/08-sso-oauth2-saml-and-the-broker/
---

# 08. SSO: OAuth2, SAML and the broker

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> the flows, and the security invariants every handler upholds.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Authentication is step one of four, and it ends at a subject**
2. **Three deployments in one crate, picked by a feature flag**
3. **One authorization-code flow, and a table instead of a module per
   provider**
4. **`state` is single-use and server-side, and the PKCE verifier is kept
   nowhere**
5. **What may join an existing account: a vouched address, and never a
   connection identity**
6. **Two answers to an address nobody vouches for: a mailed code, or an
   account with no email**
7. **`id_token` verification is where "from this IdP, for us, for this
   attempt" is decided**
8. **A customer IdP is learned from discovery, pinned to the issuer named, and
   trusted only inside proved domains**
9. **SAML: every narrowing is a refusal, and the verifier is switched off**
10. **The broker: a ticket only the starting browser can spend, on the site it
    was minted for**
11. **A federated site drops the providers it loaded itself, and nobody gets
    an account they did not ask for**
12. **Cross-site POSTs: two exemptions by exact path, and `redirect_to` stays
    site-relative**
13. **What the cluster's own run verifies, and what it does not**
14. **Where the argument fails**
15. **What follows**

*Projected at about 31 K characters across 15 sections - the sources carry
more than the chapter needs.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md` §SSO, `DESIGN.md` §§4-5

<!-- nav -->
*[&larr; 3.07 Authentication for machines](07-authentication-for-machines.md) &middot; [up: Part 3](00-part.md) &middot; [3.09 LABAC defined &rarr;](09-labac-defined.md)*
<!-- /nav -->
