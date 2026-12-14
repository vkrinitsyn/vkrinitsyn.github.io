---
published: false
---

# 2.09 Where scripts come from - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

*The chapter is written, and both editions carry the same five figures at the
same five positions. Every row below was re-taken from the repositories on
2026-12-02, after 2.6.0 was built; the rows the re-verification changed say so
in the row.*

| Claim | Status |
|---|---|
| On one node a source needs no name: `source_dir=./sql` is the whole contract, and the history row carries each script's version and content checksum and no path | **shipped** - `sge/README.md` *Usage*; the row's columns are chapter 03's, `sge/src/hl_table.yaml` |
| The rule is a place rather than a path - put it on the node you start from - and a `yt:roll` row written on a node that has neither the file nor the folder is refused with the reason on the row | **shipped** - `yt-cluster/sge_worker.md` section 3; **tested** on the six-node topology fixture, W11 for a missing archive and W12 for a missing folder in `yt-cluster-lite/tests/topology/38_sge_worker.sh` |
| Another file sitting at that path on another node is not used: the origin's is what rolls | **tested** - W11f and W11g, a decoy archive planted at the operator's path on a peer and the peer running the origin's scripts instead |
| Three sources, exactly one per run, the order fixed and the first found winning: `source_zip`, then `source_git`, then `source_dir` | **shipped** - `source_of` and the `Source` enum in `yt-cluster/ytserv/src/state/sge_worker.rs`, whose arms are in that order; `yt-cluster/sge_worker.md` section 3's precedence table. **tested** - `a_rolls_source_is_zip_then_git_then_a_folder` and `a_rolls_source_is_taken_from_the_rows_in_order_and_an_empty_row_is_none` in `sge_worker_test.rs` |
| What makes each the same everywhere: the archive's md5 checked by the receiver, the commit the origin resolved, the folder's md5 | **shipped** - `yt-cluster/sge_worker.md` section 3 |
| A zip set beside git is the zip, because sge refuses the two together in one run | **tested** both ends - `zip_and_git_together_are_refused` in `sge/src/dbm_zip.rs` asserts the error begins `SGE-E601 `, and W11 is configured with `source_zip` beside `source_git=https://example.invalid/none.git` and rolls from the archive without reaching the network |
| Nothing downstream can tell the sources apart: a git source is materialised into a cache and a zip unpacked, with `source_dir` pointed inside, and the loader's file list, the filters, the version parsing, the checksums, the history rows, the directory `psql` is handed and the plan all read a directory on disk | **shipped** - the one call site in `sge/src/lib.rs`'s `migrate_run` (`dbm_zip::materialize` then `dbm_git::point`, before any connection), stated in the same words by both module headers and by `sge/src/dbm_files.rs`; **tested** by `source_dir_is_pointed_into_the_checkout` and `a_zip_is_unpacked_for_the_run_and_removed_after` |
| The three sources are PostgreSQL's: `sge-sqlite` and `sge-mysql` reach none of them | **derived**, and NEW on 2026-12-02 - `sge/src/xdb_cli.rs` holds the whole command line those two binaries share (a database, a directory, `--plan`, `--snapshot`, `--target`, `--client`, `--verbose`, plus `--attach` for SQLite) and defines no source key at all, while `migrate_run`, which materialises a zip and a repository, is `#[cfg(feature = "postgres")]`. This ANSWERS the chapter's last to-verify line, which asked whether a fetched source works through those binaries; the line now carries the answer and the prose carries a paragraph of its own |
| sge runs the `git` binary rather than linking a library, so ssh-agent, credential helpers, `~/.gitconfig`, `insteadOf`, proxies and CA bundles are in effect unchanged, at the cost of a subprocess dependency on every node | **shipped** - `sge/README.md` *Git as a script source*; the cost is chapter 01's concession one source wider |
| The five git keys as the tool documents them | **shipped** - `sge/README.md` *Git as a script source* |
| A cache whose origin no longer matches `source_git` is re-cloned rather than reused, and the checkout is `reset --hard` then `clean -fdx` | **tested** - `a_cache_of_another_origin_is_cloned_again` in `sge/src/dbm_git.rs` |
| git's credential prompt is disabled and ssh runs with `BatchMode=yes`, so a missing, wrong or passphrase-protected key fails instead of hanging; a URL beginning with a dash is refused | **tested** - `ssh_never_waits_for_a_passphrase_nobody_can_type` and `a_url_that_looks_like_a_flag_is_refused` |
| Those checks run in the tool's own public workflow on every push rather than in the cluster's nightly, and need no network | **shipped** state of the tree, re-read 2026-12-02 - `coverage.yml` runs the whole `cargo test` with line coverage on every push and pull request; the git checks each build a repository on local disk and reach it over `file://` (`sge/src/dbm_git.rs`, the comment above the live cases) |
| 28 named unit checks between `dbm_git.rs` and `dbm_zip.rs` | **shipped** as a count, re-taken 2026-12-02: 21 in `dbm_git.rs` and 7 in `dbm_zip.rs` |
| With no explicit `script_tag` the resolved commit, twelve hex digits of it, is written into `sge_history.script_tag`; an explicit one replaces it | **shipped** - `sge/README.md`, `sge/src/dbm_log.rs` falling back to `dbm_git::revision()`; the override shown on one node by `sge/examples/tag/` |
| The ref is resolved once, on the origin, before the roll starts, and every node deploys and records that whole commit | **shipped** - `sge_source_tag`'s git arm calling `resolve_git` in `yt-cluster/ytserv/src/state/sge_worker.rs`, with `sge/src/dbm_yt.rs` behind it; **tested** - `a_row_names_a_whole_commit_of_git` and `only_a_commit_is_a_ref` |
| A node finds the commit by fetching the hash and failing that every branch, so a commit on a non-default branch is found; a fork's pull-request head is not | **tested** for the first - `a_commit_of_another_branch_is_found`; the second is **derived** from the same fetch path, no test covers it |
| W13 end to end: a roll from a non-default branch, a second script committed onto it mid-roll and the repository re-shipped to every node, the first commit's column present and the second's absent (W13b), every node's row naming the same whole commit (W13c) | **tested** - `yt-cluster-lite/tests/topology/38_sge_worker.sh`, re-read 2026-12-02, which waits for the origin's `yt:done`, commits, re-ships and only then waits for the rest |
| A zip is unpacked into `<tmp>/<archive name>/` and the directory removed when the run ends, completed or failed; three more keys, `source_zip_max_mb` defaulting to 1024; the tag `zip:<name>@<md5>` at twelve hex digits | **shipped** - `sge/README.md` *A zip archive as a script source*; the unpack-and-remove cycle **tested** - `a_zip_is_unpacked_for_the_run_and_removed_after` |
| An entry that would land outside the directory, and one that inflates past the cap counted as bytes are written, each fail the run and take the half-unpacked directory | **tested** - `an_entry_outside_the_directory_refuses_the_archive` and `an_archive_past_the_cap_is_refused` |
| A symlink entry is refused too, without a check of its own among the module's seven | **shipped** - re-counted 2026-12-02: `sge/src/dbm_zip.rs` carries exactly seven named checks and none of them names a symlink |
| A directory already there belongs to another run and is refused, never removed, unless the `<archive name>.pid` beside it names a process that no longer exists; where there is no `/proc` every process is taken to be alive | **tested** - `a_directory_in_use_is_refused_and_a_stale_one_taken_over` |
| The transfer: the tag computed before the roll starts, every other node told to fetch at once, 1 MiB chunks, the copy landing at `<fs_dir>/sge-zip/<md5>/<name>` at mode 0700 with only the latest kept, and nothing ever written at the path the operator named | **shipped** - `yt-cluster/sge_worker.md` section 3 with `sge_zip_ready`, `sge_zip_fetch`, `zip_mkdir` and the constants `ZIP_CHUNK` = 1 MiB and `ZIP_STALL` = 30 s in `sge_worker.rs`; **tested** at W11e for the operator's path |
| What a node will send: only a file it holds under that tag, md5 checked before anything leaves; a tag that is not a file name and an md5 refused outright; a linked cluster or an unconfirmed member given nothing | **shipped** - `zip_tag_parts` and `an_archive_this_node_holds_is_served_by_its_tag`, `an_archives_tag_cannot_climb_out_of_the_store`, `a_call_is_served_only_to_a_member_of_the_cluster` |
| Two 30 s timeouts: a sender gone silent that long is dropped and the next asked, and nothing sent for that long fails the node's row and halts the roll | **shipped** - `ZIP_STALL`, stated twice in `yt-cluster/sge_worker.md` section 3 |
| Each copy becomes one more node that can send, proved by the origin killed mid-roll while holding the archive, the rest completing from a copy, and the origin's own part still standing when it returns | **tested** - W11i and W11j |
| No document provides a single number about the transfer: no time for an archive of any size, no throughput, no observed size, no bound on concurrent pulls per node | **no source**, and open - nothing in any repository read measures any of the four; the chapter's to-verify list keeps the question and the figures carry no number |
| A folder on the origin is zipped there, with files sorted and no timestamps, hidden files left out and a symlink refused, named after the folder, and the origin runs from the archive rather than the folder | **shipped** - `yt-cluster/sge_worker.md` section 3; `a_folder_becomes_one_archive_by_its_contents` and `a_folder_that_cannot_go_is_refused` |
| W12 end to end: refused from a node without the folder, carried to every node (W12b), the column present (W12c), one archive tag named after the folder on every row (W12d) | **tested** - `38_sge_worker.sh`, with W12d asserting a single `zip:sge_w.zip@...` across the rows |
| The determinism itself is stated and not tested: the fixture zips the folder once per roll, so no check compares two archives built from the same files at different times | **shipped** as stated - **derived** as an absence from the fixture, which calls `mkzip` once per roll |
| The three columns - `script_tag`, `checksum` the archive's whole md5, `size` the bytes that node received - and the operator's sentence that the same `checksum` on every node's row is the same scripts | **shipped** - `yt-cluster/sge_worker.md` section 3, filled by one `update <hist> set checksum = $1, size = $2 where id = $3` in `sge_note_archive`/`sge_zip_ready`; **tested** directly at W11d, W11h and W11k, and in tag-only form at W12d and W13c |
| A script row's `checksum` is the base64 of that script's own md5, twenty-four characters, and its `size` the script file's length; the two checksum columns are never compared with each other | **shipped** - `hash_md5` and `StatementLog::instance` in `sge/src/dbm_log.rs`, the columns in `sge/src/hl_table.yaml` |
| Each node's `sge_history` holds that node's part only, so the operator's read is the same query asked six times rather than one query asked once | **shipped** - `yt-cluster/sge_worker.md` section 7 and `yt_sge_rows()` reading the table on the node it runs on |
| The notification message carries the same value in its `commit` field | **shipped** - `yt-cluster/sge_worker.md` section 5; chapter 13's surface |
| `db_password` is never in a row; `source_git_credentials` and `source_git_ssh_key` stay file paths with the file placed on every node; `source_git=https://token@...` is refused at the statement because git's error messages name the URL and those messages reach a history row and a queue message | **shipped** - `yt-cluster/sge_worker.md` section 2; `a_setting_that_would_leak_or_panic_is_refused` |
| The tool is built to the same rule and tested on both halves: a URL's user part redacted from the log and kept out of the cache directory's name, and a credential file reaching git as a path | **tested** - `credentials_in_a_url_reach_neither_logs_nor_the_cache_dir` and `a_credential_file_is_passed_by_path` |
| `*_secret` belongs to the other end of a roll: `bridge_to_secret` names a store secret for the notification bridge, under the rule that a secret's name is not a secret; no script source reads the store, and the designed object source takes credentials from the environment | **shipped** as a convention - `yt-cluster/secrets.md`; the store itself is Part 3's |
| What an operator is to do about `source_git_credentials` and `source_git_ssh_key` - owner, mode, placement, rotation, a node that joins later without the file | **no source**, and open - `yt-cluster/secrets.md` gives the node key's mode and nothing gives these; on the to-verify list |
| An object-store source adds only a fetch in front of the zip path, with the same claim and pid file, the same unpacking checks, the object's checksum as the tag and credentials from the environment | **design** - `sge/README.md` *Next: blob and S3 storage* and the `sge/src/dbm_zip.rs` module header, both ending "Nothing of that is built yet", plus `yt-cluster/sge_worker.md` section 10's not-built list; chapter 17 carries it as a row |
| The distribution's three signatures: the apt repository's key, a `.sha256` beside the static tarball, a detached `.sig` | **shipped** - `sge/README.md` *Packages* |
| Nothing signs a script archive, and md5 is a tag against accident and corruption rather than a trust boundary | **asserted** in the chapter, supported by the absence of any signing path in `sge/src/dbm_zip.rs` or `sge_worker.rs`; whether md5 is deliberate is on the to-verify list |
| What would sign them is a content-addressed archive store - an ordered manifest of versions with their checksums, blobs addressed by those checksums, the archive identified by its manifest's digest - and it is not built; node keys and zone signatures are already present, so signing a manifest digest would be available rather than new work | **design** - `yt-cluster/rdbm.md`, whose first line reads "Analysis only - nothing here is implemented", with its gap list recording archives as unsigned; `yt-cluster/secrets.md` for the node key's mode. Nothing of this may be drawn or written as shipped |
| The origin and the operator's path are trusted: `source_dir` can be edited between the `yt:roll` row and the zipping, and the tag then describes the edited folder faithfully | **derived** from the order of operations in `sge_worker.rs`; asserted by no test |
| Nothing here orders a migration against writes | **asserted**, and chapter 01's argument with chapter 17's status |
| `sge/version.md` line 1 is `sge` 2.6.0, published 2026-12-02 | **external** - crates.io and the `Publish sge` workflow, run `46928949685`. **Updated for 2.6.0** |
| Five figures, placed at the same five positions in both editions | `cap/img/p2-09-three-sources.svg`, `p2-09-branch-moves.svg`, `p2-09-origin-fanout.svg`, `p2-09-three-columns.svg`, `p2-09-signed-and-fetched.svg`; each carries the house palette and its dark-mode override, none draws a figure the sources do not hold, and the two not-built designs are drawn greyed and labelled as not built. The numbering follows order of appearance, which puts the branch figure second and the fan-out third - the plan's `00_figures.md` had them the other way round |

