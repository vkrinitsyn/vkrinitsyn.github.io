# 09-git-source - a branch that moves while the roll is running

**Class: Verified** - the repository `origin.sh` builds is W13's, and the
assertions quoted below are read out of
`yt-cluster-lite/tests/topology/38_sge_worker.sh` (the W13 group, lines 531 to
559) and out of eleven named unit tests in `sge/src/dbm_git.rs`. The sge half
runs in that repository's own public workflow on every push, `cargo test`
under `sge/.github/workflows/coverage.yml`, and needs no network: its fixture
builds a repository in a scratch directory and reaches it over `file://`, as
`origin.sh` does. The fixture half runs in the cluster's nightly,
`yt-cluster-lite/tests/nightly/nightly.sh` stage `s_topology`, on the six-node
topology `topology/env.sh` defines. The three files here - `origin.sh`,
`roll.sql`, `move.sh` - are that sequence written out for an operator and
**were not run**: no output of theirs is shown below.
**Requires:** for the quoted half, nothing but the two suites. For the three
files: a running cluster with the sge worker configured, the `git` binary on
every node, and shell access on the node the roll starts from. `sge.cfg` on
its own needs the `sge` binary, `git`, `psql` and a PostgreSQL. The authoring
machine has none of those, and git was deliberately not run on it.

**Chapter:** 2.09, *Where scripts come from*
**Supports:** the section *The revision is the record, and it is fixed before
the first node runs* - that the resolved commit is what the history records,
that it is resolved once by the origin before any node runs, that a node finds
a commit on a non-default branch, and that a branch moving mid-roll therefore
cannot change what rolls.

## What it shows

Three steps and one assertion.

1. `origin.sh` builds a repository whose default branch holds no script and
   whose scripts are on a branch called `rel`.
2. `roll.sql` writes the source as two configuration rows and then one
   `yt:roll` row.
3. `move.sh` commits a second script onto `rel` while the roll is still
   going, and re-ships the repository to every node.

Then: every node's row names the same whole commit, the first script's column
is in the schema and the second script's is not.

**Why the default branch holds nothing.** This is the shape's one trick. A
roll that quietly fell back to the remote's default branch would apply no
script at all and look like a success. Put a script on `main` instead and that
failure is invisible; leave `main` empty and it is a missing column. The
fixture does the same, with `printf 'not a script\n' > "$R/README"`.

**Resolved once, by the origin, before anything runs.** The worker asks sge
for the commit before the roll starts:

```rust
Source::Git => {
    let cfg = self.sge_cfg(&SgeRoll::default(), true).await?;
    let log = self.log.clone();
    tokio::task::spawn_blocking(move || sge::dbm_yt::resolve_git(&cfg, &log))
        .await.map_err(|e| e.to_string())??.unwrap_or_default()
}
```

`sge_source_tag` in `yt-cluster/ytserv/src/state/sge_worker.rs`, whose own
doc comment says it: "What a roll starting here deploys, known before it
starts". `resolve_git` is three lines in `sge/src/dbm_yt.rs` and returns
`materialize(...).map(|g| g.commit)` - the whole commit, not the short form.
**Shipped**, both.

**Why a node can find it.** The commit is on `rel`, and a node's clone is
shallow by default - `--depth 1` implies `--single-branch`, so a fresh clone
holds the remote's HEAD alone and does not have `rel` in it. `fetch` in
`sge/src/dbm_git.rs` handles that in two moves: fetch the thing asked for and
read `FETCH_HEAD^{commit}`, and failing that unshallow once and fetch every
branch, `+refs/heads/*:refs/remotes/origin/*`, before verifying the commit is
in the history now. **Shipped**, with the comment that says what the second
move costs: "Deepening is the documented recovery and costs bandwidth, not
correctness".

That is also its reach. The commit has to be on a branch of that repository:

