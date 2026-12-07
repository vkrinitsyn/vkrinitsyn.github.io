# 02-purging-a-node - `ytctl --purge`, then `DROP EXTENSION` in every database

**Class: Verified** - the test lines below are suite S16's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-07 00:00 to 00:03 UTC,
three `dbinvent/yt` 1.21.11 nodes), read in `target/suites/s16.log` under
the `yui` tree on lab3. The tree run was `8a808fd` with uncommitted changes,
committed as `263e232`; the published 0.4.1 (`f1f521f`) differs from it
only in a workflow file. The statements are quoted from
`src/ytc/purge_api.rs` at `f1f521f`. Nothing was run on the authoring
machine.
**Requires:** to read: nothing. To run: `tests/run.sh s16` on the lab's
docker host. The suite ends its cluster, so it runs its purges last.

**Chapter:** 5.02, *`ytctl`: the console installer and operator*
**Supports:** the section *Purging: `ytctl --purge`, then the databases* -
the three steps, the node dropped from `yui` only when they succeed, the
cluster dropped only when every node went cleanly, and who may.

## What it shows

One request, no body:

```
POST /c/purge/{cid}/{node}
```

and what `yui` sends for it, step by step:

```sql
-- "PostgreSQL directories", on the node's PostgreSQL
SELECT name, setting FROM pg_config WHERE name IN ('PKGLIBDIR', 'SHAREDIR')
```

```sh
# "ytctl --purge", over the node's SSH; no sudo when the SSH user is root
sudo -n ytctl --purge '<PKGLIBDIR>:<SHAREDIR>/extension'
```

```sql
-- "DROP EXTENSION yt_cluster", on the node's server
SELECT datname FROM pg_database WHERE datallowconn AND NOT datistemplate
-- then, in each of those databases:
SELECT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'yt_cluster')
DROP EXTENSION IF EXISTS yt_cluster CASCADE      -- where it is there
```

The answer lists each step with its `success`. Test `c1` purges node `n3`
of three and asserts the step names, in order:

```
["PostgreSQL directories", "ytctl --purge", "DROP EXTENSION yt_cluster", "Drop the node from yui"]
```

then that the extension is gone from both of `n3`'s databases (`app` and
`postgres`), that `n3` is no longer in `/c/stat/{cid}`, and that a second
purge of it is 400. Test `c2` posts `POST /c/purge/{cid}` for the two nodes
left, finds both extensions gone, and finds the cluster gone from `yui`.

## The run

```
running 6 tests
test a1_only_an_admin_of_the_cluster_pauses_resumes_or_purges ... ok
test b1_a_node_pause_writes_the_leaders_row_and_answers_the_state ... ok
test b2_a_cluster_pause_writes_every_nodes_row ... ok
test b3_a_paused_node_reports_paused_and_resumes ... ignored, yt 1.21.11: ytserv does not act on node_run (yt finding, S16)
test c1_a_node_is_purged ... ok
test c2_the_cluster_is_purged ... ok

test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 202.59s
```

The fixture line before it is cut. `b3` is the pause chapter 01 mentions;
it is ignored because the node does not act on the row, which is the
cluster's finding and not `yui`'s.

## What to look for

- **`yui`'s own step.** The third step is not `ytctl`'s: `ytctl --purge`
  leaves the databases alone, so `yui` drops the extension itself, in every
  database of the server that allows connections.
- **The server's directories, not the host's `pg_config`.** The first step
  asks PostgreSQL where it keeps its libraries, because the `pg_config` on
  the host's path may be another major version's.
- **No confirmation.** One POST with no body does all of it; `a1` is the
  only guard - Root, or an Admin listing the cluster.

## What it cannot show

- **A failed step.** Every step succeeds in this run; that a node stays in
  `yui` when one fails is read from the code, not exercised.
- **A dry run.** There is none to show.

## Source

`tests/pause_purge_test.rs` and `tests/suites/s16.sh`; `src/ytc/purge_api.rs`
(`yui`, MIT, at `f1f521f`); the lab run's `target/suites/s16.log`.