## Which workflows the rows above mean

Re-read 2026-12-02, after 2.6.0 was built.

`sge` carries seven workflow files on disk. Six are committed - `apt`, `audit`,
`coverage`, `sbom`, `scout`, `trivy` - and only `coverage.yml` runs any of the
code: it installs `postgresql` so each integration test can `initdb` a
throwaway cluster of its own, then runs the whole `cargo test` with line
coverage on every push and pull request, with no gate. So **tested** in a row
above means run by `coverage.yml` unless the row says otherwise, and that is
what carries the 28 named checks of `dbm_git.rs` and `dbm_zip.rs`.

The seventh, `e2e.yml`, with the `e2e/run.sh` it calls, is part of `sge` 2.6.0
and ran on its release push, run `46928947673`. It matters to this chapter in one
way only: its S1 and M1 cases are the only unattended exercise of `sge-sqlite`
and `sge-mysql` anywhere, and each hands its binary a directory, so it does not
exercise a zip or a git source through them. No row here rests on it.

The cluster side is `yt-cluster-lite/tests/topology/38_sge_worker.sh`, the nightly
on the six-node fixture `env.sh` defines; W11, W12 and W13 are this chapter's
groups, and every W tag cited in the chapter was re-read in that file on
2026-12-02. The ytserv checks named above -
`a_rolls_source_is_zip_then_git_then_a_folder`,
`a_row_names_a_whole_commit_of_git`, `only_a_commit_is_a_ref` and the archive
ones - live in `yt-cluster/ytserv/src/state/sge_worker_test.rs`, which is a
Rust unit test file and not the shell suite. Where the chapter says a claim
rests on one or the other, it says which, and the rows above keep that split.

`schema_guard`, whose `ci.yml` installs `postgresql` in both matrix cells and
in the coverage job and whose `e2e.yml` builds the SQLite and MySQL features
together against a MySQL 8.4 service, supplies nothing this chapter
rests on. The SQLite and MySQL question this chapter used to carry was about
`sge`'s own two binaries and their command line, not about schema_guard's
suites, and it is answered in the table above from the code rather than from
either workflow.
