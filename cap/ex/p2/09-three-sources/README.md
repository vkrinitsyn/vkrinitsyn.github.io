# 09-three-sources - one precedence, and nothing downstream that can see it

**Class: Verified** - the four configurations in this directory are the four
source shapes five named unit tests exercise, and the assertions quoted below
are theirs, read out of `sge/src/dbm_zip.rs`, `sge/src/dbm_git.rs` and
`yt-cluster/ytserv/src/state/sge_worker_test.rs`. The sge half runs in that
repository's own public workflow on every push, `cargo test` under
`sge/.github/workflows/coverage.yml`; the cluster half runs in the nightly,
`yt-cluster-lite/tests/nightly/nightly.sh` stage `s_unit`, which is `cargo test
--workspace` in `yt-cluster`. `run.sh` is the same four runs from outside the
test suite, against a real database, and it **was not run**: no output of it
is shown anywhere below.
**Requires:** for the quoted half, nothing - it is read out of two test
suites. For `run.sh`: the `sge` binary at 2.6.0 or later, `psql`, `git`,
`python3`, a PostgreSQL you may create a database on, and the four connection
lines filled in at the top of each `.cfg`. No cluster, no container runtime,
no network - the git source is a repository `run.sh` makes on local disk and
reaches over `file://`.

**Chapter:** 2.09, *Where scripts come from*
**Supports:** the section *Three sources, one precedence, and nothing
downstream that can tell them apart* - that there are three, that exactly one
is used per run in a fixed order, that a zip beside git is the zip without the
repository being reached, and that everything below the source reads a
directory on disk and cannot tell which of the three put it there.

## What it shows

One script, `sql/V9_0__three.sql`, offered four ways to the same database.
Three of them succeed and record three different `script_tag` values; the
fourth is refused before any network call.

**The order, and where it lives.** There are two implementations of the
precedence and they are not the same code. On one node it is `materialize` in
each module, each returning `Ok(None)` when its own key is empty:

| configuration | what sge does | the proof |
|---|---|---|
| `dir.cfg` - folder alone | `source_dir` untouched | `no_git_source_is_the_directory_source`, `no_zip_leaves_source_dir_alone` |
| `git.cfg` - repository | clone, checkout, `source_dir` pointed inside | `source_dir_is_pointed_into_the_checkout` |
| `zip.cfg` - archive | unpack, `source_dir` pointed at it, removed after | `a_zip_is_unpacked_for_the_run_and_removed_after` |
| `both.cfg` - zip and git | refused, SGE-E601 | `zip_and_git_together_are_refused` |

**Tested**, all four, and the first three with the assertion that makes them
mean something - `assert_eq!(c.get("source_dir"), src.path)` for the archive
and `assert_eq!(c.get("source_dir"), g.path)` for the checkout. That is why
`git.cfg` and `zip.cfg` here both set `source_dir` to a path that does not
exist: if a run from either of them finds the script, the configured path was
not read.

In a cluster it is one function instead, and it does not refuse:

```rust
if let Some(z) = get("source_zip") {
    Source::Zip(z)
} else if get("source_git").is_some() {
    Source::Git
} else if let Some(d) = get("source_dir") {
    Source::Folder(d)
} else {
    Source::None
}
```

`source_of` in `yt-cluster/ytserv/src/state/sge_worker.rs`, **shipped**, and
`a_rolls_source_is_zip_then_git_then_a_folder` asserts exactly those four
answers, the zip-beside-git case among them - **tested**, in the nightly. So
`both.cfg` has two different outcomes depending on where it is read, and that
asymmetry is the one thing a reader should carry away from this directory:

- **on one node** the pair is an error, SGE-E601, "source_zip and source_git
  are both set: a run has one script source" (`sge/locales/zip.yml`);
- **in a cluster** the pair is a zip. The worker picks the archive, and
  `sge_zip_ready` then writes `source_git` back as empty before sge is called
  - `cfg.insert(&"source_git".to_string(), "")`, with the comment "a roll goes
  on what it started with" - so the refusal sge would have given never
  arises. **Shipped.**

