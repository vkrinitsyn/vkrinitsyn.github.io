# 14-what-ci-runs - the test GitHub ran on the published commit: four login tests

**Class: Verified** - the lines below are GitHub's log of the `TestYUI`
workflow's run 47723229542 on `DBinvent/ytcluster_ui` (a push of
`f1f521f`, "fix trivy", started 2026-12-07 00:33:53 UTC, success), read
with `gh run view 47723229542 -R DBinvent/ytcluster_ui --log` and trimmed
to the test step. `Publish yui` ran after it on the same commit (chapter 03).
Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a push to `main`, or
`cargo test --test login_test -- --test-threads=1` against a running `yui`
as `tests/README.md` describes.

**Chapter:** 5.14, *Status and roadmap*
**Supports:** the section *What CI gates* - that the workflow every push
runs is the four login tests, and that the suites are not in CI.

## What it shows

The run had two jobs, `wait` (3 s) and `test` (3 min 44 s). The `test`
job builds the application and `yui`, starts `yui` against a PostgreSQL
service, installs Chrome and runs the one test binary the workflow names.

## The run

```
##[group]Run cargo test --test login_test -- --nocapture --test-threads=1
[...]
running 4 tests
test login_page_has_heading ... ok
test login_page_renders_form ... ok
test login_with_bad_credentials_shows_error ... ok
test root_redirects_to_vue_app ... ok
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.35s
```

The log's timestamps and the build's lines are cut.

## What to look for

- **What gates a release.** `publish.yml` runs after `TestYUI` passes on
  `main`. What has to pass for 0.4.1 to be published is these four tests:
  the sign-in page renders, a bad password shows an error, it has a
  heading, and `/` redirects to `/v/`.
- **The published commit itself.** Unlike the suites' lab run, this run
  is of `f1f521f` exactly.

## What it cannot show

- **Anything past the sign-in page.** Clusters, nodes, tables, `--sso`, the
  monitoring API: all of that is the lab run's (previous example).

## Source

`gh run view 47723229542 -R DBinvent/ytcluster_ui` and its `--log`;
`.github/workflows/test.yml`, `.github/workflows/publish.yml`,
`tests/login_test.rs`, `tests/README.md` (`yui`, MIT, at `f1f521f`).
