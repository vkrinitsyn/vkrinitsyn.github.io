---
published: false
---

# 3.19 Verified - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Runs read for this chapter (`yt-cluster-lite/tests/nightly/results.yaml` and
`nightly/logs/<run>/`): `20261130-040041` (2026-11-30, every suite green,
gate passed, 1.21.9 published); `20261204-050027` (2026-12-04 05:00 UTC,
forced, `deps` and `topology-1` read); `20261204-080407` (2026-12-04 08:04
UTC, rerun, `topology-3` and `hier` read, its deb's file list and SBOMs read).
No run of `yt-cluster-lite/tests/labac/` exists in `results.yaml`, `coverage.yaml`,
`nightly.sh`, the test repository's README or any committed file found, so
no labac row is **tested**; those rows are tagged **asserted** (the scripts'
own assertions, read from their text). `yt-cluster/ytserv/skv-secrets.md`
was not opened (file name rule), so the 2026-10-13 store record is carried
from `15_status.md`, not re-read. No GitHub workflow run was read.

| Claim | Status |
|---|---|
| A check is **tested** here only where a run result was read, named with its date | **derived** - this chapter's rule, from the brief and `cap/PLAN.md` R2 |
| `topology-3` 473 passed, 0 failed, run of 2026-12-04 08:04 UTC on 1.21.11 | **tested** - `nightly/results.yaml` run `20261204-080407`; `logs/20261204-080407/topology-3.log` last lines |
| The same 473 in the run of 2026-11-30 that published 1.21.9 | **tested** - `results.yaml` run `20261130-040041` (`topology-3` 473/0, `published` 1.21.9) |
| `topology-3` holds the join test, privilege test, session-lock script and column-encryption job script | **shipped** - `yt-cluster-lite/tests/topology/run_a.sh` `PART_3` |
| Per-script: join test 41, privilege test 6, session-lock 20, column-encryption job 9, none failed | **tested** - `logs/20261204-080407/topology-3.log`: `98_skv_join.sh` 41/0, `34b_doors.sh` 6/0, `34c_session_lock.sh` 20/0, `34d_colenc.sh` 9/0 |
| The alert script passed 16 checks in the run of 2026-12-04 05:00 | **tested** - `logs/20261204-050027/topology-1.log` `85_alert.sh` 16/0; `topology-1` 308/0 in `results.yaml`; `PART_1` in `run_a.sh` |
| The hierarchy's link TLS script passed 15 checks in the run of 08:04; `hier` 111 | **tested** - `logs/20261204-080407/hier.log` `80_skv_link_tls.sh` 15/0, `hier: 111 passed, 0 failed` |
| None of the 2026-12-04 runs published: other suites failed | **tested** - `results.yaml` runs `20261204-050027`, `20261204-080407` (`result: fail`, `published: null`, `topology-2` failed) |
| The run of 2026-11-30 passed every suite, the gate, and published 1.21.9 | **tested** - `results.yaml` run `20261130-040041` steps and `published` |
| `34_skv_store.sh`, the mutual-TLS, function-secret and bridge scripts are not in the nightly's groups | **shipped** - `topology/run_a.sh` `PART_1` to `PART_4` (none lists `34_skv_store.sh`, `35_skv_mtls.sh`, `36_skv_rppd.sh`, `36b_skv_bridge.sh`) |
| The store's record: green on a four-node fixture on 2026-10-13 | **derived** - carried from `15_status.md` (its source `yt-cluster/ytserv/skv-secrets.md` §Built, Tests: 63/0 and 32/0), not re-read here; chapters 02 to 05 |
| The run of 05:00 was forced and tested every watched project | **tested** - `results.yaml` run `20261204-050027` (`changed: ["force"]`); `nightly/nightly.sh` `s_deps` (a forced run tests every one of `DEPS_REPOS`) |
| `signon` 87, `ytproxy` 483 and 1, `etcds` 198 and 1, Schema Guard's crate 208, `sge` 150 and 10, all passed | **tested** - `logs/20261204-050027/deps.log` `test result` lines per project |
| Library and binary tests, default features; integration tests not included | **shipped** - `nightly.sh` `s_deps` comment (`--lib --bins`, "no integration test") and `deps.log` headers (`cargo test --workspace --lib --bins`) |
| `signon` 1.1.0: 197 tests with every feature | **shipped** - `signon/release-notes/1.1.0.md` §Tested |
| `ytproxy` 0.2.0: 492 unit tests with `labac` | **shipped** - `ytproxy/release-notes/0.2.0.md` §Tested |
| Schema Guard 2.5.0: 219 tests, 15 on a real PostgreSQL, 9 on RLS policies | **shipped** - `schema_guard/release-notes/2.5.0.md` §Tested |
| The leveled-access suite runs seven scripts in order | **shipped** - `yt-cluster-lite/tests/labac/run_all.sh` |
| It is absent from the nightly's suite list, results file and coverage file; no run committed | **derived** - `grep -c labac` = 0 in `nightly/nightly.sh`, `results.yaml`, `coverage.yaml`, `coverage.md`, `yt-cluster-lite/tests/README.md`; no labac log name in `nightly/logs/` |
| Six containers: PostgreSQL with four databases, FerrisKey, etcd, the host, ytproxy twice | **shipped** - `labac/env.sh` header; `labac/README.md` table; `labac/10_up.sh` per README |
| Tested with FerrisKey 0.10.0 | **asserted** - `labac/README.md` §Notes |
| Each proxy enforcing, re-reading signon every 2 s, checking the token with the host's signing key | **shipped** - `labac/30_setup.sh` generated config (`enforce = true`, `refresh_sec = 2`, `token_key_file`) |
| Keys made per run and gone with it | **shipped** - `labac/30_setup.sh` "this run's keys"; `README.md` §Notes last bullet |
| The host program's four steps | **shipped** - `labac/host/src/main.rs` module comment |
| Four setup commands so the scripts hold no SQL of signon's own | **shipped** - `main.rs` module comment (the key command described as "prepares the row-level security database") |
| Built on signon 1.1 and Schema Guard's crate 2.5 from crates.io | **shipped** - `labac/README.md` §Run it |
| The host refuses an address the provider has not verified | **shipped** - `main.rs` `login`; chapter 08 (`08_status.md`) |
| Expectations worked out by hand from the committed files | **shipped** - `labac/50_queries.sh` header; `labac/data.sql` header |
| Four rules, the entries (4, 4, 5, 1 on `*`) | **shipped** - `labac/signon.json`; `README.md` §The fixture |
| Four shapes of declaration and the soft-delete column | **shipped** - `labac/schema.yaml`; `README.md` §The fixture |
| The projects' rows; tasks' and notices' placement | **shipped** - `labac/data.sql` |
| ytserv keeps the schema map in YT Cluster; here a script puts it | **shipped** - `labac/30_setup.sh` comment; `README.md` §Notes |
| The setup's seven checks (4/0, 4/4 forced, docs registry, 8 in map, docs in map, each proxy answers) | **asserted** - `labac/30_setup.sh` (6 call sites, one in a two-mode loop) |
| The sign-in script's 13 checks; each person's line; erin refused 403 | **asserted** - `labac/40_login.sh` first group |
| Bob's level-1 and review-1 tokens; alice above own refused; frank's level of a name he lacks refused | **asserted** - `40_login.sh` "a token for a level" |
| Three not-an-id_token cases, all 401 | **asserted** - `40_login.sh` last group |
| Per-person ids for `projects` and `notices`; frank none; dave no docs | **asserted** - `labac/50_queries.sh` `rows` lines |
| NULL level counts as 0; no level reaches no row of a levelled table | **asserted** - `50_queries.sh` header; chapter 09 (`09_status.md`) for the rule |
| Hidden parent: alice not 101, carol not 105, dave 100 103 104 | **asserted** - `50_queries.sh` tasks lines and the comment above carol's |
| Mechanism of the hidden parent is chapter 12's | **derived** - `cap/p3/00_outline.md` overlap note; chapter 12 |
| Join, subquery, count, union each return the filtered set | **asserted** - `50_queries.sh` "in a join, a subquery, an aggregate, a union" |
| Writes judged by the action's level (the five bullets) | **asserted** - `50_queries.sh` "writes, by the action's level" |
| Every permitted write rolled back | **shipped** - `50_queries.sh` (BEGIN ... ROLLBACK) and header |
| Session level: token at 1, lower to 2, reset, review 1, tasks shrink, above own refused, above token's refused | **asserted** - `50_queries.sh` "the level a session works at" |
| 45 call sites, 44 per mode, 88 in all | **derived** - count of `rows`/`check` call sites in `50_queries.sh` (the transaction check is two sites, one per mode) |
| Divergence inside a transaction: ERROR under rls, the proxy's FATAL under lsr, 42501 both | **asserted** - `50_queries.sh` comment and the two `check` lines; also `labac/README.md` §What the checks show |
| No token entered: refused 42501; a non-token refused, nothing read after | **asserted** - `50_queries.sh` "no person, no row" |
| Equality over one fixture, not arbitrary SQL | **derived** - from the script's scope |
| Regroup: 9 call sites, 15 checks; alice, dave, carol outcomes; 28000; wait 5 s for a 2 s re-read | **asserted** - `labac/60_regroup.sh` |
| Revocation by re-mapping; version moves; three staleness windows are chapter 10's | **derived** - `60_regroup.sh` header; chapter 10 |
| 125 checks in a full run (2 + 7 + 13 + 88 + 15) | **derived** - counts from `20_ferriskey.sh`, `30_setup.sh`, `40_login.sh`, `50_queries.sh`, `60_regroup.sh` |
| Every binary of the package gets a CycloneDX 1.5 SBOM at the build; a project without a license stops the build | **shipped** - `nightly/nightly.sh` build step comment and the `deb-sbom.py` failure line |
| The 1.21.11 deb carries eight SBOMs (ytctl, ytserv, ytserv-all, ytproxy, yui, yt-lite, diff_data, the extension), every component with a license, plus `lib-licenses.txt`, `THIRD-PARTY-LICENSES.txt`, the CPython license | **tested** - the file list and the SBOMs' `specVersion` and components read from `logs/20261204-080407/yt-cluster_1.21.11_amd64-pg18.deb`; build step passed in that run |
| That build was not published | **tested** - `results.yaml` run `20261204-080407` |
| Lite: SBOM per project from cargo metadata, the extension's Debian libraries, remade on a dependency change, one replaced commit on a branch | **shipped** - `yt-cluster-lite/SBOM.md`; `.github/workflows/sbom.yml` header and triggers; `tools/sbom.py` module comment |
| sge does the same with the same script; dependencies in `lib-licenses.txt`, pinned in `Cargo.lock` | **shipped** - `sge/.github/workflows/sbom.yml` header; `sge/SECURITY.md` §Dependencies |
| Each binary listed by package at dbinvent.com/licenses | **asserted** - `yt-cluster-lite/SBOM.md`; not visited |
| Publish only after suites, release build and gate | **shipped** - `nightly.sh` header item 5 |
| The gate's three checks and their rules | **shipped** - `nightly/security.sh` `security_gate` and its comment; `nightly/safety_badge.py` module comment (CVSS grading, `-F unsafe_code`) |
| A check that cannot run fails the gate | **shipped** - `security.sh` FAIL lines ("or Trivy did not run", "a check that did not run"); `safety_badge.py` `--gate` |
| The gate passed before the publishes of 1.21.7, 1.21.8, 1.21.9 | **tested** - `results.yaml` runs `20261127-180920`, `20261129-124450`, `20261130-040041` (`security-gate` pass, `published`) |
| No scan result printed | **derived** - R4; `yt-cluster-lite/tests/security/` not opened |
| Lite and sge: cargo audit and geiger on push, pull request, weekly; Trivy on the same, failing HIGH/CRITICAL with a fix, to code scanning where available; SBOM on a dependency change | **shipped** (listed, no run read) - `yt-cluster-lite/.github/workflows/audit.yml`, `trivy.yml`, `sbom.yml`; `sge/.github/workflows/audit.yml`, `trivy.yml`, `sbom.yml` headers |
| In lite the scanner's action is pinned to a commit | **shipped** - `yt-cluster-lite/.github/workflows/trivy.yml` `uses:` lines |
| Daily Trivy on the published image, same rule, image SBOM kept | **shipped** (listed, no run read) - `yt-cluster-lite/tests/.github/workflows/trivy.yml` header |
| YT Cluster's source is private; its crates scanned in its own repository and by the gate | **shipped** - `yt-cluster-lite/tests/.github/workflows/trivy.yml` header; `security.sh` |
| Lite and sge publish a reporting policy and a supported-version table | **shipped** - `yt-cluster-lite/SECURITY.md`; `sge/SECURITY.md`; chapter 18 |
| Not exercised: authorization code, SAML at a real provider, a second provider | **derived** - `labac/README.md` §Notes (password grant, no browser); chapter 08 |
| No service account used, no column sealed, no audit row, no approval in the suite | **derived** - `labac/README.md` §Notes (service accounts); the scripts read; chapters 13, 14, 18 |
| Encryption level, encrypting groups, ES256 in signon 1.2.0, which the suite does not build on | **shipped** - crates.io lists `signon` 1.2.0, published 2026-11-29, not yanked; `signon/release-notes/1.2.0.md` still says "Not published yet"; `yt-cluster-lite/tests/labac/README.md` (the host on signon 1.1); chapters 09 to 13. Corrected from **design** |
| No single run drives a person through the lock to the rows | **derived** - chapter 11 (`11_status.md`); the two estates above |
| A test needing a scratch PostgreSQL returns early where none is set and counts as passed | **derived** - `09_status.md` ("database tests return early"), `07_status.md`; Rust's harness counts a returning test as passed |
| Nothing measured | **derived** - absence in every source read; chapters 11, 13 |
| Approvals inside YT, alert delivery, sign-off record, source review under agreement | **design** - `16_status.md`, `17_status.md`, `18_status.md` |
| No external review recorded | **derived** - absence in every source read; chapter 18 |
| sge's policy names 2.3.x; the published release is 2.6.1 | **shipped** - `sge/SECURITY.md` §Supported versions; `sge/version.md` line 1; 2.6.1 published per `12_status.md` |
| Part 4 runs functions reading secrets through `SECRET.get` | **shipped** - chapter 05 (`05_status.md`, `release-notes/1.19.0.md`); `cap/p4/00-part.md` |
| The declaration is a Schema Guard schema with a `security` block; Part 2 rolls a schema | **shipped** - `labac/schema.yaml`; `cap/p2/` chapter 13 |

Cut by the disclosure rules and not in the prose: the key command of the
host program and the key it puts into the row-level security database; the
names of the registry, the session settings, the staff role and the
security access level; the test credentials of the provider's containers;
which crates the deb's `ytproxy` SBOM lists; the advisory named in the
badge script's comment; the reason given in a workflow comment for pinning
the scanner's action; the second image scanner and its state; anything a
scanner reports; the topology-2 and later-run failures beyond "other suites
failed".

Outline points changed: §1 widened to the whole Part 3 ledger (the chapter
owns the nightly's contents); check counts recounted from the scripts (13,
44 per mode, 15 at run from 9 sites, 7 at run from 6 sites, 125 in all);
§12 states SBOMs for every binary of the package, `ytproxy` included,
from the 1.21.11 deb; §13 drops the trigger incident, the `.trivyignore`
mechanics and Docker Scout; §14 drops artifact provenance and the
scanner-report line; §15 hands over to Part 4 with a line on Part 2.
| The LLM guardrail is design and has no check | **design** - `signon/README.md` architecture point 4; no script in the LABAC environment or the topology suite sends a model's statement |
