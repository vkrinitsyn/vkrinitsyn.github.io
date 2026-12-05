# 06-one-code-six-languages - one rejection, one code, in every language

**Class: Verified** - the lines quoted below are the nightly's own log of the
`deps` suite in the run `20261204-050027` (2026-12-04 05:00 UTC, a forced
run), the section for `signon`, trimmed where marked. The suite runs the
crate's library and binary tests with its default features. The tests are
the crate's own unit tests, in its internal repository, on the crate's tree
at 1.2.0. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: a checkout of the crate and `cargo`;
these tests need no database.

**Chapter:** 3.06, *Identity: `signon`*
**Supports:** the section *One answer for every rejection* - that the error
code of an answer is the same in all six languages the crate answers in, so
that a client acts on the code and shows the text.

## What it shows

The crate keeps its messages in one file per language: English, German,
French, Japanese, Russian and Chinese. The tests read those files.

| test | what it checks | the chapter's status |
|---|---|---|
| `i18n::tests::every_language_has_every_message_with_the_same_code_and_places` | every error message starts with its code, no two errors share one, and a message that is no error has none; every language has exactly English's messages, each with the same places to fill and none empty | **tested** |
| `i18n::tests::a_message_is_read_in_its_language` | the credential failure's message carries one code in English and in German, with different text; a language with no messages falls back to English | **tested** |
| `i18n::tests::the_language_is_the_requests` | an error's body, inside a request in Russian, has the same code as in English and other text | **tested** |

The first row is the chapter's claim for every message at once: each error
starts with its code, and every language has every English message. The
second checks it on the one that matters here, the single credential failure
of the section, which reads differently in German and carries the same code.

## The run

```
== signon: cargo test --workspace --lib --bins
[... dependency build lines cut ...]
running 87 tests
[...]
test i18n::tests::a_message_is_read_in_its_language ... ok
[...]
test i18n::tests::every_language_has_every_message_with_the_same_code_and_places ... ok
test i18n::tests::the_language_is_the_requests ... ok
[...]

test result: ok. 87 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 11.79s
```

## What to look for

- **The code is the contract, the text is not.** The test holds the code
  fixed across languages and lets the text vary; a client that switches on
  the text would break in five languages out of six.
- **No language can fall behind.** A message added in English and not in
  another language fails the test.

## What it cannot show

- **That every rejection is one answer.** That a wrong password, an unknown
  address and an unverified account get the same status, body and code is a
  test of the crate that needs a scratch PostgreSQL; in this run it returned
  early without one and was counted as passed, so this log says nothing about
  it. The chapter keeps that claim **shipped**, its leaking nothing
  **asserted**.
- **The six languages of the mail.** The mail is checked by other tests,
  which this example does not cite.

## Source

The test names and the run are the nightly's `deps` log of the run
`20261204-050027`; what each test checks is read from the crate's source,
which is internal and is not reproduced.