| asked for | found | the test |
|---|---|---|
| a branch, a tag, a whole sha | yes, on a fresh clone and on a cached one | `a_branch_a_tag_and_a_sha_pin_the_checkout` |
| an abbreviated sha | yes, by deepening once | `a_short_sha_is_found_by_deepening_the_clone` |
| a commit of a non-default branch, whole or abbreviated | yes | `a_commit_of_another_branch_is_found` |
| a ref that is nowhere - a typo | no: the run fails, SGE-E511 | `a_ref_that_is_nowhere_fails_the_run` |
| a pull request's head from a fork | no - it is on no branch of this repository | nothing asserts it |

The first four are **tested**, each over `file://`. The last row is
**derived** from `fetch`'s two moves and is stated in no source: both of them
look in that repository, so a commit that exists only in a fork is not
reachable by either. Chapter 11 has the CI's side of that.

**The typo row is the one worth pausing on.** The test
`a_ref_that_is_nowhere_fails_the_run` asserts the failure twice - once into a
fresh clone and once into a clone that already has the remote's default branch
in it:

```rust
let e = materialize(&typo, &log()).expect_err("a fresh clone: refused");
assert!(e.starts_with("SGE-E511 ") && e.contains("'mian'"), "{}", e);
materialize(&cfg(&o, &cache, &[]), &log()).unwrap().unwrap();
let e = materialize(&typo, &log()).expect_err("a cached clone: refused");
```

The second half is the interesting one. A cached clone *has* a usable commit
sitting in it, and the easy bug is to deploy that when the requested ref
cannot be found. It fails instead. **Tested.**

**What the row holds, and in what form.** A single-node run records the short
commit: `remember(g)` calls `remember_tag(g.short())`, and `short()` is twelve
hex digits. A roll pins the whole one, and `row_commit` refuses anything else:

```rust
let c = "3fa9c1e0123456789abcdef0123456789abcdef0";
assert_eq!(row_commit(c, &Source::Git).unwrap(), c);
assert!(row_commit(&"a".repeat(64), &Source::Git).is_ok(), "sha256 repositories");
for bad in ["3fa9c1e", "main", "--upload-pack=x", "zip:a.zip@0123456789ab", &c[..39]] {
    assert!(row_commit(bad, &Source::Git).is_err(), "{}", bad);
}
assert!(row_commit(c, &Source::Zip("/a.zip".into())).unwrap_err().contains("not git"));
```

`a_row_names_a_whole_commit_of_git` in
`yt-cluster/ytserv/src/state/sge_worker_test.rs` - **tested**, in the
nightly. Four things in nine lines: 40 hex digits or 64 for a sha256
repository, nothing shorter, a branch name is not a commit, a string that
reads as a git option is not a commit, and a commit is refused outright when
the source is not git. `roll.sql`'s step 4 asserts the same shape from SQL,
`script_tag ~ '^[0-9a-f]{40}$'`.

**The cluster assertion, whole.** W13 is the strongest **tested** claim in the
chapter, and it is three lines of the fixture:

| assertion | what it settles |
|---|---|
| `check "W13b the commit resolved before the roll on every node, not the branch's next" "1:0" ...` | `g1` present, `g2` absent: the roll applied the commit it pinned and not the one the branch moved to |
| `check "W13c every row that commit" "$first" "$tags"` where `tags` is every node's `script_tag`, `sort -u` | one value across all six rows, and it is the first commit |
| `same_schema W13` | every node's `sw_t` has the same columns in the same order |

The order the fixture does it in is the part that cannot be left out: it waits
for the origin's `yt:done`, *then* commits the second script and re-ships the
repository to every node, *then* waits for the rest. A node that resolved
`rel` for itself when its turn came would find the second commit and take the
second script, and W13b would read `1:1`.

