# 09-row-check - the same checksum on every node's row is the same scripts

**Class: Verified** - the query in `row_check.sql` and the loop in `rows.sh`
are the topology fixture's `row_note` and `each_row_says`, lifted from
`yt-cluster-lite/tests/topology/38_sge_worker.sh` lines 448 to 453 and quoted at
the top of each file, and the five assertions below are that fixture's, read
out of the W11, W12 and W13 groups. It runs in the cluster's nightly,
`yt-cluster-lite/tests/nightly/nightly.sh` stage `s_topology`, on the six-node
topology `topology/env.sh` defines. Nothing in this directory **was run**:
there is no cluster on the authoring machine, so no output of `rows.sh`,
`row_check.sql` or `decoy.sh` is shown anywhere below.
**Requires:** for the quoted half, nothing - it is read out of the fixture.
For `row_check.sql` and `rows.sh`: `psql`, a running cluster whose sge worker
has finished a roll, and the node addresses in the environment - `rows.sh`
refuses to guess them. For `decoy.sh`: additionally shell access to two nodes,
`python3`, and the `sge` binary on one of them. Both read only, except
`decoy.sh`'s second experiment, which deliberately writes to one node.

**Chapter:** 2.09, *Where scripts come from*
**Supports:** the section *The row is the record: `script_tag`, `checksum`,
`size`* - that the three columns are what every mechanism in the chapter
exists to make answerable, and the one sentence an operator can use: the same
`checksum` on every node's row is the same scripts.

## What it shows

One query, asked of every node, and what it answers in three cases: a roll
that agreed, a decoy that did not make it disagree, and the one thing found
that does.

**It is not one query against the cluster, and that is worth stating first.**
Each node's `sge_history` holds that node's part only. Section 7 of
`yt-cluster/sge_worker.md` says it in those words, and the code agrees: the
CI's reader function is

```sql
CREATE OR REPLACE FUNCTION {schema}.yt_sge_rows()
RETURNS TABLE (id int, source text, target text, version text, msg text, script_tag text, executed_on timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $yt_sge$
	SELECT id::int, source::text, coalesce(target, '')::text, version::text, msg::text, script_tag::text, executed_on::timestamptz
	FROM {schema}.{table} WHERE msg LIKE 'yt:%'
$yt_sge$;
```

`ci_sql` in `yt-cluster/ytserv/src/state/sge_worker.rs`, **shipped** - one
table, on the node it runs on, and `checksum` and `size` are not even among
its columns. So the operator's check is one query run in a loop, which is
exactly the shape the fixture uses, and `rows.sh` is that loop. A reader
expecting a single cluster-wide `select` will not find one, here or in the
product.

**The three columns, and what fills each.**

| column | holds | written by |
|---|---|---|
| `script_tag` | `zip:<name>@<md5, 12 hex digits>`, or the whole commit | the worker, before the roll starts |
| `checksum` | the archive's whole md5, 32 hex digits | `sge_note_archive`, after the node's run |
| `size` | the archive's bytes - what was transferred | the same |

`sge_note_archive` is one statement and the whole of the claim rests on it:

```rust
let size = std::fs::metadata(&path).map_err(...)?.len() as i64;
Ok((file_md5(&path)?, size))
...
let sql = format!("update {} set checksum = $1, size = $2 where id = $3", hist);
```

**Shipped**, `yt-cluster/ytserv/src/state/sge_worker.rs`, with its own doc
comment stating the sentence: "the same md5 on every node's row is the same
scripts". The `path` it measures is the node's own copy under
`<fs_dir>/sge-zip/<md5>/<name>`, not the operator's `source_zip` path - so the
size is what that node actually received.

**Two things this overwrites, and a reader should know which row is which.**
A *script* row's `checksum` is the base64 of that script's own MD5, 24
characters, written by `StatementLog` (`hash_md5` in `sge/src/dbm_log.rs`,
**shipped**; `ex/p2/01-checksum-clear/` recomputes its pinned values). A
*roll* row's `checksum` is 32 hex characters of the archive's MD5. They are
never compared with each other, and `row_check.sql`'s third query tells them
apart by length, which is the cheapest way to catch a query aimed at the wrong
row.

**A git roll leaves those two columns alone.** There is no archive to measure,
so `sge_note_archive` is not called and `checksum` and `size` stay whatever
the run put there. W13c therefore compares `script_tag` alone:

```sh
tags="$(for n in "${NODES[@]}"; do q "$n" "select script_tag from $HIST
  where target = '$(node_uuid "$n")' and version = '41.0'
  order by id desc limit 1"; done | sort -u)"
check "W13c every row that commit" "$first" "$tags"
```

