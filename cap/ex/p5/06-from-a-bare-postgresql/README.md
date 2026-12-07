# 06-from-a-bare-postgresql - the three setup routes a wizard would call

**Class: Verified** - the test lines below are suites S5 (2026-12-06 23:51
to 23:52 UTC) and S11 (23:53 to 23:58 UTC) in the lab run of `yui`'s
suites, read in `target/suites/s5.log` and `s11.log` under the `yui` tree
on lab3. The tree run was `8a808fd` with uncommitted changes, committed as
`263e232`; the published 0.4.1 (`f1f521f`) differs from it only in a
workflow file. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s5 s11` on a docker
host.

**Chapter:** 5.06, *Basic configuration requirements*
**Supports:** the section *Getting a bare PostgreSQL to that state* - the
URL test, the user made, the extension made, and the setup token or Root
in front of them.

## What it shows

The three routes, with the bodies the tests send (secrets as
placeholders):

```
POST /c/test/url         {"url": "postgresql://<user>:<password>@<host>:5432/app"}
POST /c/setup/pg-user    {"admin_url": "postgresql://<admin>:<password>@n2:5432/app",
                          "new_user": "<name>", "new_pwd": "it's-a-pwd"}
POST /c/setup/ext?schema=<schema>
```

What `pg-user` runs with the admin URL, the name checked to be ASCII
letters, digits and underscores and the password an escape-string literal
(a backslash and a quote each escaped with a backslash):

```sql
CREATE USER <name> WITH PASSWORD E'<password, escaped>' SUPERUSER
```

and `ext`, on `yui`'s own database, the schema checked the same way as the
name:

```sql
CREATE EXTENSION IF NOT EXISTS yt_cluster SCHEMA <schema>
```

What the tests assert:

| test | what |
|---|---|
| S5 `a1` | a good URL connects and says the server's version |
| S5 `a2` | a wrong password does not connect, and the answer does not contain it |
| S5 `a3`, `a4` | an unknown host or database, and a string that is no URL, do not connect |
| S5 `c1` | before any user, the setup token is needed |
| S5 `b1`, `b2` | once a user exists, Root only; the token no longer stands in |
| S11 `d1` | a user made with a password holding a quote connects with it; a name `x; DROP` is refused; a wrong admin URL is refused |
| S11 `d3` | the extension made on `yui`'s database |

## The run

```
running 9 tests
test a1_a_good_url_connects_and_says_the_version ... ok
test a2_a_wrong_password_does_not_connect_nor_echo_it ... ok
test a3_an_unknown_host_or_database_does_not_connect ... ok
test a4_not_a_url_does_not_connect ... ok
test b1_root_only_once_a_user_exists ... ok
test b2_the_token_does_not_stand_in_for_root_once_a_user_exists ... ok
test c1_before_any_user_the_setup_token_is_needed ... ok
test d1_a_nodes_fields_are_tested_by_an_admin_of_its_cluster ... ok
test d2_a_body_of_another_node_id_is_refused ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.43s
```

```
running 9 tests
[...]
test d1_setup_pg_user_makes_a_user_that_connects ... ok
test d2_setup_pg_ext_refuses_store_node_and_a_non_admin ... ok
test d3_setup_ext_on_yuis_database ... ok
[...]
test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 256.48s
```

S5 first, S11 second, trimmed to the tests this example reads.

## What to look for

- **A superuser, by design.** The user route makes a `SUPERUSER` and
  nothing narrower; that is the privilege the chapter's last sections are
  about.
- **No wizard page.** These routes have no page in 0.4.1: the browser's
  first-run page is Register. They are reached by a script, or by the
  suites.

## What it cannot show

- **A role narrower than superuser.** No test tries `yui` on one, so what
  would break is not shown.

## Source

`tests/pg_url_test.rs`, `tests/node_onboarding_test.rs`;
`src/ytc/node_setup_api.rs` for the statements (`yui`, MIT, at `f1f521f`);
the lab run's `target/suites/s5.log` and `s11.log`.
