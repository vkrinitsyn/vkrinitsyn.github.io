# 09-the-file-read-strictly - an `--sso` file, three wrong ones, and exit 7 for each

**Class: Verified** - the three `ok:` lines below are suite S10's harness
in the lab run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:53 UTC),
read in `target/suites/s10.log` under the `yui` tree on lab3. The tree run
was `8a808fd` with uncommitted changes, committed as `263e232`; the
published 0.4.1 (`f1f521f`) differs from it only in a workflow file. The
sample is `sso.sample.toml` and the harness `tests/suites/s10.sh`, both at
`f1f521f`. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s10` on a docker
host.

**Chapter:** 5.09, *Sign-in through `signon`*
**Supports:** the sections *The file is the whole policy, so it is read
first and strictly* and *A rule names an address or a role; the first one
decides*.

## What it shows

The repository's sample, with its comments cut (the file explains each key
in its own comments):

```toml
base_url = "https://yui.example.com:8000"

[security]
default_group = "none"
allow_password = false

[[map]]
user = "alice@example.com"
as = "root"

[[map]]
group = "platform"
as = "admin"
clusters = "all"

[[map]]
group = "dba"
as = "oper"
clusters = ["11111111-1111-4111-8111-111111111111"]

[[map]]
user = "bob@example.com"
as = "guest"
```

Read in order, for an account: `alice@example.com` is Root whatever roles
she holds; anyone else with the `signon` role `platform` is Admin of every
cluster; anyone else with `dba` is Oper of the one cluster named;
`bob@example.com` is a Guest; anyone else is refused, because
`default_group` is `none`.

S10's harness starts `yui` three times with a wrong file and wants exit 7
and a word of the error in the output. The three files, whole:

```toml
base_url = "https://sso:8443"
colour = "red"
```

```toml
base_url = "https://sso:8443"
[[map]]
user = "a@example.com"
as = "superuser"
```

```toml
base_url = "https://sso:8443"
[[map]]
group = "dba"
as = "oper"
clusters = ["not-an-id"]
```

The file the suite's tests then run under:

```toml
base_url = "https://sso:8443"
product = "yui suite"

[security]
default_group = "guest"
allowed_domains = ["example.com"]

[[map]]
group = "dba"
as = "oper"
clusters = "all"
```

`sso` is the fixture's container name; `default_group = "guest"` is
accepted only because `allowed_domains` is set.

## The run

```
== 23:53:14 [s10] ok: a wrong sso file (unknown key) stops the start: exit 7, "unknown field"
== 23:53:16 [s10] ok: a wrong sso file (no yui group) stops the start: exit 7, "superuser"
== 23:53:17 [s10] ok: a wrong sso file (not a cluster id) stops the start: exit 7, "not-an-id"
```

## What to look for

- **Before anything else.** Each bad start has a valid key file and a
  database; it stops at the file, which is read first.
- **The error names the thing.** The harness checks for `unknown field`,
  `superuser` and `not-an-id` in the output, so a refusal points at what to
  fix.
- **Nothing widens by default.** `none` refuses; `guest` needs a domain
  list; a scoped group needs its clusters.

## What it cannot show

- **The other refusals.** A rule with both or neither of `user` and
  `group`, a name in two rules, a scoped group with no `clusters` and
  `allow_password` without mail are refused by the parser and covered by its
  unit tests in `src/ytc/sso.rs`; no run of those was read.
- **A sign-in.** No provider signs anyone in under this fixture.

## Source

`sso.sample.toml`, `tests/suites/s10.sh`, `src/ytc/sso.rs` (`SsoConfig::parse`,
`group_of`) - `yui`, MIT, at `f1f521f`; the lab run's
`target/suites/s10.log`.
