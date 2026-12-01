---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "03"
order: 503
title: "The web UI, built in"
permalink: /cap/5/03-the-web-ui-built-in/
---

# 03. The web UI, built in

> **Planned - not written yet (step 2).** The chapter's contract, from the plan:
> the Vue application shipped inside the binary; running it as a service.

## Planned sections

*To be written. The thesis above is this chapter's contract: it says what the
reader should be able to do afterwards, and the written chapter has to deliver
exactly that or the plan entry is wrong and gets corrected rather than quietly
widened.*

1. **The UI is one binary and a browser**
2. **`build.rs` makes `web/dist` a table in the binary, and nothing is read
   from disk**
3. **A build without the UI is a warning for a developer and an error for a
   package**
4. **The front-end build refuses before Vite runs, and six languages are a
   test, not a review**
5. **The whole UI is four routes, and a path that is not a file's name gets
   none of them**
6. **Every answer carries the same six headers, and that moved one script out
   of the page**
7. **HTTPS is yui's own, on the certificate in its config row**
8. **The API mounts before the UI, and the UI's catch-all is last**
9. **`ytctl --ui` installs it as `yui.service`, and yui writes the same unit
   itself**
10. **The key and the instance id are kept, or the clusters go with them**
11. **Under systemd nobody answers the first-start questions**
12. **Development is a proxy to the real server, not a second one**
13. **What the built-in UI does not contain**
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

- `ytcluster_ui/README.md`

<!-- nav -->
*[&larr; 5.02 `ytctl`: the console installer and operator](02-ytctl-the-console-installer-and-operator.md) &middot; [up: Part 5](00-part.md) &middot; [5.04 The dashboard &rarr;](04-the-dashboard.md)*
<!-- /nav -->
