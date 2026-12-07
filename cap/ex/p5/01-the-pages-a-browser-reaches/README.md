# 01-the-pages-a-browser-reaches - ten routed pages, and a browser driven through three of them

**Class: Verified** - the test lines below are suite S9's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:53 UTC), read in
`target/suites/s9.log` under the `yui` tree on lab3; the suite drives
Chrome against a `yui` whose cluster is a one-node stub. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. The route table
is read from `web/src/router.ts` at `f1f521f`. Nothing was run on the
authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s9` from a checkout
of `yui` on a docker host; the image carries Chrome.

**Chapter:** 5.01, *Why a cluster needs a face, and why SQL stays the API*
**Supports:** the section *What a browser shows today* - ten routed pages,
seven of them doors, three that read, none that writes to a cluster.

## What it shows

The Vue application's routes, as `web/src/router.ts` declares them, with
the guard each carries:

| path (under `/v/`) | view | guard |
|---|---|---|
| `/login` | `LoginView` | guest: a signed-in caller is sent to the clusters |
| `/register` | `RegisterView` | register: only before the first user |
| `/sso/confirm` | `SsoConfirmView` | guest |
| `/sso/register`, `/sso/verify`, `/sso/forgot`, `/sso/reset` | `SsoAccountView`, one per `page` | guest |
| `/` | `AppShell` > `ClustersView` | auth: otherwise to `/login?redirect=...` |
| `/clusters/:cid` | `AppShell` > `ClusterView` | auth |
| `/clusters/:cid/runtime` | `AppShell` > `ClusterView`, its second tab | auth |
| anything else | - | redirect to `/` |

The guard asks the session store (`session.check()`: `GET /auth/mode`
once, then `GET /auth` for the role), and sends a caller to `register` when
`/auth` answers 417, which it does while no user exists.
`MonitorView.vue`, `JobsView.vue` and `DiffView.vue` are in
`web/src/views/` and are named by no route.

What S9 does in the browser: signs in through `/v/login` with the form's
`user` and `password` fields; finds a cluster in the Clusters table and in
the side navigation, with the role badge reading `Root`; follows the side
link to the cluster's page and its "Runtime state" tab; switches the
language to German and checks that the heading changed; logs out and finds
that `/v/` goes back to the sign-in page; and signs a Guest in to the empty
state, "No clusters".

## The run

```
running 5 tests
test a1_the_clusters_list_and_the_side_navigation_show_a_cluster ... ok
test a2_a_clusters_page_shows_its_node_and_the_runtime_tab ... ok
test b1_the_language_switch_changes_the_page ... ok
test c1_logout_goes_back_to_the_sign_in_page ... ok
test d1_a_guest_sees_no_cluster ... ok

test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.86s
```

## What to look for

- **In the app, not by a page load.** `a2` reaches the cluster page by
  clicking the side link. Its comment gives the reason: the DPoP key lives
  in the page's memory, and a load signs the user out (chapter 10).
- **One browser login per test.** Each test makes a Root of its own for the
  browser, because `yui` keeps one DPoP key per login and the suite's API
  session of `root` must not share it.
- **What is not driven.** The suite's own header says it: the Monitor, Jobs
  and Diff views have no route and the cluster page has no rename, so
  neither is tested here - although `tests/SUITES.md` still lists "rename in
  settings" and the Monitor, Jobs and Diff pages under S9.

## What it cannot show

- **A write from a page.** No test here changes a cluster through the
  browser, because no routed page does.
- **A real cluster.** The cluster is the stub of group 1; the same pages
  against three live nodes are S13's `c1`, chapter 04.
- **The look of a page.** The suite asserts text and elements, not layout;
  no screenshot is kept.

## Source

`tests/screens_test.rs` and `tests/suites/s9.sh`; `web/src/router.ts` and
`web/src/views/` (`yui`, MIT, at `f1f521f`); the lab run's
`target/suites/s9.log`.
