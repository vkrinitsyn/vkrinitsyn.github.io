---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "07"
order: 307
title: "Authentication for machines"
permalink: /cap/3/07-authentication-for-machines/
---

# 07. Authentication for machines

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> service accounts: OAuth2 client credentials, API key, PostgreSQL password.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **Three ways in, one row, and no way in until one is set**
2. **Client credentials: RFC 6749 §4.4, and nothing above it**
3. **The token is a claim; the row is the authority**
4. **The algorithm is the key's, never the token's**
5. **An API key is looked up by its hash, never compared**
6. **The PostgreSQL password is argon2, and a wrong name costs a wrong
   password's time**
7. **Rotation and the switch are the whole of revocation**
8. **A machine's subject: its groups, one role, version 1 forever**
9. **In the proxy, a machine is its database user name**
10. **The cluster's own jobs hold service accounts**
11. **The other machine surface: a daemon that authenticates people**
12. **What the token does not say**
13. **Status: shipped in signon, unused in the test estate**
14. **Where the argument fails**
15. **What follows**

*Projected at about 21 K characters across 15 sections - the sources carry the
chapter.*

## Examples

*Step 3.*

## Figures

*Step 4.*

## Sources

Planned source material, from [the plan](../PLAN.md) §4 Part 3:

- `signon/README.md` §Service accounts, `arch1_22.md`

<!-- nav -->
*[&larr; 3.06 Identity: `signon`](06-identity-signon.md) &middot; [up: Part 3](00-part.md) &middot; [3.08 SSO: OAuth2, SAML and the broker &rarr;](08-sso-oauth2-saml-and-the-broker.md)*
<!-- /nav -->