So the chapter's sentence - the same `checksum` on every node's row is the
same scripts - is an archive sentence. For git the equivalent is the same
`script_tag`, one whole commit. `row_check.sql`'s third query names which case
a row is in before it says anything about agreement.

**The five assertions, and what each adds.** The fixture computes the expected
tag, md5 and byte count from the archive it built, then asserts every node's
row reports exactly those three:

| assertion | the case | what it adds |
|---|---|---|
| W11d | a plain zip roll | the base case: `zip:rel.zip@<12>` and the whole md5 and the exact byte count, on all six rows |
| W11h | a re-roll with a decoy archive at the operator's path on a peer | the decoy changed nothing: still one value |
| W11k | the roll whose origin was killed while holding the archive | the nodes that finished from a copy report the same three values as the origin did |
| W12d | a folder | tag only, and in its folder form: one line beginning `zip:sge_w.zip@` across all six, `sort -u` giving exactly one |
| W13c | git | tag only, and it is the commit resolved before the roll |

**Tested**, all five. W11k is the one that makes the other four worth having:
the archive the remaining nodes measured came from each other rather than from
the origin, and it still measures the same. A fan-out that corrupted a copy
would show up as a differing `checksum` on the nodes that pulled from a peer,
which is precisely what that assertion rules out.

**The decoy result is a negative, and the more useful half.** W11f and W11g
plant a different archive at the path the operator named, on a node that is
not the origin, and then roll. The rows do not differ. Nothing on a non-origin
node reads that path: the archive travels from the origin and lands under
`<fs_dir>/sge-zip/`, so a file sitting at `source_zip` on a peer is simply
never opened. W11e asserts the other half of it - nothing is written at the
operator's path on a node that was not the origin, so the peer's own file is
still the decoy, untouched. `decoy.sh`'s first experiment is that, and its
expected answer is *one value*.

**So what makes the query disagree?** `decoy.sh`'s second experiment, and it
is **derived** rather than tested: nothing in either repository produces a
disagreeing state. Run `sge` by hand on one node, outside the roll, from an
archive of its own. sge writes its own rows with its own tag, and nothing
overwrites `checksum` and `size` with an archive's, because `sge_note_archive`
belongs to the worker and the worker was not involved. That node's row for the
version it applied then names a different archive, or names one in a different
form, from every other node's - and `rows.sh` prints more than one distinct
line and names it. That is the case the query exists for, and it has no test
behind it in any repository read for the chapter.

## How to run it

The quoted half needs only the fixture, read:

```sh
sed -n '448,453p' yt-cluster-lite/tests/topology/38_sge_worker.sh   # row_note, each_row_says
sed -n '460,559p' yt-cluster-lite/tests/topology/38_sge_worker.sh   # W11, W12, W13
```

And run, which needs the six-node fixture:

```sh
cd yt-cluster-lite/tests/topology && ./38_sge_worker.sh
```

The operator's check, after any roll:

```sh
export NODES="host1 host2 host3 host4 host5 host6"
export PGUSER=... PGDATABASE=...
sh rows.sh 20.0
```

One node at a time, for the whole row rather than the one line:

```sh
psql -h host1 -v ver=20.0 -f row_check.sql
```

The two experiments:

```sh
export ORIGIN=host1 PEER=host2
sh decoy.sh                      # prints the two archives' md5s and the steps
```

`decoy.sh` plants the files, writes the configuration rows and the `yt:roll`
row, and then stops and tells you what to assert: it does not wait for the
roll, because a roll has no deadline and waiting is the fixture's job rather
than an operator's.

## What to look for when it is run

- **The count of distinct lines, before any of the values.** One line is the
  answer. `rows.sh` prints that count first for that reason.
- **The twelve digits in the tag against the first twelve of the checksum.**
  `row_check.sql`'s `tag_matches_checksum` column. They come from the same
  md5, computed in two different places - `zip_tag` before the roll and
  `file_md5` after the node's run - so a mismatch means the node ran one
  archive and measured another.
- **`size` on the origin's row against the others'.** The chapter's table
  says the origin's "says what it sent". All six should agree, because all six
  measure a file with the same md5; a differing size with an agreeing checksum
  would be a contradiction worth reporting rather than explaining.
- **The length of `checksum`.** 32 means an archive. 24 means a script row
  was read instead, and the query is aimed at the wrong thing. Empty means a
  git roll or a plain directory.
- **A 12-digit `script_tag`.** That is sge's single-node short form, so a
  roll row holding one was written by a hand-run `migrate` and not by the
  worker. `row_check.sql` says so in words.
