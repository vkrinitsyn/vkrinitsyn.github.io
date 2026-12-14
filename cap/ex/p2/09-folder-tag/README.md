# 09-folder-tag - two rolls of an unchanged folder, visibly the same scripts

**Class: Simulated** - `foldertag.py` is a self-contained program, standard
library only, no database, no sge binary and no cluster, run on the authoring
machine, and the output below is its real output. It is a model of
`zip_folder` in `yt-cluster/ytserv/src/state/sge_worker.rs`, transcribed by
hand from that function - the sorted walk, hidden files left out, a symlink
refused, deflate, and one fixed timestamp on every entry. The archives it
writes are **not** claimed to be byte-for-byte the archives sge builds: a
different zip writer puts its own fields in a local header. What is shown is
the property that makes a tag mean the files. The product's own check of the
same property is a named unit test, cited below.
**Requires:** Python 3 - nothing else, no network, and it leaves nothing
behind. It runs for about five seconds, because two of its waits are real.

**Chapter:** 2.09, *Where scripts come from*
**Supports:** the section *A folder is zipped deterministically, so the tag
means the files* - that the files are sorted and no timestamps are kept, that
the same files therefore produce the same archive and so the same md5, that
hidden files stay out so a checkout's `.git` does not travel, that a symlink
is refused, and that the archive is named after the folder.

## What it shows

One folder, zipped three times: twice with nothing changed and once after one
byte of one script is edited. Three tags side by side, and beside them the
same three builds with the files' own modification times kept, which is what
an ordinary archiver would do.

**The decision, all of it in one `options` value:**

```rust
let options = zip::write::SimpleFileOptions::default()
    .compression_method(zip::CompressionMethod::Deflated)
    .last_modified_time(zip::DateTime::default()).unix_permissions(0o644);
```

`zip_folder` in `yt-cluster/ytserv/src/state/sge_worker.rs`, whose own doc
comment states the consequence: "The same files make the same archive, by
their contents alone: no times." **Shipped.** Two more decisions sit beside
it - `folder_files` sorts each directory's entries with
`names.sort_by_key(|e| e.file_name())` before recursing, and the `.part` file
is renamed into `<store>/<md5>/<name>` only once its md5 is known, so a reader
of the store never sees a half-written archive under a tag.

**A tag is a function of the contents, and the right-hand column is the
control.** With times kept, three builds from the same files give three
different archives - and they differ between *runs* of this program too, not
only within one, which is visible by running it twice. With times dropped, the
first two builds agree and only the edit moves the tag.

**What stays out, and what it would have cost.** `folder_files` skips any
entry whose name begins with a dot, and the reason is in its own comment: "a
checkout's `.git`". Part 1 of the run below puts a remote URL with a token in
it into `.git/config` on purpose, so the exclusion is a visible thing rather
than a tidiness rule. A folder that is a git checkout - which is the ordinary
case for `source_dir` - would otherwise carry its whole object database to
every node, and the credential in its config with it.

**A symlink refuses the folder rather than being skipped.** `folder_files`
returns an error on the first one it meets. That is the asymmetry worth
noticing: a hidden file is passed over in silence, a symlink stops everything.
A symlink is the one entry whose contents depend on the node reading it, so an
archive carrying one would be the same bytes on six nodes meaning six
different things - which is exactly the agreement the chapter is about,
failing quietly. **Tested**:

```rust
std::os::unix::fs::symlink("/etc/passwd", src.join("V2_0__b.sql")).unwrap();
assert!(zip_folder(&src, &store, 1 << 20).unwrap_err().contains("symlink"));
assert!(!store.join("sql.zip.part").exists());
```

`a_folder_that_cannot_go_is_refused` in
`yt-cluster/ytserv/src/state/sge_worker_test.rs`. The last line is the one
that matters operationally: no `.part` file is left behind, so the next
attempt does not meet a stranger's leftovers.