**Why `sort -u` across six rows is the right check.** Each node's
`sge_history` holds that node's part only - `yt-cluster/sge_worker.md`
section 7 states it, and `yt_sge_rows()` confirms it in code: it reads
`FROM {schema}.{table}` on the node it runs on. So there is no single query
that answers for the cluster, and the fixture's loop over nodes is not
laziness. `ex/p2/09-row-check/` is that loop as an operator's tool.

**And the cache is sge's.** Two behaviours an operator meets rather than
reads about. A cache whose `origin` is a different repository is re-cloned,
not reused - `a_cache_of_another_origin_is_cloned_again`, **tested**, with
the module's reason beside it: "silently deploying from a clone of a different
repository is the worst outcome available here". And the checkout is `reset
--hard` then `clean -qfdx`, so a file left inside the cache by hand is gone -
`a_later_run_deploys_what_the_remote_has_now` writes `stray.sql` into the
checkout and asserts it is not there after the next run. **Tested.**

## How to run it

The quoted half needs only the two suites, and no database:

```sh
cd sge && cargo test dbm_git
cd yt-cluster && cargo test -p ytserv a_row_names_a_whole_commit_of_git
cd yt-cluster-lite/tests/topology && ./38_sge_worker.sh      # needs the fixture
```

The three files, on a running cluster, in this order:

```sh
# on every node, or on a share every node can read:
sh origin.sh /tmp/sge_wg

# on the node the roll starts from:
psql -v repo=/tmp/sge_wg/repo -f roll.sql           # steps 2 and 2b

# while the roll is going, after the first node says yt:done:
sh move.sh /tmp/sge_wg                              # step 3

# when it is over, on EVERY node, and compare the answers:
psql -v repo=/tmp/sge_wg/repo -f roll.sql           # step 4 only
```

`roll.sql` is one file with its steps marked; run it whole for steps 2 and 2b
and read only the last two queries for step 4. The fixture ships the
repository to each node with `tar` into a `.new` directory and then a `mv`,
"beside it, then moved in: a node whose turn it is must not find it half
there" - which is worth copying if the nodes read local copies rather than
one share.

To follow it while it runs, on any node:

```sh
psql -c "select yt_info('E')"      # JSON; the sge row says rolling, idle or halted
```

## What to look for when it is run

- **`script_tag` on every node's row, compared.** One value, 40 hex digits.
  Not 12: a short commit means a single-node `migrate` wrote that row and not
  a roll.
- **`g1` present and `g2` absent, on every node.** The second column is the
  whole point. If `g2` is anywhere, a node resolved the branch for itself.
- **The two columns together, per node, not summed.** Six nodes each missing
  a different column would also sum to the right counts. `same_schema`'s form
  is the safe one: `string_agg(column_name || ':' || data_type, ',' order by
  ordinal_position)`, compared across nodes.
- **What a second roll of the same version does.** Start one from the moved
  branch and the refusal is the interesting answer, not the deployment. That
  is W27's subject and chapter 13's, not this directory's.
- **A node's clone, after the roll.** `<fs_dir>/sge-git/`, named after the
  URL with its user part stripped - readable, so an operator can tell which
  repository a directory belongs to without running anything
  (`cache_names_are_readable_and_collision_free`, **tested**).

## What it cannot show

- **Nothing here was run.** Not the three files, and not git itself: the
  authoring machine was deliberately kept out of any git invocation for this
  directory. Every outcome above is a quoted assertion from one of the two
  suites, with its test name.
- **A repository over the network.** `file://` is the same clone, fetch and
  checkout with no credential, host key or proxy in the way, which is why both
  suites use it. What that leaves unexercised here is the whole credential
  path: ssh `BatchMode=yes` so a missing or passphrase-protected key fails
  rather than hanging (`ssh_never_waits_for_a_passphrase_nobody_can_type`), a
  deploy key offered alone (`a_deploy_key_is_offered_alone`), a credential
  file reaching git as a path rather than a token in an argument list
  (`a_credential_file_is_passed_by_path`), a user part kept out of the log and
  out of the cache directory's name
  (`credentials_in_a_url_reach_neither_logs_nor_the_cache_dir`), and a URL or
  a ref beginning with a dash refused
  (`a_url_that_looks_like_a_flag_is_refused`,
  `a_ref_that_reads_as_an_option_is_refused`). All **tested**, none of them
  with a file in this directory.
