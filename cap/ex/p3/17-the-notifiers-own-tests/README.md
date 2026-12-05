# 17-the-notifiers-own-tests - signon's notifier and its templates, in the crate's public CI

**Class: Verified** - the lines quoted below are the log of `signon`'s own
`e2e` workflow on GitHub, run `47385705078` (2026-12-04 17:19 UTC, the
scheduled run on `main` at the commit of 1.2.0), its one job `e2e`, which
runs `cargo test --all-features --no-fail-fast`. All features means both
`notify` and `notify-templates` are compiled, with the crate's own template
file. The job starts a PostgreSQL 17 service, which the log reports healthy
before the tests, for the crate's tests of its account side; the notifier's
tests need no database and send to receivers the tests start on the runner.
The job passed: 202 unit tests, none failed. Trimmed where marked. Nothing
was run on the authoring machine. The nightly's `deps` suite builds `signon`
with its default features only, in which the notifier is not compiled, so
this is the run of the notifier's tests this book read.
**Requires:** to read: nothing. To run: a checkout of `signon` and `cargo`;
`cargo test --features notify-templates notify::` runs these tests alone, and
none of them needs a database or the internet.

**Chapter:** 3.17, *Notifications*
**Supports:** the sections *Three statuses in one chapter* - the notifier,
run; *An address is a secret, and a setting is a row that names it* - no
address in an error, a debug text or a label, a reason cut and scrubbed, a
template's parameters never shown, the channels named by settings; *The same
five channels, specified twice* - each channel's body, every channel
delivered, one failing channel not stopping the others; *Beyond the five, a
messenger is a template fixed at build time* - a template filled into its
request, in use when all its parameters are set, every template of the build
making a whole request, the build refusing a wrong file, a service's answer
field read; and *Three kinds of limit: the service's, the message's, the
request's* - the message's limits and the request's waits, https and
redirects.

## What it shows

The tests drive the notifier against small receivers of their own on the
runner, with plain http allowed to them and Telegram's API pointed at them.

| test | what it checks | the chapter's status |
|---|---|---|
| `notify::tests::each_channel_gets_its_own_shape` | Slack's text, Teams' one Adaptive Card, Telegram's plain text, the webhook's title, text, level and link, the mail's subject and parts | **tested** |
| `notify::tests::every_channel_is_delivered` | five channels sent at once; one result each, in the channels' order, each with its place and label; the bearer on the webhook alone; the mail through the crate's mailer | **tested** |
| `notify::tests::a_failing_channel_does_not_stop_the_others` | a channel that cannot be reached and one with no way to send fail on their own, and the third is delivered | **tested** |
| `notify::tests::a_channel_can_be_added` | one more channel after the others, with its place | **tested** |
| `notify::tests::an_error_never_carries_the_address` | no error, debug text or label carries an address, a token, a bearer or a host, even when the service's answer repeats them | **tested** |
| `notify::tests::a_reason_is_one_short_line_and_a_secret_is_scrubbed` | a service's reason cut to one short line and scrubbed | **tested** |
| `notify::tests::the_settings_name_the_channels` | the channels a set of settings names; a blank value or a chat with no token names nothing | **tested** |
| `notify::tests::a_long_text_is_cut_and_a_subject_is_one_line` | a text past its limit cut by characters; a subject one line | **tested** |
| `notify::tests::a_plain_message_and_a_link_that_is_no_web_address` | a link that is not a web address left out on every channel | **tested** |
| `notify::tests::a_telegram_message_fits_with_its_title_and_link` | a Telegram message within its UTF-16 limit, title and link kept, the text cut; a link over its length left out everywhere | **tested** |
| `notify::tests::a_rate_limit_is_waited_out_once_when_it_is_short` | a short named wait is waited once and the message goes; a long one, by the header or by Telegram's field, is the error at once | **tested** |
| `notify::tests::a_second_rate_limit_is_the_error_and_a_dated_wait_is_read` | a second 429 after the one wait is the error, no third request; a wait given as a date is read; one that cannot be read is neither waited nor retried | **tested** |
| `notify::tests::only_https_unless_allowed_and_no_redirect_is_followed` | an address that is not https refused before anything is sent; a redirect not followed, its target sent nothing | **tested** |
| `notify::template_tests::a_template_is_filled_into_its_request` | a template's address, method, headers and body filled from a message | **tested** |
| `notify::template_tests::a_template_is_used_when_all_its_params_are_set` | a template in use only when every parameter is set | **tested** |
| `notify::template_tests::a_templates_params_are_never_shown` | a template's parameters held as secrets | **tested** |
| `notify::template_tests::a_form_basic_auth_a_put_and_the_unique_keyword` | a form body, another method, and a fresh id for every message | **tested** |
| `notify::template_tests::every_template_of_the_build_makes_a_whole_request` | each template of the build makes a whole request | **tested** |
| `notify::template_tests::the_longest_message_is_within_each_services_limit` | the longest message each template can make is within its service's limit | **tested** |
| `notify::template_tests::the_answer_is_read_the_text_is_cut_and_a_wrong_set_up_is_said` | an answer field read for a service that answers 200 either way | **tested** |
| `notify::template_tests::the_build_reads_the_file_and_refuses_a_wrong_one` | the build reads a template file and refuses a wrong one, naming what is wrong | **tested** |