**One correction to the chapter.** 2.09 says of the determinism: "The
determinism itself is **shipped** as stated rather than tested - the fixture
zips the folder once per roll, so no check compares two archives built from
the same files at different times." That is true of the topology fixture and
not true of the product: `a_folder_becomes_one_archive_by_its_contents` in
`sge_worker_test.rs` does exactly that comparison, and sleeps to make it mean
something.

```rust
let a = zip_folder(&src, &store, 1 << 20).unwrap();
...
assert_eq!(names, vec!["V1_0__a.sql", "sub/V2_0__b.sql"]);
std::thread::sleep(Duration::from_millis(1100)); // past a zip time's two seconds, were it kept
std::thread::sleep(Duration::from_millis(1100));
assert_eq!(zip_folder(&src, &store, 1 << 20).unwrap(), a);
std::fs::write(src.join("V1_0__a.sql"), "select 3;").unwrap();
let b = zip_folder(&src, &store, 1 << 20).unwrap();
assert_ne!(b, a);
assert!(!path.exists(), "only the latest is kept");
```

So the claim is **tested**, in the nightly
(`yt-cluster-lite/tests/nightly/nightly.sh`, stage `s_unit`: `cargo test
--workspace` in `yt-cluster`) rather than in a per-push workflow. Its fixture
folder is the folder `foldertag.py` builds - `V1_0__a.sql`,
`sub/V2_0__b.sql`, `.git/config` - because that is where the folder came from.
Four more things it settles: the archive is named `sql.zip` after the folder;
the entries come out in the order `["V1_0__a.sql", "sub/V2_0__b.sql"]`, a
sub-directory's file after the root's; `zip_tag` of the written file equals
the tag `zip_folder` returned, so a node asked for that tag finds that file;
and the previous archive is gone, because only the latest is kept.

**And the origin runs from the archive, not from the folder.** That is the
part that keeps this from being a special case. `sge_source_tag`'s
`Source::Folder` arm calls `zip_folder` and the roll proceeds on the tag it
returns, so the origin reads the same unpacked bytes every other node reads.
A folder is not a fourth source: it is an archive the origin built.
**Shipped.**

## `foldertag.py`, as run

```

==============================================================================
PART 1 - what travels out of the folder
==============================================================================

  the folder on disk
      V1_0__a.sql
      .git/config
      sub/V2_0__b.sql

  what the archive holds, in this order
      V1_0__a.sql
      sub/V2_0__b.sql

  The `.git` directory is not in the second list. That is the
  one rule with a reason an operator can feel: a checkout's
  `.git/config` is in the first list, and it holds the remote
  URL this fixture deliberately wrote a token into.

==============================================================================
PART 2 - the same files, zipped three times
==============================================================================

  waiting 2.2 s, longer than a zip timestamp's two-second
  granularity, then zipping the unchanged folder again
  waiting 2.2 s again, then editing one byte of one script

  build                    sge's tag: sorted, no times  times kept
  --------------------------------------------------------------------------
  first build              zip:sql.zip@8deeafa61170     eb9d06331fe7
  again, nothing changed   zip:sql.zip@8deeafa61170     a4c6e90785cd
  one byte edited          zip:sql.zip@a37f5aa88d3d     3e290e9f4a90
  --------------------------------------------------------------------------

  Read the two right-hand columns down. The middle column is
  the same for the first two builds and different for the
  third: the tag moved when and only when a script's bytes
  moved. The right-hand column moves on every build, from the
  same files - which is what a tag would be worth if the
  archive carried the files' own times.

  Two rolls of an unchanged folder are therefore visibly two
  rolls of the same scripts. That is the whole claim, and the
  one byte is what makes it a claim rather than a coincidence.

==============================================================================
PART 3 - a symlink in the folder, and what it costs
==============================================================================

  This machine will not make a symlink: A required privilege is not held by the client.
  So V3_0__c.sql is an ordinary file here and the walk is
  told to treat it as a symlink - a pretence, said out loud,
  which exercises the refusal branch and proves nothing
  about this machine. On a machine with symlinks the same
  run makes a real one and needs no pretence.

      refused, at V3_0__c.sql

  Not skipped - refused, and the whole folder with it. A
  symlink is the one entry whose contents depend on the
  node that reads it, so an archive carrying one would be
  the same bytes on six nodes meaning six different
  things. That is the agreement this chapter is about,
  failing quietly. A folder that cannot be zipped is said
  on the operator's row before any node is asked to do
  anything, so there is no half-rolled cluster to recover.

==============================================================================
PART 4 - the tag, and the three columns it is one of
==============================================================================

    the archive            sql.zip
    the first build's md5  8deeafa61170b28ce442b1fc14dc1bd0
    the third build's md5  a37f5aa88d3d27ffbef11e133d8a9d73

    script_tag             zip:sql.zip@8deeafa61170
    checksum               8deeafa61170b28ce442b1fc14dc1bd0
    size                   248 bytes

  The row carries all three. The tag is twelve hex digits, for
  a person to read; the checksum is the whole thirty-two, for a
  query to compare; the size is what was transferred. An
  operator reads the tag and compares the checksum.

all assertions passed

```

