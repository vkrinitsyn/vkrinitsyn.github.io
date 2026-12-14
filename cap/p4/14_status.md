---
published: false
---

# 4.14 The lite node as a leaf AZ - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Sources read. Public (`yt-cluster-lite` at `90679c2`, local HEAD):
`README.md`, `COPYRIGHT`, `SECURITY.md`, `SBOM.md`, `VERSION`, `version.md`,
`agent.md`, `release-notes/1.21.8.md`; `yt-core/README.md` and
`yt-core-proto/README.md` in full; `yt-sqlite/README.md` head, Linking,
Tables and names, Limits; `yt-core/Cargo.toml` 1-50; `yt-core/src/core/*.rs`
in full except `calls.rs` (1-60, 100-191); `yt-core/src/main.rs` 1-40,
150-240; `leaf.rs` 1-30, 78-140; `pg.rs` 38-46, 95-115, 235-372, 668-680;
`lite.rs` 220-240; `migrate.rs` header; `locales/en.yml` (grep);
`yt-core-proto/proto/link.proto` in full, `db.proto` 1-25 and grep;
`yt-core-proto/src/lib.rs` 70-74 (`MAX_SUBTERM`); `yt-core/tests/link.rs`
1-122; `e2e/run.sh` 1-60 and check lines. CI logs (`gh run view --log`):
`e2e` run `47476676050` and `coverage` run `47476676017`, both on `90679c2`,
created 2026-12-05 04:04:40 UTC, both `success`. crates.io API
(2026-12-04): `yt-core`, `yt-core-proto` 1.21.0, owner `vkrinitsyn`; their
`repository` metadata reads `DBinvent/yt-cluster-light.git`; `yt-sqlite`
does not exist there. `yt-cluster-lite/tests`: headers of `hier/85_lite.sh`,
`86_mixed.sh`, `87_load.sh`, `88_converge.sh`; `hier/run_all.sh`;
`nightly/logs/{20261204-175924,20261204-133615,20261204-080407,
20261204-050027}/suites.tsv`; `nightly/logs/20261204-133615/hier.log`
(grep); `release-notes/1.21.8.md` (grep). Internal, mechanism only:
`yt-cluster/ytserv/src/state/link/mod.rs` 1-80, `link/store.rs` 1-20,
298-360, grep; `state/az.rs` 92-108, grep; `state/register.rs` 430-480;
`yt-cluster/yt-lite.md` sections 1, 3, 6, 9, 16.2, 16.5, 16.6. Earlier
chapters: `cap/p4/13-*.md` and `13_status.md`, `cap/p3/04-*.md` 395-490.

Run provenance: the nightly's `hier` suite (run `20261204-133615`, carried
by `20261204-175924`) runs `10_up` to `80_skv_link_tls` only - 111 passed,
0 failed; 85-88 are not in `run_all.sh`. In runs `20261204-080407` and
`20261204-050027` hier is 111/0 and 83/1. No lite script appears in any
hier log read. The e2e and coverage runs use the published
`dbinvent/yt:1.21` image for the cluster side.

