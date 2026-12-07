---
published: false
---

# 5.09 Sign-in through `signon` - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| Own users: map in the encrypted row, login to hash and group; Argon2id; unknown login costs as a wrong password | **shipped** - `config.rs` `InstanceConfig.users`; `auth.rs` `hash_password`, `[review L8]` |
| Session a signed token in an encrypted cookie, one hour; group re-read per request | **shipped** - `auth.rs` `TOKEN_LIFE_SECS`, `session_cookie`, `current_group`, `authenticate` |
| Own-login behaviour | **tested** - S1 (14 tests), S2 (15), S3 (8), lab run |
| `signon` 1.2 dependency with OAuth and mail features; `--sso` off by default | **shipped** - `Cargo.toml` line 29 (`oauth`, `cloudflare-email`, `jwt-aws-lc`) |
| With `--sso`: own cookie not read; own-account routes 409 (create, first Root, login, password, user update, register); check always "do login"; no first run, no token, file emptied; mode says sso | **shipped** - `auth.rs` `authenticate`, `OwnAccounts` on `create`, `new_root`, `login`, `update_pwd`, `update_user`, `register_new`; `check_new`; `first_run_check`; `sync_setup_token`; `mode` |
| The above | **tested** - S10 `a1_the_mode_is_sso`, `a2_there_is_no_first_run_and_check_says_login`, `b1_yuis_own_accounts_are_off` |
| The sample file's content | **shipped** - `sso.sample.toml`, `README.md` |
| Read first; refusals exit 7 with the place; only `--sso=<file>` | **shipped** - `main.rs` (first in `main`, `exit(7)`), `sso.rs` `from_args`, `SsoConfig::parse` |
| Three wrong files stop the start with exit 7 and the place | **tested** - S10 harness, `s10.log` (unknown field, superuser, not-an-id) |
| Rules: `user` (lower case) or `group`; first decides; default `none` or `guest` | **shipped** - `sso.rs` `group_of`, `parse`; unit tests (not in a read run) |
| Roles given by hand; `signon` does not read providers' groups; `yui` tells `signon` only its rules' group names | **shipped** - `README.md` §Sign-in through signon; `account_config` (`c.roles = self.groups()`, `default_roles` empty) |
| The group table (what each may do) | **shipped** - `config.rs` `UserClusterGroup::expect` and the `expect(...)` calls per handler in `node_api.rs`, `node_exec_api.rs`, `tabl.rs`, `job.rs`, `diff.rs`, `purge_api.rs`, `auth.rs` |
| Guest reads no cluster | **tested** - S3 `b1_a_guest_reads_no_cluster_data`, S9 `d1_a_guest_sees_no_cluster` (the enum's doc comment "readonly access to stat web ui" is out of date against the guards) |
| Admin own clusters only; Oper and User read, do not change; empty list every cluster; Root deletes a cluster | **tested** - S3 `b2`, `b3`, `b4`, `c1` |
| Scoped groups must state clusters; `"all"`; root/guest take none | **shipped** - `sso.rs` `yui_group`; refusals unit-tested |
| No Root rule: starts with a warning | **shipped** - `names_a_root`, `mod.rs` `launch` (`sso-no-root`) |
| Security settings table and their start refusals; no-address account refused | **shipped** - `sso.rs` `parse` (default_group, allowed_domains, session_hours), `start` (`allow_password` needs a relay), `caller` |
| `signon`'s tables (13 by the README) in `yui`'s database, schema `public`; routes at `/api/account` with own origin rule and body limit; housekeeping | **shipped** - `sso.rs` `start` (`signon::migrate`, `spawn_housekeeping`), `ACCOUNT_ROOT`; `mod.rs` `app_with`; the count from `README.md` (not counted here) |
| Do not share the database with another `signon` site | **shipped** as documentation - `README.md` |
| Providers from the environment; callback path; no relay: mail to the log | **shipped** - `README.md`; `sso.rs` `mail_configured`, `start` |
| `signon`'s data key from `yui.key` by HKDF (`yui-signon-data/1`); `--sso` refuses without it | **shipped** - `config.rs` `SIGNON_DATA`, `purpose_key`; `sso.rs` `start`; `release-notes/0.4.0.md` |
| Session read from the database per request; group recomputed; 401/403 with reasons | **shipped** - `Sso::caller`; **tested** - S10 `d1_a_guarded_route_needs_signons_session` |
| No measurement of the per-request read | **open** - absence |
| With `--sso` no DPoP: the caller is `signon`'s cookie; account routes take no proof | **shipped** - `auth.rs` `authenticate` (returns before the DPoP branch); `web/src/api.ts` `account` ("no DPoP there") |
| Origin guard: non-GET/HEAD/OPTIONS with any unreadable or disallowed Origin is 403; no Origin passes | **shipped** - `sso.rs` `origin_guard`; **tested** - S10 `e1_a_write_from_another_origin_is_refused` |
| `signon`'s cookie is `SameSite=Lax` | **shipped** as stated in `sso.rs` `origin_guard` doc; `signon` itself not read (out of scope) |
| What the page learns: mode, group string; root a path of this site; provider address under it; 403 as no access | **shipped** - `auth.rs` `mode`, `check_token`; `web/src/api.ts` `isAccountRoot`, `accountRootInUse`; `web/src/stores/session.ts` (`noAccess`, `notAllowed`) |
| SSO pages render; `signon`'s routes there; password routes 404 unless allowed | **tested** - S10 `f1_the_sso_pages_render`, `c1_signons_routes_are_there`, `c2_the_password_routes_are_off_unless_the_file_allows_them` |
| The unit written at an `--sso` start carries the flag; `ytctl --ui`'s does not | **shipped** - `main.rs` `unit_text` and test; `README.md` §Run as a service (no `--sso` in the unit shown) |
| No provider sign-in in any suite; group 3 not written; the in-process session test skips without a database | **not built** - `tests/SUITES.md` S17; `sso.rs` test doc ("with none reachable this says so and checks nothing") |
| No second factor in `yui` | **derived** - no such code in `src/` |

## Notes for the editor

- Outline corrections: section 1's "SHA3-512 under one constant salt with no
  KDF" is out of date - passwords are Argon2id, an old SHA3 hash is upgraded
  at the next login (`auth.rs` `[review L8]`); stated as current only. The
  chapter's group table is new (the outline listed the enum's doc comments,
  which disagree with the guards for Guest).
