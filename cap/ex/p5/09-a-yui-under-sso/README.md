# 09-a-yui-under-sso - what a `yui` started with `--sso` answers, route by route

**Class: Verified** - the test lines below are suite S10's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:53 UTC), read in
`target/suites/s10.log` under the `yui` tree on lab3. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. Nothing was run
on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s10` on a docker
host.

**Chapter:** 5.09, *Sign-in through `signon`*
**Supports:** the sections *What the flag switches off*, *Every request
asks `signon` again*, *A cookie, and an origin guard in place of a proof*
and *What the browser is told*.

## What it shows

The fixture is the last file of `09-the-file-read-strictly`, beside this
directory: `default_group = "guest"` for `example.com`, and `dba` as Oper
of every cluster. No identity provider is configured, so no one signs in;
every assertion is about a caller with no `signon` session. `<yui>` is the
fixture's origin.

| request | answer | test |
|---|---|---|
| `GET /auth/mode` | 200, `"sso": true` | `a1` |
| `GET /auth/check` | 401 `do login` - no first run | `a2` |
| `PUT /auth/login`, `POST /auth`, `PUT /auth/new`, `PUT /auth/pwd`, with a setup token and `<yui>` as origin | 409 each - `yui`'s own accounts are off | `b1` |
| `GET /api/account/oauth` | 200 - `signon`'s routes are mounted | `c1` |
| `GET /api/account/me` | 401 - no session | `c1` |
| `POST /api/account/register`, `/login`, `/verify`, `/password-reset/request`, `/password` | 404 each - the file does not allow passwords | `c2` |
| `GET /c/cfg`, `/auth`, `/c/self` | 401 each | `d1` |
| `GET /c/cfg` with `yui`'s own cookie, `Authentication=not-a-session` | 401 - that cookie is no session here | `d1` |
| `POST /api/account/logout`, `Origin: https://evil.example` | 403 - the origin guard | `e1` |
| the same with `Origin: <yui>` | not 403 - its own origin passes | `e1` |
| `GET /auth/mode`, `Origin: https://evil.example` | 200 - a read is not refused by its origin | `e1` |
| Chrome at `/v/login`, `/v/sso/confirm`, `/v/sso/forgot` | a title, no setup-token field, each page renders | `f1` |

## The run

```
running 8 tests
test a1_the_mode_is_sso ... ok
test a2_there_is_no_first_run_and_check_says_login ... ok
test b1_yuis_own_accounts_are_off ... ok
test c1_signons_routes_are_there ... ok
test c2_the_password_routes_are_off_unless_the_file_allows_them ... ok
test d1_a_guarded_route_needs_signons_session ... ok
test e1_a_write_from_another_origin_is_refused ... ok
test f1_the_sso_pages_render ... ok

test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.80s
```

The three harness lines before it are the previous example's.

## What to look for

- **409, not 404.** `yui`'s own account routes are there and refuse: the
  answer says the instance is in the other mode.
- **The guard is on writes with an `Origin`.** A read from another origin
  is answered; a write from one is 403 before any route runs.
- **No first run under `--sso`.** No 417, no setup token, no Register page.

## What it cannot show

- **A signed-in caller.** The suite's own header says so: signing an
  account in needs a provider, a mock OpenID Connect server, which the
  fixture does not have. So no test here reaches a group, a 403 for an
  account no rule names, or a suspended account refused on its next
  request.
- **The per-request read's cost.** Nothing is timed.

## Source

`tests/sso_test.rs`, `tests/suites/s10.sh` (`yui`, MIT, at `f1f521f`); the
lab run's `target/suites/s10.log`.
