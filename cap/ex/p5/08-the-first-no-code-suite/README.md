# 08-the-first-no-code-suite - S7a against a binary with no no-code routes: two of thirteen

**Class: Verified** - the lines below are suite S7a's log in the lab run of
`yui`'s suites (`tests/run.sh`, 2026-12-06 23:52 UTC), read in
`target/suites/s7a.log` under the `yui` tree on lab3, trimmed where marked.
The run's state file records it as `s7a FAIL 12s`. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. Nothing was run
on the authoring machine. The class says where the output came from: it is
a real run, and what it verifies is that the routes are not there.
**Requires:** to read: nothing. To run: `tests/run.sh s7a` on a docker
host.

**Chapter:** 5.08, *The no-code plan*
**Supports:** the section *The state, before the plan* - the module not
compiled and not mounted, and S7a passing only the two tests that expect a
404; and the milestone section's list of what stands between the tree and
a form a person can open.

## What it shows

S7a is written against the forms' API, `POST /api/v1/nc/forms/*`: list,
save a draft, validate, publish, get, open, draft by a model, and who may
do which. Its fixture is a PostgreSQL with the stub, a configuration module
`stub` of two settings, the `yt_nc` tables, and a `yui` with its first Root.
A form document it saves:

```yaml
title: First
base: config:stub
```

Against 0.4.1's tree every route under `/api/v1/nc` is unknown, so every
request answers 404. The two tests that pass are the two whose expected
answer is a 404: an unknown form, and an unknown cluster.

## The run

```
running 13 tests
test a1_a_saved_draft_is_listed_and_read_back ... [a banner of schema_guard cut]
thread 'a1_a_saved_draft_is_listed_and_read_back' (7) panicked at tests/nocode_forms_test.rs:40:5:
assertion `left == right` failed: ""
  left: 404
 right: 200
[backtrace note cut]
FAILED
test a2_saving_a_draft_again_changes_that_draft ...
thread 'a2_saving_a_draft_again_changes_that_draft' (9) panicked at tests/nocode_forms_test.rs:67:5:
assertion `left == right` failed: still version 1: ""
  left: (404, None)
 right: (200, Some(1))
[...]
test d2_open_of_no_such_form_is_404 ... ok
test e1_draft_has_no_model_service_yet ...
thread 'e1_draft_has_no_model_service_yet' (23) panicked at tests/nocode_forms_test.rs:161:5:
assertion `left == right` failed: ""
  left: 404
 right: 501
[...]
test f3_others_are_refused_every_route ...
thread 'f3_others_are_refused_every_route' (29) panicked at tests/nocode_forms_test.rs:203:13:
assertion `left == right` failed: "Guest" /forms/list
  left: 404
 right: 403
[...]
test f4_an_unknown_cluster_is_404 ... ok

failures:
    a1_a_saved_draft_is_listed_and_read_back
    a2_saving_a_draft_again_changes_that_draft
    b1_validate_lists_the_problems_and_save_refuses_them
    b2_a_later_version_may_not_change_the_base
    c1_publish_then_a_new_draft_beside_it
    c2_publish_needs_a_version_of_a_draft
    d1_open_gives_the_schema_of_the_config_module
    e1_draft_has_no_model_service_yet
    f1_a_reader_sees_the_published_version_only_and_edits_nothing
    f2_an_oper_edits_forms
    f3_others_are_refused_every_route

test result: FAILED. 2 passed; 11 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.54s
```

The log then prints `yui`'s own log for the suite; it is cut here.

## What to look for

- **Every failure is the same failure.** `left` is 404 in each: not a wrong
  answer from the forms' code, but no route at all.
- **The expected answers are the design.** `right` is what the tests want
  once the module is mounted: 200 for a draft saved and read back, 501 for a
  model's draft with no model service, 403 for a Guest.
- **Two passes that prove nothing.** `d2` and `f4` expect 404, which a
  missing route also gives.

## What it cannot show

- **The forms' code working.** Nothing here reaches it; its unit tests
  have no run this book read.
- **S7b to S7e.** They are named in `tests/SUITES.md` and not written.

## Source

`tests/nocode_forms_test.rs` and `tests/suites/s7a.sh` (`yui`, MIT, at
`f1f521f`); `tests/SUITES.md`; the lab run's `target/suites/s7a.log` and
`target/suites/state`.