| Claim | Status |
|---|---|
| A lite node has no az and no setting for one; never a leader, nothing below, no neighbour | **shipped** - `yt-core/README.md` §No az; `core/store.rs` header |
| `my_az` returns empty; `ABOVE` is `""` | **shipped** - `core/store.rs` `my_az`, `ABOVE` |
| Sign-in carries no `target_az`; fetch `az` empty; batch `source_az` empty; not read from a lite node | **shipped** - `core/signin.rs` `sign_in`; `core/relay.rs`; `link.proto` comments on `LinkSignIn.target_az`, `RelayFetch.az`, `RelayBatch.source_az` |
| Told az: `LinkGrant.az`, empty with no azs; shown in `yt_info()` and `leaf::Status`; read for nothing | **shipped** - `link.proto` `LinkGrant`; `store.rs` `told_az`; `offer.rs` `take`; `leaf.rs` `Status` |
| Leaf told az `top` and in no roster (service form) | **tested** - `e2e` run `47476676050`, L1 lines |
| `a_lite_node_names_no_az_and_is_told_the_one_it_shares` | **tested** - `coverage` run `47476676017` (`tests/link.rs`) |
| No `Z` row, no roster, counted in nothing; flat cluster stays flat | **shipped** (internal, mechanism) - `ytserv/src/state/link/mod.rs` "A lite node"; `state/az.rs` `lites` comment |
| Four forms and their features (`service` default, `turso`, `yt-sqlite`, `mysql` with `yt-lite-mysql`) | **shipped** - `README.md` §Modules; `yt-core/Cargo.toml` `[features]`, `[[bin]]` |
| `collect` refuses any flow but up, `YT-E032` | **shipped** - `core/store.rs` `collect`; `locales/en.yml` line 20 |
| `members::after_apply` does nothing | **shipped** - `core/members.rs` |
| MIT repository holding `yt-core-proto`, `ytpgc`, `yt-core`, `yt-sqlite`, `yt-turso-load` | **shipped** - `README.md`, `COPYRIGHT` |
| `ytserv`, `ytctl`, cluster-internal protos stay closed | **shipped** (internal, mechanism) - `yt-lite.md` section 1 table; consistent with `README.md` (no such files public) |
| Proto lines: base 170, db 161, link 160; `diff_doc.proto` a copy under diff-doc-rs's MIT; Rust side from `diff_doc` crate | **shipped** - `wc -l yt-core-proto/proto/*.proto`; `COPYRIGHT`; `yt-core-proto/README.md` §What is in it, §Building |
| `cargo audit` and Trivy on every push and weekly; CycloneDX 1.5 SBOM per project when deps change | **shipped** - `SECURITY.md` §Dependencies; `SBOM.md`; workflows `audit.yml`, `trivy.yml`, `sbom.yml` exist (no run read) |
| `yt-lite` in the `yt-cluster` deb at `/usr/local/bin/yt-cluster/yt-lite` | **shipped** - `SBOM.md` table |
| `yt-core-proto` and `yt-core` 1.21.0 on crates.io; `yt-sqlite` not a crate, sqlpkg and release assets | **shipped** (registry) - crates.io API read 2026-12-04; `yt-sqlite/README.md` §Install |
| `Link` service: `signin`, `fetch`, `deliver` and the fields of their messages | **shipped** - `link.proto` 18-26, `LinkSignIn`, `LinkGrant`, `RelayFetch`, `RelayBatch`, `RelayAck` |
| The leaf always dials; the cluster above never dials a lower cluster or a lite node | **shipped** - `link.proto` comment on `service Link` |
| `RelayPos`: examined through, crossed or not | **shipped** - `link.proto` `RelayPos` |
| `RelayBatch.lite` set by the receiving node, caller's value not read; receivers keep a cursor per leaf | **shipped** - `link.proto` `RelayBatch.lite`; internal `link/store.rs` `relay_key`, `lite_of` (mechanism) |
| `db.LocalGrpc`: `modify`, `complete`, `info`, `merge`, `llm`, over the unix socket | **shipped** - `db.proto` 4-24; `yt-core-proto/README.md` |
| `TableLink` reads field 20, `AzRouting` (`az`, `writable_az`, `no_up`, `no_down`) | **shipped** - `link.proto` `TableLink`, `AzRouting` |
| Server stubs behind `server` feature (default); codes `YT-E001`-`YT-E029`; three digits lite, four cluster; one definition per message | **shipped** - `yt-core-proto/README.md` |
| `core/` 1,109 lines in nine files; shared `pos`, `route`, `relay`, `signin`; replaceable `store`, `members`, `calls`, `offer` | **shipped** - `wc -l yt-core/src/core/*.rs`; `core/mod.rs` |
| Shared-file rule: no `crate::`, no logging, only yt-core-proto, std, tokio and the replaceable files; relay returns `Outcome` | **shipped** - headers of `pos.rs`, `route.rs`, `signin.rs`, `relay.rs` |
| `ytserv` symlinks `core`, compiles the four shared files by `#[path]`, none of the lite versions; own files under the same names and signatures; locale files symlinked | **shipped** (internal, mechanism) - `ytserv/src/state/link/mod.rs` 1-60 |
| From `signin.rs` ytserv takes only the byte layouts; its sign-in is its register call | **shipped** (internal, mechanism) - `link/mod.rs` comment above `mod signin` |
| No trait; contract is names and signatures; `ytserv`'s build is the check | **derived** - `core/mod.rs` header ("is the check that the names and signatures here stay the ones it gives"); `link/mod.rs` |
| Service form: rows written to `yt_outbox` at prepare at next position, `yt_position` `last` row locked; commit marks done, rollback deletes; settled after 2 s via `pg_xact_status` | **shipped** - `pg.rs` `prepare` 243-266, `decide`, `rollback`, `resolve`; `main.rs` 159 (`resolve(2.0)`) |
| What goes up stops at the first undecided transaction | **shipped** - `pg.rs` `collect` ("undecided: nothing after it goes before it does") |
| A term holds at most 131,070 subterms (`MAX_SUBTERM` = `u16::MAX * 2`), then a new term at subterm 1 | **shipped** - `yt-core-proto/src/lib.rs` 74; `pg.rs` `next_pos`; **tested** - `pg::tests::a_term_holds_its_subterms_then_the_next_term_starts`, `coverage` run `47476676017` |
| SQLite-dialect forms: each outbox row a position, same per-term limit | **shipped** - `lite.rs` `pos_of` 225-230 |
| No party, no quorum, no second copy, no failover on a leaf; a committed row exists only on the device until relayed | **derived** - commit path above; same statement in `yt-lite.md` section 6.1 (internal) |
| No source measures the window between local commit and the cluster holding the row | **derived** - no run of `87_load.sh` recorded; no timing in CI logs read |
| Capture table: extension over `.s.YT.<port>`, `yt.node = 'local'` guard; Turso/SQLite triggers and own-outbox delete; MySQL `@yt_apply` | **shipped** - `yt-core/README.md` §yt-lite, §Beside MySQL, §Inside an application; `agent.md`; ch. 13 status rows for `lite.rs` `apply_in` |
| Pid file keeps a second `yt-lite` off the socket | **shipped** - `yt-core/README.md` §yt-lite |
| Extension of either version works under either node | **shipped** - `yt-core/README.md` §Versions |
| Turn once a second: sign in if needed, then `down`, `up` | **shipped** - `main.rs` `link` 151-233; `leaf.rs` `run_until` 83-140 |
| Down: from own cursor, `BATCH_ROWS` 500, apply and cursor in one transaction, skip at/below cursor, `MAX_ROUNDS` 20 | **shipped** - `relay.rs` `down`, constants 24-33; `store.rs` `apply`; `members.rs` `start`; one-transaction claim from `store.rs` header and `yt-core/README.md` §yt-lite / §Inside an application (Down) |
| Up: empty probe, `at` passed, collect whole units up to 500, deliver; no progress -> `Stalled` | **shipped** - `relay.rs` `up` |
| Passed rows kept a day; a restored cluster asks again | **shipped** - `pg.rs` comment above `passed` ~370-376; `lite.rs` `passed` (ch. 13 status) |
| Cluster keeps a cursor per leaf under its uuid and skips at/below it | **shipped** (internal, mechanism) - `link/store.rs` header, `relay_apply_local` 304-313; public `link.proto` `RelayBatch.lite` |
| Failed call -> next host; new host signed in to first | **shipped** - `calls.rs` `forget`, `turn` |
| `CALL_TIMEOUT` 60 s; connect timeout 5 s; failed apply leaves the cursor | **shipped** - `relay.rs` 33; `calls.rs` `CONNECT_TIMEOUT`; `relay.rs` `down` (`ApplyFailed`) |
| `a_lite_node_relays_down_once_and_up_from_where_the_node_above_is` | **tested** - `coverage` run `47476676017` (`tests/link.rs` 80-118) |
| Row left its outbox; next row after the passed one; leader stopped, rows both ways, catch-up | **tested** - `e2e` run `47476676050`, L4 and L6 lines |
| Cluster rule: only routed tables; down if the az holds it unless `no_down`; up if the az may write unless `no_up`; no azs -> every routed table; a rule naming the cluster uuid names every member | **shipped** - `route.rs` `crosses_lite`, `accepts_lite`, `role_for`; `yt-core/README.md` §Tables |
| Route unit tests (lite three, plus five others) | **tested** - `coverage` run `47476676017`, 8 `core::route::tests::*` lines `ok` |
| On arrival each row checked by `accepts_lite`; refused rows dropped with a warning, cursor moves on | **shipped** (internal, mechanism) - `link/store.rs` `relay_apply_local` 320-360 |
| Leaf side: A row, `no_up`/`no_down`, empty both ways, none neither; service form reads change within 2 s | **shipped** - `yt-core/README.md` §Tables |
| Counters `rows_not_synced_here`, `rows_not_held_here`, `rows_missed_here` | **shipped** - `yt-core/README.md` §yt_info() |
| Routed row down, unrouted not; not-held skipped and counted, no error; leaf's unrouted row taken nowhere; A row gate counted then opened | **tested** - `e2e` run `47476676050`, L3, L4, L7 lines |
| Leaf filters only by its A rows, not by `writable_az`; such a row is dropped above and passed | **derived** - `pg.rs` `collect` (filters by `syncs.up` only); internal `link/store.rs` `relay_apply_local` (drop, cursor set) |
| Cluster needs secret store and TLS, no entry for the leaf; four linking steps; restart needs no approval; TLS 1.3 | **shipped** - `yt-core/README.md` §Linking it to a cluster; `yt-sqlite/README.md` §Linking |
| `framed` (u32 big-endian length), `PROOF_DOMAIN`, `CONT_DOMAIN`; leaf's proof binds its uuid | **shipped** - `signin.rs`; `offer.rs` `offer` |
| Sign-in lists live CA keys; an approved key not listed is revoked upstream | **shipped** - `link.proto` `LinkSignIn.ca_live` comment; `offer.rs` (`ca_live`) |
| Framing and domain unit tests | **tested** - `coverage` run `47476676017`, `core::signin::tests::*` (3) |
| Sign-in the one call before TLS; answer's TLS material taken only if it chains to `upper_root`; fetch/deliver TLS | **shipped** - `calls.rs` `signin` comment, `connect`; `yt-core/README.md` §Settings (`upper_root`) |
| Refused until approved, wrong key refused, countersigned, plaintext fetch refused, restart keeps CA | **tested** - `e2e` run `47476676050`, L1, L2, L5 lines |
| Leader admits a no-az sign-in only as UPPER, non-member uuid, store and TLS on, CA approved under the uuid | **shipped** (internal, mechanism) - `register.rs` `handle_lite_signin` 442-480 |
| Admission 300 s (`LITE_ADMITTED`); granted leaf signs in every 60 s; stopped or unapproved leaf served nothing after it | **shipped** - internal `az.rs` 94-107 (mechanism); public `main.rs` 178 / `leaf.rs` 97 (`elapsed() > 60 s`) |
| A leaf not granted tries again on its next turn | **shipped** - `main.rs` 178, `leaf.rs` 97 (`!granted` short-circuits the condition); contradicts the README's "every minute" (see below) |
| `YT-E077` next host; `YT-E078` from a 1.20 leader | **shipped** - `yt-core/README.md` §Versions; **tested** - `core::calls::tests` (2) and `a_node_with_no_link_service_is_said_and_the_next_host_signs_in`, `coverage` run `47476676017` |
| `migrate`: S/V/R files, `yt_migrations` MD5, changed script refused, PK tables set up, no-key said; Turso/MySQL map and keep `yt_columns`; `yt_migrate(dir)` | **shipped** - `yt-core/README.md` §Migrate, then sync; `migrate.rs` header; `Cargo.toml` `lite-migrate` |
| Up with PostgreSQL type id; down cast to local type; `YT-E081` refuses the batch | **shipped** - `yt-core/README.md` §yt-lite, §Inside an application |
| Limits: one database (`0A000`, names full version), leaf, one hop, schema change not followed, down-table write not refused | **shipped** - `yt-core/README.md` §Limits; `pg.rs` `one_database` |
| `0A000` prefix asserted | **tested** - `pg::tests::a_row_that_does_not_fit_here_is_refused`, `coverage` run `47476676017` |
| Read-only guard on down tables | **not built** - absent from `yt-core/README.md` §Limits ("not refused"), `yt-sqlite/README.md` §Limits; guard designed in `yt-lite.md` section 8.3 (internal), not in code |
| One-database limit real only for the service form; refuse, never skip | **shipped** - `yt-lite.md` sections 16.2, 16.5 (internal, mechanism); `pg.rs` `one_database` |
| One hop: a leaf's rows reach every cluster node, never another leaf; `87_load.sh` compares on it | **shipped** - `yt-core/README.md` §Limits; `87_load.sh` header |
| `yt-core` features list; none brings server functions, etcd bridge, ClickHouse, documents, LLM | **derived** - `yt-core/Cargo.toml` `[features]` and dependencies |
| e2e 54 passed, 0 failed, with L1-L7, S1, T1 | **tested** - `e2e` run `47476676050`, "== e2e: 54 passed, 0 failed" |
| Unit tests 8 route, 3 signin, 2 pos, 2 calls | **tested** - `coverage` run `47476676017` |
| `tests/link.rs` 4 passed | **tested** - `coverage` run `47476676017` (four `ok` lines, "4 passed") |
| `85_lite.sh` L1-L9, `86_mixed.sh` M1-M4 (`YT-E077` in M3), `87_load.sh` P1-P6 (pg/turso/sqlite, 7 schemas, 1 M rows), `88_converge.sh` | **shipped** - script headers; in no run read |
| hier `run_all.sh` ends at `80_skv_link_tls.sh`; hier log "hier: 111 passed, 0 failed" | **tested** (as a fact about the run) - `hier/run_all.sh` 78-80; `nightly/logs/20261204-133615/hier.log` 540 |
| SQLite leaf "98 checks, as the pg and Turso leaves" | **asserted** - `yt-cluster-lite/tests/release-notes/1.21.8.md` 11-13; no log read |
| Nothing on the lite path measured; no scale figure | **derived** - no recorded run; `yt-lite.md` section 9 (internal) "not measured" |
| Per-row check on arrival | **not built** - `link/store.rs` checks per table only (internal, mechanism); `yt-lite.md` section 9 (internal); `87_load.sh` gives each leaf its own schema |
| Retention above for a leaf's cursor; fate of a long-offline leaf | **derived** (absence) - no source states it |
| Operator withdrawal of an approval | **derived** (absence) - not described in any public file read; `ca_live` covers the leaf's own rotated keys only |
| CI cluster: three nodes of one image, az `top` only, no lower clusters | **shipped** - `e2e/run.sh` header and lines 179-215; `e2e/compose.yml` (named, not read) |

