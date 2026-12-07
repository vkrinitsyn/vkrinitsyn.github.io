# 10-the-session-cookie - the cookie a login sets, and what the server does with a copy, a forgery and a link

**Class: Verified** - the test lines below are suite S2's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:51 UTC), read in
`target/suites/s2.log` under the `yui` tree on lab3. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. Nothing was run
on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s2` on a docker
host.

**Chapter:** 5.10, *JWT against DPoP*
**Supports:** the section *`yui`'s session: a token inside an encrypted
cookie* - the cookie's flags, the refresh, a changed cookie refused - and
the threat table's rows on forgery and a long-lived copy.

## What it shows

The login request, with no proof and no key (the suite's API client is not
a browser and registers no key, so its session is checked by its cookie
alone):

```
PUT /auth/login   {"login": "root", "new_pwd": "<password>"}
```

What `a1` requires of the `Set-Cookie` it answers with:

```
Authentication=<ciphertext>; ... Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=<a week>
```

(the order of the attributes and the value are not asserted; each named
part must be present). The other assertions this example reads:

| test | request | answer |
|---|---|---|
| `a2` | `GET /auth` with the session | 200 `Root`; a Guest's session reads `Guest` |
| `b3` | a wrong password, then the right one at once | 401, then 429; after 1.3 s, 200; an unknown login waits the same |
| `c1` | `PATCH /auth` without a JSON content type | 404, no route |
| `c1` | `PATCH /auth` with `Content-Type: application/json` | 200 and a new `Authentication` cookie; still signed in |
| `c2` | the same with no session | 401 |
| `d1` | `POST /auth/logout`, then `GET /auth` | the cookie is gone: 401 |
| `d2` | `GET /auth/logout` | 405, and the session stands: a link does not log out |
| `g2` | `GET /c/cfg` with `Cookie: Authentication=not-a-session` | 401 |

## The run

```
running 15 tests
test a1_the_session_cookie_is_secure_httponly_strict ... ok
test a2_a_session_says_its_group ... ok
test b1_a_wrong_password_is_refused ... ok
test b2_an_unknown_login_is_refused ... ok
test b3_after_a_failure_the_login_waits ... ok
test c1_refresh_needs_the_json_type_and_gives_a_new_cookie ... ok
test c2_refresh_without_a_session_is_refused ... ok
test d1_logout_ends_the_session ... ok
test d2_a_get_logout_is_refused ... ok
test e1_a_user_changes_its_own_password ... ok
test e2_a_wrong_old_password_changes_nothing ... ok
test e3_another_users_password_is_not_changed ... ok
test f1_a_certificate_update_is_not_implemented ... ok
test g1_every_guarded_route_without_a_session_is_401 ... ok
test g2_a_changed_cookie_is_401 ... ok

test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 3.22s
```

## What to look for

- **The cookie is the only carrier.** The suite never sends an
  `Authorization` header; the session is the cookie or nothing.
- **A refresh needs a JSON type.** A cross-site form cannot set
  `Content-Type: application/json` without a preflight, so the refresh
  route is not reachable by a plain form post.
- **Logout is not a link.** `GET /auth/logout` is refused, so an image tag
  or a link on another page cannot end a session.
- **Waiting is per name.** A failed login makes the next attempt of that
  name wait, an unknown name included, so a guess costs time and says
  nothing about which names exist.

## What it cannot show

- **The proof.** The suite's client registers no key, so S2's requests are
  checked by cookie alone; a proof is in the browser suites (S9, S13), next
  example.
- **The token's contents.** The cookie is ciphertext; its claims are read
  from the code.

## Source

`tests/auth_test.rs`, `tests/common/mod.rs` (`login`) (`yui`, MIT, at
`f1f521f`); the lab run's `target/suites/s2.log`.