## The run

```
##[group]Run cargo test --all-features --no-fail-fast
[... the build, `signon` 1.2.0 compiled with every feature, trimmed ...]
     Running unittests src/lib.rs [path cut]

running 202 tests
[... 119 lines trimmed: the crate's other tests, each ok ...]
test notify::template_tests::a_form_basic_auth_a_put_and_the_unique_keyword ... ok
test notify::template_tests::a_number_is_a_number_and_an_encoded_param_is_a_secret ... ok
test notify::template_tests::a_template_is_filled_into_its_request ... ok
test notify::template_tests::a_template_is_used_when_all_its_params_are_set ... ok
test notify::template_tests::a_templates_params_are_never_shown ... ok
test notify::template_tests::every_template_of_the_build_makes_a_whole_request ... ok
test notify::template_tests::the_answer_is_read_the_text_is_cut_and_a_wrong_set_up_is_said ... ok
test notify::template_tests::the_build_reads_the_file_and_refuses_a_wrong_one ... ok
test notify::template_tests::the_longest_message_is_within_each_services_limit ... ok
test notify::tests::a_channel_can_be_added ... ok
test notify::tests::a_failing_channel_does_not_stop_the_others ... ok
test notify::tests::a_long_text_is_cut_and_a_subject_is_one_line ... ok
test notify::tests::a_plain_message_and_a_link_that_is_no_web_address ... ok
[... 1 line trimmed: another module's test, ok ...]
test notify::tests::a_reason_is_one_short_line_and_a_secret_is_scrubbed ... ok
[... 1 line trimmed: another module's test, ok ...]
test notify::tests::a_slack_link_is_escaped ... ok
test notify::tests::a_telegram_message_fits_with_its_title_and_link ... ok
test notify::tests::an_error_has_its_code_in_every_language ... ok
test notify::tests::an_error_never_carries_the_address ... ok
test notify::tests::each_channel_gets_its_own_shape ... ok
test notify::tests::every_channel_is_delivered ... ok
test notify::tests::only_https_unless_allowed_and_no_redirect_is_followed ... ok
test notify::tests::the_settings_name_the_channels ... ok
[... 34 lines trimmed: the crate's other tests, each ok ...]
test notify::tests::a_rate_limit_is_waited_out_once_when_it_is_short ... ok
test notify::tests::a_second_rate_limit_is_the_error_and_a_dated_wait_is_read ... ok
[... 23 lines trimmed: the crate's other tests, each ok ...]

test result: ok. 202 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 15.62s
```

The timestamps GitHub puts before each line are cut.

## What to look for

- **24 `notify::` tests in 202.** Without the two features none of them is
  compiled, which is why the nightly's default build has no notifier to test.
- **The two rate-limit tests come last.** They wait out a named second on
  purpose; a test that never waited would finish with the others.
- **`the_build_reads_the_file_and_refuses_a_wrong_one`.** The template file
  is checked when the crate is built, so a mistake in it is a build that
  stops, not a message that fails at run time.

## What it cannot show

- **A real service.** Every receiver is the tests' own; no message reaches
  Slack, Teams, Telegram or a mail relay, and the sixteen templates are tried
  against the crate's receivers, not against their services.
- **The five seconds a request.** No test waits out the bound on a request;
  it is **shipped**, from the crate's README.
- **A refused message not retried.** The test of a refusal checks the
  status and the reason it answers with, not that no second request was
  made; it is **shipped**.
- **YT Cluster.** `ytserv` does not depend on `signon`, and `ytproxy` builds
  it without `notify`; nothing here sends an alert of the cluster's.

## Source

The run is GitHub Actions run `47385705078` of the `e2e` workflow of
`signon`'s public repository, read with `gh run view --log`; what each test
checks is read from its `src/notify.rs` and its template module, and its
features from its manifest and workflow.