## Where the source disagrees with the outline

- Outline 1, 6: the owner's correction and dated review notes in
  `yt-lite.md` and in code comments (`store.rs` "review of 2026-11-13") are
  history and decision log; not used.
- Outline 3: four proto files, not three - `diff_doc.proto` is a copy of
  diff-doc-rs's, kept for the C build (`COPYRIGHT`). Stated.
- Outline 4: "`skv_approve`, `DbCommitEntity` ... moved out of `db.proto`
  before it was published" is history; replaced by the current content of
  `db.proto` (grep finds none of them).
- Outline 7: ch. 13 already wrote the trigger capture in full; this chapter
  gives the cross-form comparison (capture, unit, loop guard) only.
- Outline 9 "nothing checks on arrival that a row belonged to the sender":
  the cluster does check each row of a leaf's batch per table
  (`accepts_lite` in `relay_apply_local`) and drops what fails. What is not
  built is a per-row check. Prose says so.
- Outline 10 "the leaf signing in every 60 s": true only while granted. Not
  granted, the condition `!granted || ...` signs in on every one-second turn
  (`main.rs` 178, `leaf.rs` 97). `yt-core/README.md` §Versions ("signs in
  again every minute" after `YT-E078`) and the `leaf.rs` header ("when it is
  not let in, every minute") say otherwise. The chapter follows the code.
- Outline 13: `86_mixed.sh`'s header asserts `YT-E077` (M3) only; `YT-E078`
  is in no hier script header. Its evidence is the `core::calls` unit test.
- Outline 13 omitted the open repository's own e2e (L1-L7, S1, T1) and the
  in-process `tests/link.rs`, which are the actual **tested** evidence; added.
- "What no source provides": the crates are published - `yt-core` and
  `yt-core-proto` 1.21.0 on crates.io (registry `repository` field reads
  `yt-cluster-light`). Stated as published.
- "No revocation story": `LinkSignIn.ca_live` revokes an approved key the
  leaf no longer lists (rotation), and the cluster serves nothing 300 s after
  the last granted sign-in; an operator's un-approve is still undocumented.
- Outline 12 "§§6.1-6.3": `yt-lite.md` 6.2 says a lite node has no sge;
  `migrate` applies sge's files through `schema_guard_tokio`. Followed the
  README.

## Earlier chapters the code contradicts

- `cap/p4/13-embedded-configuration-sqlite-and-turso.md` lines 153-154:
  "it signs in when it is not in (every minute after a refusal)". The code
  signs in on every one-second turn while not granted (`leaf.rs` 97,
  `main.rs` 178); only a granted link refreshes every 60 s. Not edited.