- **What an operator is to do about those credential files.** Owner, mode,
  placement, rotation, and a node that joins the cluster later without the
  file: none of that is in any source read for the chapter, and no example
  can invent it. The node key's own mode is stated in
  `yt-cluster/secrets.md`, which is the comparison these files lack.
- **A pull request's head from a fork.** The derived row in the table above
  has no test behind it, here or anywhere.
- **What a roll does when a node lacks `git`.** The failure shape is not
  stated in any source, and nothing here provokes it.
- **How long any of it takes.** No clone time, no fetch time, no transfer
  measurement appears in any document read for the chapter.

## Source

`sge/src/dbm_git.rs`: the module header for why sge shells out to `git` and
for the seven configuration keys; `materialize` for the resolve, the origin
check and the sub-directory join; `fetch` for the two moves and the
unshallowing; `checkout` for `reset --hard` and `clean -qfdx`;
`GitSource::short` for the twelve digits - **shipped**. Its tests
`a_repository_is_cloned_at_its_head`,
`a_later_run_deploys_what_the_remote_has_now`,
`a_branch_a_tag_and_a_sha_pin_the_checkout`,
`a_short_sha_is_found_by_deepening_the_clone`,
`a_commit_of_another_branch_is_found`, `a_ref_that_is_nowhere_fails_the_run`,
`a_cache_of_another_origin_is_cloned_again`,
`source_dir_is_pointed_into_the_checkout`,
`cache_names_are_readable_and_collision_free`,
`a_credential_file_is_passed_by_path` and
`a_ref_that_reads_as_an_option_is_refused` - **tested**, all over `file://`
and none needing a network. `sge/src/dbm_yt.rs` `resolve_git` for the three
lines the worker calls. `sge/locales/git.yml` for SGE-E511's words.
`sge/.github/workflows/coverage.yml` for the whole `cargo test` on every push
and pull request.

`yt-cluster/ytserv/src/state/sge_worker.rs`: `sge_source_tag` for the resolve
before the roll, quoted above, and `sge_row_tag` for a CI's commit being
fetched and checked at the same point rather than at the first node's run;
`yt_sge_rows()` in `ci_sql` for the history being read on the node it runs on
- **shipped**. `yt-cluster/ytserv/src/state/sge_worker_test.rs`
`a_row_names_a_whole_commit_of_git` and `only_a_commit_is_a_ref` -
**tested**, in the nightly (`yt-cluster-lite/tests/nightly/nightly.sh`, `s_unit`:
`cargo test --workspace` in `yt-cluster`). `yt-cluster/sge_worker.md`
section 3, *From git*, for "One revision per roll" and the two cache
behaviours in prose; section 7 for each node's history holding that node's
part only; section 2 for the credential rules.

`yt-cluster-lite/tests/topology/38_sge_worker.sh`, lines 531 to 559, for the W13
group: the repository's shape, `ship_repo`'s `.new`-then-`mv`, the commit
taken before the branch moves, and W13b and W13c as quoted - **tested**, on
the six-node fixture `topology/env.sh` defines, PolyForm Noncommercial and
public, run by `nightly/nightly.sh` stage `s_topology`.
`yt-cluster-lite/tests/it_init.sql` is the reference for the configuration rows a
fresh node needs before any of this.

Chapter 2.09 for the argument; chapter 11 for a CI's commit, the plan and the
approval that ties it to the roll; chapter 13 for the roll itself and chapter
14 for recovering one that halted. `ex/p2/09-row-check/` for the per-node
read-back as a tool, and `ex/p2/09-three-sources/` for the precedence that
decides whether this source is consulted at all.