- **The operator's row, last.** `yt:done` on the row with no target means
  every node finished. The three columns agreeing on a roll that *halted* is
  not the same statement: it says the nodes that ran agree, not that the
  cluster is finished.
- **In experiment 1, the peer's file at the operator's path after the
  roll.** Still the decoy, byte for byte. That is W11e, and it is the thing
  that makes the "other nodes need nothing at that path" rule checkable.

## What it cannot show

- **Nothing here was run.** No cluster on the authoring machine, so no
  transcript of `rows.sh`, `row_check.sql` or `decoy.sh` appears. The five
  assertions are the fixture's, quoted with their labels; the query is the
  fixture's own, quoted at the top of the two files that use it.
- **A disagreeing set of rows, from anything the product does.** The one
  construction found is a hand-run `sge` outside the roll, and it is derived.
  The fixture's own decoy case deliberately produces agreement, which means
  the negative half of this query is the least evidenced thing in the
  directory.
- **What an agreeing md5 proves.** That every node ran the same bytes under
  accident or corruption. Not that someone able to choose the bytes could not
  make two archives agree: md5 is a tag here and not a trust boundary, and
  nothing in the product signs a script archive. Whether md5 is deliberate is
  one of the chapter's open questions.
- **That the schemas agree.** They are a different question with a different
  check. Three agreeing columns say the same archive reached every node; what
  each node's database then looks like is the snapshot and dump comparison,
  W19 to W21 and W25, which belongs to chapter 14 and to
  `ex/p2/08-two-databases-one-text/`. A node that ran the same scripts
  against a schema that was already different ends up different, and this
  query will not say so.
- **The transfer that produced those bytes.** No time, no throughput, no
  observed archive size from the nightly, and no bound on concurrent pulls
  per node appears in any source read for the chapter. W11k proves the
  fan-out delivers the same bytes; nothing says how fast, or how many pulls a
  node will serve at once.
- **Retention.** How long these rows are kept, and what an operator does with
  a history table that has a year of rolls in it, is on the subsystem's own
  unsolved list in `yt-cluster/rdbm.md` and is nowhere in this directory.

## Source

`yt-cluster-lite/tests/topology/38_sge_worker.sh`: lines 448 to 453 for `row_note`
and `each_row_says`, lifted into `row_check.sql` and `rows.sh` and quoted at
the top of each; lines 460 to 511 for W11 and its assertions W11d, W11e, W11f,
W11g, W11h, W11i, W11j and W11k; lines 513 to 529 for W12d; lines 531 to 559
for W13c - **tested**, on the six-node fixture `topology/env.sh` defines,
PolyForm Noncommercial and public, run by `nightly/nightly.sh` stage
`s_topology`. `yt-cluster-lite/tests/it_init.sql` for the configuration rows a
fresh node needs before any of it.

`yt-cluster/ytserv/src/state/sge_worker.rs`: `sge_note_archive` for the one
`update` and its doc comment, quoted above; `sge_zip_dir` and `ZIP_STORE` for
`<fs_dir>/sge-zip`; `sge_zip_ready` for the node's copy being what is
measured; `zip_tag` for the tag computed before the roll; `ci_sql`'s
`yt_sge_rows()` for the history being read on the node it runs on, quoted
above - all **shipped**. `yt-cluster/sge_worker.md` section 3 for the three
columns as a table and for the sentence "The same `checksum` on every node's
row is the same scripts"; section 7 for each node's history holding that
node's part only, and for the `msg` values the operator's row carries;
section 5 for the notification message's `commit` field, which carries the
same value and is chapter 13's surface.

`sge/src/hl_table.yaml` for the history table's columns, `size` among them
with a default of 0; `sge/src/dbm_log.rs` `hash_md5` for a script row's
base64 checksum and `StatementLog::instance` for `size` being the script
file's length on a single-node run - **shipped**, and the reason
`row_check.sql` distinguishes the two rows by length.
`ex/p2/01-checksum-clear/` for that encoding recomputed.

`yt-cluster/rdbm.md`, headed "Analysis only - nothing here is implemented",
for the content-addressed archive store that would make a manifest digest
signable, and for the gap list that records archives as unsigned and retention
as unsolved - **design**, and not built.

Chapter 2.09 for the argument; chapter 2.03 for the history row this one adds
provenance to; chapter 13 for the roll and the notification, chapter 14 for
reading state back and recovering a roll that halted.
`ex/p2/09-three-sources/` for the script row this one is not;
`ex/p2/09-folder-tag/` and `ex/p2/09-zip-refusals/` for where the archive and
its md5 come from.
