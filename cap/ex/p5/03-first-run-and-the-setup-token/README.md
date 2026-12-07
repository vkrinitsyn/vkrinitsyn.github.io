# 03-first-run-and-the-setup-token - a `yui` with no user, and the one token that makes the first Root

**Class: Verified** - the test lines below are suite S1's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:50 to 23:51 UTC),
read in `target/suites/s1.log` under the `yui` tree on lab3. The tree run
was `8a808fd` with uncommitted changes, committed as `263e232`; the
published 0.4.1 (`f1f521f`) differs from it only in a workflow file.
Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s1` on a docker
host. The fixture starts two `yui`s with no user and hands their setup
tokens to the tests.

**Chapter:** 5.03, *The web UI, built in*
**Supports:** the section *The first user, and the setup token* - the
routes that answer differently before the first user, the token in the
`X-Setup-Token` header, and the token's end once a user exists.

## What it shows

Before any user (the tests' order is their names' order):

```
GET  /auth/mode                                   200 {"sso": false}
GET  /auth/check                                  200 do register
GET  /c/cfg                                       417
PUT  /auth/new  {"login": "root", "new_pwd": P, "old_pwd": P}
                                                  401   (no token)
PUT  /auth/new  X-Setup-Token: not-the-token      401
POST /auth      {"login": "root", ...}            401   (register, no token)
POST /auth      X-Setup-Token: <token>  old_pwd another
                                                  401, and still "do register"
PUT  /auth/new  X-Setup-Token: <token>            2xx, then GET /auth = 200 Root
```

After it:

```
GET  /auth/check                                  401 do login
POST /auth      X-Setup-Token: <token>            401   (already registered)
PUT  /auth/new  X-Setup-Token: <token>            401   (now a login: no such user)
GET  /c/cfg                                       401; signed in as root: 200
```

`P` is the test's password; `old_pwd` is the repeat field on the way in.
The status codes and texts are the tests' assertions, not a transcript.
The browser test, `e1`, does the same through the Register page of a
second fresh `yui`: the page shows a `setup-token` field, a wrong token
shows an alert, the right one signs in past the page, and `/auth/check`
then says `do login`.

## The run

```
running 14 tests
test a1_health_is_its_version ... ok
test a2_health_txt_is_text ... ok
test a3_mode_is_its_own_login ... ok
test b1_check_says_register_before_any_user ... ok
test b2_a_guarded_route_before_any_user_is_417 ... ok
test c1_the_first_root_without_the_token_is_refused ... ok
test c2_the_first_root_with_a_wrong_token_is_refused ... ok
test c3_register_without_the_token_is_refused ... ok
test c4_register_with_two_different_passwords_is_refused_and_makes_no_user ... ok
test d1_the_first_root_with_the_token_is_signed_in_as_root ... ok
test d2_with_a_user_check_says_login ... ok
test d3_the_token_no_longer_makes_a_root ... ok
test d4_a_guarded_route_now_needs_a_login ... ok
test e1_the_register_page_makes_the_first_root ... ok

test result: ok. 14 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.32s
```

## What to look for

- **417 before 401.** Before the first user a guarded route answers 417,
  which the application reads as "show the Register page"; after it, 401.
- **The token ends.** `d3` sends the same token after the first Root and
  is refused on both first-run routes.
- **Two different passwords make nothing.** `c4` has the token and a
  mismatched repeat; the answer is 401 and the instance still has no user.

## What it cannot show

- **The file.** The token's file beside the key, its mode and its emptying
  are read from the code; the fixture reads the token, the tests do not look
  at the file.
- **`--sso`.** Under `--sso` there is no first run at all; that is S10,
  chapter 09.

## Source

`tests/first_run_test.rs` and `tests/suites/s1.sh` (`yui`, MIT, at
`f1f521f`); the lab run's `target/suites/s1.log`.
