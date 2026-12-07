---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "09"
order: 509
title: "Sign-in through `signon`"
permalink: /cap/5/09-sign-in-through-signon/
---

# 09. Sign-in through `signon`

> `yui` has two ways to know who is asking: its own users, kept in its
> encrypted row, or `signon`, the account service built into the same binary
> and switched on by one flag. This chapter is about the second. It covers
> what `--sso` switches off, the file that is the whole access policy and why
> it is read so strictly, how an account becomes one of `yui`'s five groups,
> where the accounts live, how each request is checked again, what stands in
> for a bound token, and what the browser is told. The reader should finish
> able to write the file for a real deployment, predict which group any
> account gets, and say which refusals come from `signon` and which from
> `yui`.

## Two ways in

Without `--sso`, `yui` signs people in itself. Its users are a map in its
encrypted configuration row from a login to a password hash and a group; the
hash is Argon2id, and a login of an unknown name costs the same as a wrong
password. A session is a signed token in an encrypted cookie, valid for an
hour, and every request re-reads the user's group from the row, so a deleted
or demoted user is affected at once. The first Root is made with the setup
token of chapter 03. That is an access gate for a handful of operators.
**Shipped**; **tested** by S1, S2 and S3.

With `--sso=<file>`, the accounts, their passwords if any, their sessions and
the identity providers are `signon`'s, and the file decides which `yui` group
each account gets. **Shipped**; `signon` 1.2 is a dependency of `yui` 0.4.1,
built with the features for OAuth providers and mail, and the flag is off by
default.

## What the flag switches off

With `--sso`, `yui`'s own login is not used anywhere:

- `yui`'s session cookie is not read; the caller is `signon`'s session.
- The routes that make, change or sign in one of `yui`'s own users - login,
  first Root, register, user update, password change - answer 409.
- `/auth/check` always answers "do login", never "do register".
- There is no first run: no 417 from the guards, no setup token, and a
  `setup-token` file an earlier start left beside the key is emptied.
- `GET /auth/mode` answers `{"sso": true, ...}`, which is how the page knows
  to show `signon`'s sign-in.

**Tested**: S10 `a1_the_mode_is_sso`,
`a2_there_is_no_first_run_and_check_says_login`,
`b1_yuis_own_accounts_are_off`.

*Example: `ex/p5/09-a-yui-under-sso/`.*

## The file is the whole policy, so it is read first and strictly

`sso.sample.toml` in the repository is a commented example. Its shape:

```toml
base_url = "https://yui.example.com:8000"

[security]
default_group = "none"      # an account no rule names is refused
allow_password = false      # sign-in by the providers only

[[map]]
user = "alice@example.com"  # an account, by its address
as = "root"

[[map]]
group = "platform"          # every account with this role in signon
as = "admin"
clusters = "all"

[[map]]
group = "dba"
as = "oper"
clusters = ["11111111-1111-4111-8111-111111111111"]
```

The file is read as the first thing `yui` does, before a key is read or a
database opened. A file that cannot be read, a key the format does not know, a
value of the wrong kind, a group that is no `yui` group, a cluster that is no
id, a rule with both or neither of `user` and `group`, a name in two rules -
each stops the start with exit 7 and a message naming the place, such as
`map 2: ...`. Only one spelling of the flag is taken, `--sso=<file>` as one
argument; `--sso file`, `-sso=file`, `--SSO=file` and the like are errors,
because a start that silently came up on `yui`'s own login would change who
may sign in without saying so. **Tested**: S10's harness starts `yui` with an
unknown key, with no `yui` group in a rule, and with a cluster that is not an
id, and sees exit 7 and the place each time.

The strictness is the design. Nothing in the file has a default that widens
access: the default group is `none`, a scoped group must say its clusters,
and an unknown key is an error rather than ignored.

*Example: `ex/p5/09-the-file-read-strictly/`.*

## A rule names an address or a role; the first one decides

Each `[[map]]` names an account one of two ways - `user`, the account's
address, compared in lower case, or `group`, a role the account holds in
`signon` - and gives it a `yui` group with `as`. For an account, the rules are
read in order and the first that names it decides, so the stronger rules go
first. An account no rule names gets `default_group`: `none`, which refuses
it, or `guest`. **Shipped**; unit-tested in `src/ytc/sso.rs`.

A role in `signon` is given by hand, with `signon::grant_role` or in its
`roles` and `user_roles` tables. `signon` does not read an identity provider's
own groups yet, so a directory group does not become a role by itself. The
roles `yui` tells `signon` about are exactly the group names its rules use.
**Shipped** as documented in the README.

## Five groups, three of them scoped

`yui`'s groups are ordered, and a route asks for the least it needs:

| group | may, in `yui` 0.4.1 |
|---|---|
| Root | everything; makes users and sets their groups; makes and deletes a cluster |
| Admin | of its clusters: change the cluster and its nodes, accept a host key, provision, install, run commands and SQL, write table settings and triggers, pause, resume, purge |
| Oper | of its clusters: run a job that writes, confirm a diff's primary |
| User | of its clusters: read everything, run a job of plain `SELECT`s, start a diff |
| Guest | sign in; read no cluster |