Everything in that output is the same on every run except the right-hand
column of part 2, which is the point of that column, and part 3's first line,
which is whatever this machine's own refusal said.

## How to run it

```sh
python3 foldertag.py                # needs nothing; about five seconds
python3 foldertag.py                # again, and compare the right column
```

Running it twice is worth the ten seconds. The tag column is identical
between the two runs and the times-kept column is different in every cell,
which is a stronger statement than either run makes on its own.

On a machine that will make a symlink, part 3 makes a real one and says so
instead of announcing a pretence. On Windows it will not, and the program
tells the walk to treat an ordinary file as a symlink so that the refusal
branch is still exercised - a pretence stated in the output rather than
hidden in it.

The product's own check of the same property:

```sh
cd yt-cluster && cargo test -p ytserv a_folder_becomes_one_archive_by_its_contents
cd yt-cluster && cargo test -p ytserv a_folder_that_cannot_go_is_refused
```

The cluster-side roll of a folder is W12, which needs the six-node fixture:

```sh
cd yt-cluster-lite/tests/topology && ./38_sge_worker.sh
```

## What to look for

- **The middle column of part 2, read down.** Two identical tags and then a
  different one. That is determinism as an observation rather than a design
  note: the two builds are separated by more than four seconds of real time
  and by a touch of every file's mtime.
- **The right-hand column, read down, and then across two runs.** Six
  different values from the same two files. Without the fixed timestamp the
  tag would say nothing about the scripts and everything about the minute.
- **`.git/config` in the first list of part 1 and not the second.** The token
  in it is this program's own fixture value and goes nowhere; the point is
  that the exclusion is what stops it going anywhere.
- **The entry order in part 1: root first, then the sub-directory.** The
  walk sorts each directory's own entries and recurses where it meets one, so
  a sub-directory's files arrive where that directory's name sorts rather than
  interleaved with the parent's by file name. This fixture does not tell the
  two apart - `V1_0__a.sql` comes before `sub/V2_0__b.sql` either way - so
  what pins the order is the product's own test, which asserts exactly
  `["V1_0__a.sql", "sub/V2_0__b.sql"]`, and not this run.
- **`refused, at V3_0__c.sql`, not a shorter list of entries.** The whole
  folder fails. An operator who meant to put a symlink there gets a message
  before a roll starts, not a schema that is one script short on six nodes.
- **Part 4's three values against part 2's first row.** The tag is twelve
  digits of the checksum; the checksum is the whole md5; the size is the
  archive's bytes. One row of `sge_history` holds all three.

## What it cannot show