The cluster side of that is in the topology fixture, and it is the sharper
version of the same point. W11's roll is configured
`source_zip=$ZDIR/rel.zip; source_git=https://example.invalid/none.git`, and
it rolls from the archive. `example.invalid` is reserved and resolves nowhere
(RFC 2606, **external**), so a run that consulted git at all would hang rather
than fail: the roll finishing is the evidence that git was never reached.
**Tested**, `yt-cluster-lite/tests/topology/38_sge_worker.sh` line 463.

**What the row records, and what it must not.** The three successful runs
differ in one column and must agree in another:

| from | `script_tag` on the row | the script's own `checksum` |
|---|---|---|
| `dir.cfg` | empty - nothing fills it in | base64 of the file's MD5 |
| `git.cfg` | twelve hex digits of the resolved commit | the same |
| `zip.cfg` | `zip:release-9.zip@<12 hex digits of its md5>` | the same |

The right-hand column is the claim. A script's checksum is computed by
`hash_md5` over the file sge is about to run, base64-encoded (`hash_md5` in
`sge/src/dbm_log.rs`, **shipped**; the four pinned digest values are
`a_script_checksum_is_the_base64_md5_of_its_bytes`, **tested**, and
`ex/p2/01-checksum-clear/` recomputes them). The file is the same file in all
three runs, so the checksum is the same in all three rows - which is the
whole of *nothing downstream can tell them apart*, visible as one column.

**An archive's md5 is a different thing in a different encoding**, and the two
are easy to confuse because both columns are called a checksum. A script row's
is 24 base64 characters of the script's MD5. The archive's, which the cluster
worker writes over a *roll* row's `checksum`, is 32 hex characters of the
archive's MD5 - `sge_note_archive` in `sge_worker.rs`, `update <hist> set
checksum = $1, size = $2 where id = $3`, **shipped**. They are never compared
with each other and never appear in the same row. `ex/p2/09-row-check/` is
the roll row; this directory is the script row.

**One more key, deliberately absent.** None of the four files sets
`script_tag`. An explicit one replaces whatever the source would have
recorded, for all three sources - the branch is in
`StatementLog::new`, "An explicit `script_tag` always wins", **shipped**, and
`sge/examples/tag/` is the product's own example of it on one node.

## How to run it

The quoted half needs only the two test suites, and no database:

```sh
cd sge && cargo test dbm_zip
cd sge && cargo test dbm_git
cd yt-cluster && cargo test -p ytserv a_rolls_source_is_zip_then_git_then_a_folder
```

The git tests need the `git` binary and no network: their fixture builds a
repository in a scratch directory and reaches it over `file://`.

The four runs against a database:

```sh
# fill the four connection lines in dir.cfg, git.cfg, zip.cfg and both.cfg
sh run.sh
psql -c 'drop table three_sources, sge_history'
rm -rf out
```

`run.sh` prints the script's own md5 first, then runs `sge migrate` four
times - folder, a `file://` repository it builds in `out/`, an archive it
builds with sorted entries and one fixed time, and finally the pair - reading
the whole of `sge_history` for version `9.0` back after each.

## What to look for when it is run

- **`script_tag` down the four reads, and `checksum` across them.** Three
  different tags, one checksum. If the checksum moves between runs, the
  archive or the repository is not holding the file this directory holds, and
  nothing else in the output means anything.
- **The tag from `git.cfg` against the commit `run.sh` printed.** Twelve hex
  digits of it. A single-node run records the short commit; a roll pins the
  whole one, which is chapter 11's and `ex/p2/09-git-source/`'s.
- **Run 4's exit code and the seconds beside it.** `run.sh` prints both.
  SGE-E601 and a time under a second is the refusal happening before any
  resolver call. A run that takes tens of seconds and then fails has reached
  the network, which would mean the precedence was consulted too late.
- **`out/zip-tmp/` after run 3.** Empty. The unpacked directory is removed
  when the run ends, completed or failed - `ZipSource`'s `Drop`, **shipped**,
  and the end of `a_zip_is_unpacked_for_the_run_and_removed_after`.
