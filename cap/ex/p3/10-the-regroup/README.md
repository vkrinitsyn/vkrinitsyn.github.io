# 10-the-regroup - three people change groups at the provider, and the old tokens

**Class: Illustrative** - no run of this environment is recorded anywhere, so
no output is shown. It is the public suite for the leveled access path in
`yt-cluster-lite/tests` (PolyForm Noncommercial), run by hand and not by the
nightly; chapter 19 sets out that no run of it is committed. What follows is
described from its committed files - the rules, the sign-in script and the
regroup script - and what the scripts expect is **asserted** here: it is what
they check for, not a result read.
**Requires:** to run: the suite's own list - `cargo`, `curl`, `python3`, `ssh`
to a docker host, a `ytproxy` checkout beside the test repository - and its
`run_all.sh`, which builds, brings up PostgreSQL, etcd, FerrisKey, the host
program and `ytproxy` twice, runs every check and takes it all down. The
regroup script needs the sign-in script's tokens.

**Chapter:** 3.10, *Mapping roles to attributes*
**Supports:** the sections *A ceiling caps actions, not levels; no rule means
no subject* - a person in no group refused a token, and one who loses every
group refused at the next sign-in; *A level asked lives in the session, never
in the shared ids* - the asked top and both refusals end to end; *Groups
change at the provider: three changes, two modes, the old token refused*; and
*Three consumers, three staleness windows* - the proxy's re-read before the
old token is refused.

## What it shows

The rules, from the suite's `signon.json`, read a group's path at the
provider: `/dept/<d>` by a regular expression into the ABAC group `dept-<d>`
and the staff's PostgreSQL role; `/reviewers` by name into the group
`reviewers` and the same role; `/clearance/<n>` and `/review/<n>`, each by a
regular expression with the number captured, into the named levels `sal` and
`review`.

The host program signs a person in with an `id_token` from FerrisKey, maps
the claims with the crate's remap and answers the token. The sign-in script
checks, before any change:

| check | expected |
|---|---|
| erin, signed in at the provider and in no group | refused: no subject |
| bob asks a token for the security level 1, then a review level of 1 | a token whose top is what he asked |
| alice asks above her own level | refused |
| frank asks a level of a name he holds none of | refused |

The regroup script then changes groups through the provider's admin API, one
person at a time:

| change at the provider | expected at the next sign-in | then, in both of `ytproxy`'s modes |
|---|---|---|
| alice moved from `/clearance/2` to `/clearance/3` | sales, `sal` 3, `review` 1 | before signing in again, her token reaches the project at her old level only; the new one reaches the project above it too; the token from before is refused |
| dave removed from `/dept/hr` | sales alone, `sal` 1 | HR's tasks are not in what he reads; nor through the token from before, which is refused |
| carol removed from every group | refused: no subject | her token from before is refused |

Before each check of an old token the script waits five seconds, against the
proxies' configured re-read of `signon`'s tables every two seconds, and a
statement under an old token is expected to be refused with nothing read.

## What to look for

- **The provider is not `signon`.** alice's first check is made after the
  change at the provider and before her next sign-in, and expects the old
  access.
- **No list of tokens.** The old tokens are not revoked by anything the
  script does to them: each is refused because the person's subject moved
  on.
- **The window is the proxy's.** The wait is sized to the proxies' re-read,
  not to the token's life.

## What it cannot show

- **A result.** No run is recorded, so nothing here says the checks passed.
  What the environment verifies, and on what evidence, is chapter 19's.
- **SCIM or SAML.** Every change here reaches `signon` through an OIDC
  sign-in; no provisioning change and no SAML assertion is driven.
- **The crate's decisions.** The suite builds the published `signon` 1.1 and
  drives it from outside; the crate's own tests are
  `ex/p3/10-the-crates-mapping-tests/`, and the same sequence with the
  model's own names is section 3 of `ex/p3/10-two-mappings/`.

## Source

`yt-cluster-lite/tests/labac/README.md` (PolyForm Noncommercial), sections *The
fixture* and *What the checks show*; the suite's `signon.json`,
`40_login.sh`, `60_regroup.sh` and the proxies' configuration written by
`30_setup.sh`.