- **Nothing here ran sge, and no archive here is sge's.** `zip_folder` is
  transcribed by hand; a real archive's bytes depend on the zip writer, and
  this program's are Python's. If `zip_folder` changes this file does not
  notice. The product's own evidence is the two tests cited above, and this
  file is evidence about the argument.
- **A symlink made on this machine.** Part 3 says so in its own output.
  Windows refused the privilege, so the refusal branch is exercised against a
  declared pretence. On Linux the same run needs no pretence.
- **The transfer.** A folder zipped on the origin is only half the story:
  what makes the archive reach five other nodes is the fan-out, and no
  document measures it. No transfer time, no throughput, no observed archive
  size from the nightly, and no bound on concurrent pulls per node appears in
  any source read for the chapter. This program's 248 bytes is a fixture, not
  a scale.
- **Two archives built from the same files on two different machines.** The
  determinism claim is about one `zip_folder`, and that is all either this
  program or the product's test exercises. Whether two builds of the same
  folder on two different nodes agree is not asserted anywhere - and it does
  not need to be, because only the origin zips. Nothing here depends on it,
  and nothing here establishes it.
- **A folder with a file whose name a zip entry cannot carry.** The entry
  name comes from `f.to_string_lossy()`, so a name that is not valid UTF-8
  would be lossy-converted rather than refused. No source states what happens
  then, and no example here provokes it.
- **What the origin is trusted for.** Everything here makes the other nodes
  agree with the origin, and `source_dir` can be edited between the moment the
  `yt:roll` row is written and the moment the folder is zipped. The tag then
  describes the edited folder faithfully. The archive records what rolled, not
  what was reviewed, and no mechanism in this directory changes that.

## Source

`yt-cluster/ytserv/src/state/sge_worker.rs`: `zip_folder` for the options
quoted above, the `.part` file renamed under its md5, and `zip_keep_only` for
only the latest being kept; `folder_files` for the sorted walk, the hidden
entries skipped and the symlink refused; `zip_tag` and `zip_tag_parts` for the
tag's form and for what a peer may name; `sge_source_tag`'s `Source::Folder`
arm for the origin running from the archive it built; `ZIP_STORE` and
`zip_mkdir` for `<fs_dir>/sge-zip` at mode 0700 - all **shipped**.
`yt-cluster/ytserv/src/state/sge_worker_test.rs`
`a_folder_becomes_one_archive_by_its_contents` and
`a_folder_that_cannot_go_is_refused` - **tested**, in the nightly
(`yt-cluster-lite/tests/nightly/nightly.sh`, `s_unit`: `cargo test --workspace` in
`yt-cluster`), quoted above; `an_archives_tag_cannot_climb_out_of_the_store`
for the eleven tag forms a peer may not name.

`yt-cluster/sge_worker.md` section 3 for the same rules in prose - "A folder
is zipped with its files sorted and no times, so the same files make the same
archive and tag. Hidden files stay out (a checkout's `.git`), and a symlink is
refused, as sge refuses one in an archive. The archive is `<folder
name>.zip`, and the origin runs from it too" - and for the three columns on
the row. `sge/src/dbm_zip.rs` for the symlink refused inside an archive, which
is the rule this one matches.

`yt-cluster-lite/tests/topology/38_sge_worker.sh` W12, lines 513 to 529, for the
cluster side: refused from a node without the folder, zipped and carried to
every node (W12b), the column present (W12c), and one archive tag beginning
`zip:sge_w.zip@` on every node's row, `sort -u` giving exactly one line
(W12d) - **tested**, on the six-node fixture `topology/env.sh` defines,
PolyForm Noncommercial and public.

Chapter 2.09 for the argument and for the sentence this directory corrects;
`ex/p2/09-zip-refusals/` for the same refusals applied to an archive an
operator built by hand; `ex/p2/09-row-check/` for the three columns read back
across nodes; `ex/p2/09-three-sources/` for the precedence that decides
whether a folder is the source at all.