An Admin passes every check an Oper or a User would; Root passes all. Admin,
Oper and User carry a list of clusters, and `yui`'s own rule reads an empty
list as every cluster. That is why the file refuses an `admin`, `oper` or
`user` rule that leaves `clusters` out or gives an empty list: a rule that
said nothing would be the widest rule there is. `clusters = "all"` is the way
to say every cluster on purpose. `root` and `guest` take no `clusters`.
**Tested**: S3 for the groups' reach - a Guest reads no cluster data, an
Admin reaches its own clusters only, an Oper and a User read and do not
change, an empty list is every cluster, only Root deletes a cluster - and S10
for the file's refusals.

A file with no rule that makes anyone Root starts, with a warning: nobody can
then change the clusters' set-up through `yui`.

<figure>
<img src="/cap/img/p5-09-account-to-group.svg" alt="a signon account passing the allowed-domains check, the sample file's four rules read in order, the default group, and the five yui groups with their cluster scopes">
<figcaption><b>Figure 5.09.1.</b>
How an account becomes a group: the domain check, the rules of
`sso.sample.toml` in file order, the default, and the five groups with the
scope each carries. Each refusal is marked where it happens.
</figcaption>
</figure>

## The security settings

| setting | effect |
|---|---|
| `allowed_domains` | only addresses of these domains get a group at all, whatever rule names them |
| `default_group = "guest"` | an account no rule names reads as a Guest; refused at start unless `allowed_domains` is set, because otherwise anyone any provider signs in would be let in |
| `allowed_origins` | where a request that changes something may come from; each an origin only, `https://host[:port]`; default the `base_url` |
| `allow_password` | an account may have a password of its own; refused at start without a mail relay, because a new password is confirmed by mail |
| `session_hours` | 1 to 8760; an unused session ends after it |

An account with no address at all is named by no rule and no domain, and is
refused. **Shipped**; the refusals at start are unit-tested.

The domain list matters because the rules key on addresses, and an address is
only as good as the provider that vouches for it. A provider that does not
vouch for an address finishes its sign-in with a code mailed to it, which is
the second reason a mail relay matters.

## Where the accounts live

At start, `signon`'s tables - thirteen of them, by the README - are made in
`yui`'s own database, schema `public`, and its routes are mounted at
`/api/account`, with its own origin rule and body limit. Its hourly
housekeeping runs in the same process. **Shipped**.

Those tables are this `yui`'s own. `signon` sites share code, not data: give
`yui` a database no other `signon` site writes, because an account, a role or
a session written there by another site counts here too. **Shipped** as the
README's instruction.

The providers are the ones `yui`'s environment names: `OAUTH_GITHUB_CLIENT_ID`
and its secret, and likewise for Google, Microsoft, LinkedIn, Apple, Amazon
and Facebook. A provider with no credentials has no button. A provider's way
back is `<base_url>/api/account/oauth/<provider>/callback`. Without a mail
relay (`EMAIL_HOST` or `EMAIL_PROVIDER`), mail goes to the log only, so a
sign-in that needs a mailed code cannot finish.

`signon`'s data key - which keeps a mailed code as a keyed hash rather than
in clear, and the provider sign-in's verifier nowhere - is derived from
`yui`'s key file by HKDF for that purpose alone. `--sso` does not start
without it. **Shipped** (release notes 0.4.0).

## Every request asks `signon` again

For every request to a guarded route, `yui` reads the caller's `signon`
session from the database and computes the group from the file's rules
afresh. Nothing about the caller is cached in a token: a suspended account or
an ended session is out on its next request. No session is 401; a session
whose account no rule gives a group is 403, with the reason - no allowed
domain, no rule, no address. **Shipped**; **tested** in part by S10
`d1_a_guarded_route_needs_signons_session`.

The cost is a database read per request. No source measures it.

## A cookie, and an origin guard in place of a proof

`yui`'s own sessions can be bound to a key the browser holds, and each request
then carries a proof (chapter 10). With `--sso` that path is not reached:
the caller is `signon`'s session cookie, and `signon`'s account routes take
no proof either.

What stands in for it is an origin guard around every route of `yui` while
`--sso` is on. A request that is not `GET`, `HEAD` or `OPTIONS`, and carries
an `Origin` header, must name an allowed origin - every `Origin` header it
carries, each readable - or it is answered 403. A request with no `Origin`
goes on: that is a tool, or the site's own navigation. `signon`'s session
cookie is `SameSite=Lax`, so a browser does not send it with another site's
`POST` in the first place; the guard refuses one that came anyway.
**Tested**: S10 `e1_a_write_from_another_origin_is_refused`.

*Example: `ex/p5/09-a-yui-under-sso/`.*