- **`out/git-cache/`, which is not empty.** A clone is kept between runs on
  purpose, and a second `migrate` fetches into it rather than cloning again.
  What is *not* kept is anything edited inside it: the checkout is `reset
  --hard` then `clean -fdx`.

## What it cannot show

- **Nothing in this directory was run against a database.** The four
  outcomes above are the tests', quoted by name. `run.sh` has not been
  executed, and no transcript of it appears here.
- **A repository over the network.** `run.sh` uses `file://` for the same
  reason sge's own tests do: it is the same clone, fetch and checkout with no
  credential, no host key and no proxy in the way. What that leaves untested
  is the whole of the credential handling - ssh `BatchMode`, the credential
  file passed as a path, the redaction of a user part from the log - which is
  covered by its own unit checks and by no example here.
- **The cluster's half of the precedence, run.** `source_of` is quoted and
  its unit test is cited; the fixture's W11 is cited at its line. Neither was
  run here, and this machine has no cluster to run them on.
- **Which source an operator should use.** The chapter's answer is the
  fourth shape, a folder on the origin, and that is
  `ex/p2/09-folder-tag/`'s subject rather than this one's.
- **What a source costs.** No timing appears in any document read for the
  chapter: not a clone, not an unpack, not a transfer. A reader asking how
  long a 200 MB archive takes to reach six nodes gets no answer from this
  directory or from the chapter.

## Source

`sge/src/dbm_zip.rs`: the module header for the four configuration keys and
the tag's form; `materialize` for the empty-key early return and for
`cfg.insert(&"source_dir"...)`; `ZipSource`'s `Drop` for the removal. Its
tests `no_zip_leaves_source_dir_alone`,
`a_zip_is_unpacked_for_the_run_and_removed_after` and
`zip_and_git_together_are_refused` - **tested**. `sge/src/dbm_git.rs`:
`materialize` and `point` for the substitution, the module header for why sge
shells out to `git`; its tests `no_git_source_is_the_directory_source` and
`source_dir_is_pointed_into_the_checkout` - **tested**.
`sge/.github/workflows/coverage.yml` runs the whole `cargo test` on every push
and pull request, which is what makes those answers quotable.
`sge/locales/zip.yml` for SGE-E601's words, and `sge/locales/git.yml` for the
git codes; `sge/src/dbm_log.rs` `hash_md5` for the script checksum's encoding
and `StatementLog::new` for `script_tag`'s precedence - **shipped**.
`sge/README.md`, *Git as a script source* and *A zip archive as a script
source*, for the two key tables as the tool documents them; `sge/version.md`
line 1 for 2.6.0. `sge/examples/tag/` for the explicit override.

`yt-cluster/ytserv/src/state/sge_worker.rs`: `source_of` for the cluster's
precedence, quoted above; `sge_zip_ready` for `source_git` being emptied on a
zip roll; `sge_note_archive` for the roll row's hex checksum and byte size -
all **shipped**. `yt-cluster/ytserv/src/state/sge_worker_test.rs`
`a_rolls_source_is_zip_then_git_then_a_folder` - **tested**, in the nightly
(`yt-cluster-lite/tests/nightly/nightly.sh`, `s_unit`: `cargo test --workspace` in
`yt-cluster`), not in a per-push workflow. `yt-cluster/sge_worker.md`
section 3 for the precedence in prose - "One source, first found wins" - and
for the sentence that this directory is the test of: a zip beside git is the
zip because the worker leaves git out.

`yt-cluster-lite/tests/topology/38_sge_worker.sh` line 463 for the roll configured
with an archive beside an unreachable URL, and W11 for its outcome -
**tested**, on the six-node fixture `env.sh` defines, PolyForm Noncommercial
and public. RFC 2606 for `example.invalid` resolving nowhere - **external**.
Chapter 2.01 for the checksum's encoding and `ex/p2/01-checksum-clear/` for
its four pinned values; chapter 2.03 for the history row this one adds
provenance to; `ex/p2/09-row-check/` for the roll row's three columns.