- Dropped as `signon` internals: the nOAuth discussion in `signon/DESIGN.md`
  (section 8 kept at the level of `yui`'s guard), `signon`'s smoke suite,
  `secrets.md` findings (R4).
- Open items: no measurement of the per-request read; no recorded full
  provider sign-in; whether the `Guest` doc comment or the guard is intended.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/09-the-file-read-strictly/` - the sample, three bad files, the suite's file | **Verified** example; **tested** - lab run, `target/suites/s10.log` (the three harness `ok:` lines); `sso.sample.toml`, `tests/suites/s10.sh` at `f1f521f` |
| `ex/p5/09-a-yui-under-sso/` - S10's requests and answers | **Verified** example; **tested** - lab run, `s10.log` (8 passed) |
| Figure 5.09.1 `img/p5-09-account-to-group.svg` | **shipped** - `src/ytc/sso.rs` `group_of`, `SsoConfig::parse`; the refusals at start **tested** (S10 harness, in part); the mapping of a signed-in account has no run |
| Figure 5.09.2 `img/p5-09-request-under-sso.svg` | **tested** - S10 `d1` (401), `e1` (origin guard); step 3 **shipped**, no signed-in caller in any suite |

Open (steps 3 and 4):

- None new; the chapter already says no full sign-in is tested.