<figure>
<img src="/cap/img/p5-09-request-under-sso.svg" alt="four numbered checks a request meets under --sso - origin guard, signon's cookie, the session and group read again, the route's expect - each with the refusal it can give">
<figcaption><b>Figure 5.09.2.</b>
A request to a guarded route with `--sso` on: the four checks in the order
it meets them, the answer each gives when it refuses, and which of them a
suite has exercised.
</figcaption>
</figure>

## What the browser is told

The page learns three things from `GET /auth/mode`: whether `--sso` is on,
where the account routes are, and whether a password is allowed. From
`GET /auth` it learns one string, the caller's group, such as `Root` or
`Oper([<id>])`. It never sees the rules, other accounts or a list of
permissions. It accepts an account root only if it is a path of this site,
and follows a provider's sign-in address only under that root. A 403 is shown
as "no access" for this account rather than as a sign-out. **Shipped**:
`web/src/api.ts`, `web/src/stores/session.ts`.

`signon`'s pages are the application's: confirm (a provider's way back, and
the mailed code), register, verify, forgot and reset, at `/v/sso/...`.
**Tested**: S10 `f1_the_sso_pages_render`; and S10 `c1`, `c2` that
`signon`'s routes are there and the password routes answer 404 unless the
file allows them.

## The service keeps the flag

A start with `--sso` that writes `yui`'s systemd unit writes the flag into
it, with the file's whole path, so the service does not come back on `yui`'s
own login (chapter 03). The unit `ytctl --ui` writes has no `--sso`; turning
it on is an operator's change to that unit.

## Where the argument fails

**Roles are granted by hand.** `signon` does not read a directory's groups, so
every `group` rule depends on someone granting the role in `signon`.

**The policy is read at start.** A change to the file is a restart.

**No full sign-in is tested.** S10 runs `yui` with `--sso` and checks the
mode, the refusals, the routes, the origin guard and the pages, but no
provider signs anyone in: the fixture has none. The planned group-3 suite
would sign five people in through an identity server and `signon`; it is not
written. `yui`'s own in-process test of a whole session - a role granted, a
group given, a suspension - skips unless a test database is named, and no run
of it is on record.

**A Root rule is optional.** A file without one starts and leaves nobody able
to change the set-up.

**No second factor in `yui`.** Whatever the provider enforces is what the
console gets.

**The per-request read is unmeasured.**

## What follows

Chapter 10 is the other session - `yui`'s own - and the proof it carries.
Chapter 12 is what a level from `signon` would do inside a form, which this
build of `signon` does not yet include.

## Examples

Both are **verified**: suite S10 as the lab run logged it, its harness's
bad starts and its tests, with the files read from the published source.
`ex/README.md` defines the classes.

- `ex/p5/09-the-file-read-strictly/` - the repository's sample file read
  rule by rule, the three wrong files the harness starts `yui` with and the
  exit 7 and word of the error each gave, and the file the suite then runs
  under. It marks that the parser's other refusals are unit-tested only and
  that no one signs in.
- `ex/p5/09-a-yui-under-sso/` - every request S10 makes of a `yui` under
  `--sso` and what it answered: the mode, no first run, `yui`'s own account
  routes at 409, `signon`'s routes mounted and its password routes off, 401
  without a session, the origin guard on a write and not on a read, and the
  pages rendered. It marks that the fixture has no identity provider, so no
  group is ever reached.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `README.md` §Sign-in through signon; `sso.sample.toml`.
- `src/ytc/sso.rs` - the module doc, `yui_group`, `SsoConfig::parse` (the
  refusals), `group_of`, `names_a_root`, `origin_allowed`, `account_config`,
  `mail_configured`, `start`, `Sso::caller`, `Sso::router`, `origin_guard`,
  `from_args`, and its tests.
- `src/ytc/auth.rs` - `authenticate`, `OwnAccounts`, `first_run_check`,
  `check_new`, `mode`, `hash_password`, `TOKEN_LIFE_SECS`, `current_group`;
  `src/ytc/mod.rs` - `app_with`, `launch`.
- `src/ytc/config.rs` - `UserClusterGroup`, `expect`, `check_acc`,
  `may_read`, `SIGNON_DATA`, `purpose_key`.
- `Cargo.toml` (`signon` 1.2 and its features); `release-notes/0.4.0.md`.
- `web/src/api.ts` (`isAccountRoot`, `mode`), `web/src/stores/session.ts`,
  `web/src/router.ts` (the `/sso/...` pages), `web/src/views/LoginView.vue`,
  `SsoConfirmView.vue`, `SsoAccountView.vue`.
- `tests/SUITES.md` - S1, S2, S3, S10, S17; the lab run (`s1.log`, `s2.log`,
  `s3.log`, `s10.log`).

External: OAuth 2.0 (RFC 6749) and PKCE (RFC 7636), for the provider sign-in
`signon` performs.

<!-- nav -->
*[&larr; 5.08 The no-code plan](08-the-no-code-plan.md) &middot; [up: Part 5](00-part.md) &middot; [5.10 JWT against DPoP &rarr;](10-jwt-against-dpop.md)*
<!-- /nav -->
