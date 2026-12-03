# 09-zip-refusals - four archives, and a refusal that is about two runs

**Class: Simulated** - `archives.py` is a self-contained program, standard
library only, no database and no sge binary, run on the authoring machine, and
the output below is its real output. It builds the archives and reads them
back; the verdict column in its tables is its own model of `unpack` in
`sge/src/dbm_zip.rs`, transcribed by hand from that function. It is therefore
evidence about the argument and never about the product's code: the real
refusals are five named unit tests in that module, cited by name below.
`claim.sh` is the fourth refusal against the real binary, needs a `/proc` and
a PostgreSQL, **was not run**, and shows no output.
**Requires:** Python 3 for `archives.py` - nothing else, no network, and it
leaves nothing behind. `claim.sh` needs Linux or another system with `/proc`,
the `sge` binary at 2.6.0 or later, `python3`, a PostgreSQL to connect to -
`migrate` opens the history database before it reads a file - and the four
connection lines filled in. The authoring machine has no `/proc` and no
PostgreSQL, and part 3 of the run below says what that costs.

**Chapter:** 2.09, *Where scripts come from*
**Supports:** the section *A zip is unpacked for the run, and refused rather
than trusted* - the three refusals an archive earns by its contents, the cap
counted as bytes are written rather than trusted from the entry headers, and
the fourth refusal, which is about one run meeting another run's directory.

## What it shows

Four archives and a pid file.

**Three refusals an archive earns by what is in it.** An entry that would land
outside the unpack directory, in either of its two forms, and a symlink entry:

| archive | the entry | sge's answer |
|---|---|---|
| `slip.zip` | `../../evil.sql` | SGE-E613, and the archive with it |
| `absolute.zip` | `/etc/cron.d/evil` | SGE-E613, the same code |
| `link.zip` | `V2__b.sql`, a symlink to `/etc/passwd` | SGE-E614 |
| `big.zip` | one entry of 2 MiB against a 1 MiB cap | SGE-E615 |

The first two and the fourth are **tested**:
`an_entry_outside_the_directory_refuses_the_archive` and
`an_archive_past_the_cap_is_refused`, each also asserting that the
half-unpacked directory is gone afterwards and that nothing was written
outside it. The symlink is **shipped** without a check of its own - it is one
line of `unpack`, `if entry.is_symlink() { return Err(...) }`, and the
module's seven tests do not include one for it. That is the chapter's claim
and this directory confirms it by counting: seven `#[test]` functions in
`sge/src/dbm_zip.rs`, none naming a symlink.

**Why the cap is counted and not read.** `big.zip` is the one to look at. It
is 2169 bytes on disk and its single entry says it unpacks to 2097152. An
unpacker that trusted that number would have to trust an attacker's number;
one that did not look at all would write 2 MiB past a 1 MiB cap. sge does
neither: it copies at most one byte more than is left, and reaching that byte
is how it knows.

```rust
// one byte past what is left: reaching it says the cap was passed
let left = max.saturating_sub(total);
let n = io::copy(&mut (&mut entry).take(left + 1), &mut w).map_err(|e| err(&e))?;
total += n;
if total > max {
    return Err(tr!("zip.too_big", archive = archive.display(), mb = max / 1024 / 1024));
}
```

`unpack` in `sge/src/dbm_zip.rs`, **shipped**. The run below walks the same
arithmetic and stops at 1048577 bytes, one past the cap.

**The fourth refusal is about two runs.** `<tmp>/<archive name>/` is this
run's own. One already there belongs to another run and is refused, never
removed - unless the run that made it is gone, which is read from
`<archive name>.pid` beside it:

| what is at the path | sge's answer |
|---|---|
| nothing | created, unpacked, removed when the run ends |
| a directory, and a pid file naming a live process | SGE-E609, and the directory kept |
| a directory, and a pid file naming a process that is gone | cleared, unpacked again |
| a directory, and no pid file | SGE-E610, which tells the operator to remove it |

The middle two are **tested**,
`a_directory_in_use_is_refused_and_a_stale_one_taken_over`. The fourth row is
**shipped**, `claim`'s `None` arm, with no check of its own.

And `alive()` has one property that is the whole reason this is safe:

```rust
fn alive(pid: u32) -> bool {
    let proc_root = Path::new("/proc");
    if !proc_root.join("self").exists() {
        return true;
    }
    proc_root.join(pid.to_string()).exists()
}
```

**Shipped.** Where there is no `/proc` every process is taken to be alive, so
a directory is never removed on a guess. The authoring machine has no `/proc`,
so part 3 of the run below can only show the refusing half and says so. The
product's own test carries the same guard - its takeover half is inside `if
Path::new("/proc/self").exists()`.

## `archives.py`, as run

```

==============================================================================
PART 1 - three refusals an archive earns by what is in it
==============================================================================

  Each archive holds one sound script and one entry sge will not
  write. The verdict column is this file's model of `unpack`.
  The refusals themselves are named unit tests in dbm_zip.rs -
  all but the symlink, which has none among the module's seven.

  slip.zip
  --------------------------------------------------------------------------
  entry                         stored   unpacks  verdict            why
  --------------------------------------------------------------------------
  V1__ok.sql                        11         9  written
  ../../evil.sql                    15        13  SGE-E613 refused   a .. component climbs out
  --------------------------------------------------------------------------

  absolute.zip
  --------------------------------------------------------------------------
  entry                         stored   unpacks  verdict            why
  --------------------------------------------------------------------------
  V1__ok.sql                        11         9  written
  /etc/cron.d/evil                  19        23  SGE-E613 refused   an absolute path
  --------------------------------------------------------------------------

  link.zip
  --------------------------------------------------------------------------
  entry                         stored   unpacks  verdict            why
  --------------------------------------------------------------------------
  V1__ok.sql                        11         9  written
  V2__b.sql                         13        11  SGE-E614 refused   a symlink entry
  --------------------------------------------------------------------------

  Read the verdict column, not the sizes. In every one of the
  three the sound script would have been written first and the
  refusal comes second - which is why a failed run takes its
  half-unpacked directory with it rather than leaving one sound
  file behind.

==============================================================================
PART 2 - the cap, counted as bytes are written
==============================================================================

  big.zip holds one entry, 2 MiB of zero bytes.

    the archive on disk               2169 bytes
    the entry's compressed size       2049 bytes
    the entry's stated size        2097152 bytes
    source_zip_max_mb                    1 MiB (1048576 bytes)
    compression ratio               1023.5 : 1

    writing stopped in            V1__big.sql
    after writing                   1048577 bytes, one past the cap

  That is the whole reason the count is of bytes written. The
  archive is small enough to mail; the entry header says 2 MiB
  and could have said anything. Only writing finds out.

==============================================================================
PART 3 - the fourth refusal is about two runs, not an archive
==============================================================================

  sound.zip has nothing wrong with it. What is refused here is
  the directory it would unpack into: <tmp>/sound.zip/, which
  is already there.

    sound.zip.pid holds 25476         (this process, which is running)
      /proc on this machine:            absent
      alive() returns:                  true, for any pid
      sge's answer:                     SGE-E609, and the directory kept

    sound.zip.pid holds 4294967295    (a pid no process has)
      /proc on this machine:            absent
      alive() returns:                  true, for any pid
      sge's answer:                     SGE-E609, and the directory kept

  The last line is the honest part of this run. `alive()` reads
  /proc, and where there is none every process is taken to be
  alive, so a directory is never removed on a guess. This
  machine has no /proc, so both pids read as live here and the
  stale-takeover half cannot be shown on it. The product's own
  test carries the same guard - its takeover half runs inside
  `if Path::new("/proc/self").exists()`.

==============================================================================
PART 4 - what an md5 is, and is not
==============================================================================

    sound.zip md5        3d7600f39d2f2d189a289660cf370159
    its tag              zip:sound.zip@3d7600f39d2f
    the tag's md5 part   12 hex digits of 32

  The tag carries twelve of the thirty-two. The whole md5 goes
  in the row's own checksum column, which is the column an
  operator compares across nodes.

all assertions passed

```

The pid in part 3 is this run's own and is different every time. Everything
else in that output is the same on every run, `sound.zip`'s md5 included: its
one entry is written with a fixed timestamp, so the archive is a function of
its contents.

## How to run it

```sh
python3 archives.py                 # needs nothing
python3 archives.py --keep          # and says where it left the archives
```

The product's own five checks, which are the evidence:

```sh
cd sge && cargo test dbm_zip
```

They run in sge's own public workflow on every push and pull request, the
whole `cargo test` under `sge/.github/workflows/coverage.yml`, and need
neither a database nor a network.

The fourth refusal against the real binary, on a machine with a `/proc`:

```sh
sh claim.sh                         # writes out/sge.cfg, then stops
# fill the four connection lines in out/sge.cfg
sh claim.sh                         # the four runs
rm -rf out
```

## What to look for

- **One code for two shapes of the same refusal.** `../../evil.sql` and
  `/etc/cron.d/evil` both come back SGE-E613. They are one check: zip's
  `enclosed_name()` answers `None` for either, and the error names the entry
  so an operator can see which it was.
- **Where the refusal falls in each archive.** Second, in all three. The
  sound script is written first. That is why the failing run has to take its
  directory with it, and why both tests assert that the unpack directory no
  longer exists after the error rather than only checking the error:
  `assert!(!tmp.join("scripts.zip").exists())`.
- **2169 bytes against 2097152 in part 2.** The ratio, 1023.5 to 1, is what a
  zip bomb is. Nothing about `big.zip` looks expensive until it is written.
- **`V1__big.sql` and 1048577 in the same block.** The cap stopped inside an
  entry, not between two of them, and one byte past the limit rather than at
  it. An unpacker that checked between entries would have written the whole 2
  MiB first.
- **The repeated `SGE-E609` in part 3, and the sentence under it.** Two
  different pid files, the same answer, because this machine cannot tell them
  apart. On Linux the second would read `stale, cleared and unpacked again`.
  A reader who wants that line has to run `claim.sh` on a machine with a
  `/proc`; `archives.py` will not pretend.
- **Part 4's two lengths.** Twelve hex digits in the tag, thirty-two in the
  checksum column. Chapter 03 owns that column for a script; the cluster
  worker overwrites it on a roll row with the archive's own md5.

## What it cannot show

- **Nothing here ran sge.** `archives.py` has no sge binary in it: the
  verdicts are `unpack`'s branches transcribed by hand, and if that function
  changes this file does not notice. What the product does is the five tests
  cited below, and they are the evidence - this file is evidence about the
  argument, and the archives it writes are inputs rather than results.
- **The symlink refusal, run.** Nothing in the product asserts it, and
  nothing here can run it either: this machine will not create a symlink, so
  `link.zip`'s symlink is a mode bit written into a zip entry header rather
  than a link on a disk. The verdict beside it is the model's.
- **The stale takeover.** No `/proc` on this machine, as part 3 says in its
  own output. `claim.sh` is the step that shows it and was not run.
- **A symlink *entry* against the real unpacker.** Even on Linux,
  `claim.sh` does not try it: the file would have to be built, and the
  refusal has no test to compare against, so running it would produce a
  transcript with nothing to check it against.
- **The transfer.** An archive refused on one node is a single-node story.
  What happens to an archive that fails to unpack on the fourth node of a
  roll - the row that fails, the halt, the operator's retry - is chapter 13's
  and chapter 14's, and `ex/p2/09-row-check/` is the state an operator reads
  in between.
- **What an agreeing md5 proves.** Part 4 shows the two lengths and nothing
  about collision resistance. md5 here is a tag against accident and
  corruption, not a trust boundary, and the chapter's last section says so.
  Whether that choice is deliberate is one of the chapter's open questions.

## Source

`sge/src/dbm_zip.rs`: the module header for the four configuration keys, the
tag's form and the three safety rules in prose; `unpack` for
`enclosed_name()`, the symlink line and the `take(left + 1)` arithmetic quoted
above; `claim` for the four rows of the pid table and `alive` for the `/proc`
answer, quoted above; `ZipSource`'s `Drop` for the removal, and the header's
note that the release build aborts on a panic with no unwinding, so a panic
leaves the directory as a kill does - all **shipped**. Its tests
`an_entry_outside_the_directory_refuses_the_archive`,
`an_archive_past_the_cap_is_refused`,
`a_directory_in_use_is_refused_and_a_stale_one_taken_over`,
`the_scripts_can_sit_in_a_sub_directory` (SGE-E607 and SGE-E611, the
sub-directory's own two refusals) and
`a_zip_is_unpacked_for_the_run_and_removed_after` - **tested**, five of the
module's seven, none needing a database. `sge/locales/zip.yml` for every code
quoted here: E601, E607, E609, E610, E611, E613, E614, E615.
`sge/.github/workflows/coverage.yml` for the whole `cargo test` on every push
and pull request. `sge/README.md`, *A zip archive as a script source*, for
*Refused, not unpacked* and *One run per directory* as the tool documents
them, and for the note that stored and deflated entries are read - which is
what `archives.py` writes.

`yt-cluster/ytserv/src/state/sge_worker.rs` `sge_note_archive` for the roll
row's hex checksum, which is the column part 4 distinguishes from a script's -
**shipped**. `yt-cluster/sge_worker.md` section 3 for `source_zip_max_mb`
applying to what is received and to what is zipped. RFC 2606 for
`example.invalid`, which this directory does not use but its sibling does -
**external**.

Chapter 2.09 for the argument; chapter 2.03 for the history row's own
checksum and `ex/p2/01-checksum-clear/` for its encoding;
`ex/p2/09-folder-tag/` for the same refusals applied to a folder before it is
zipped, where the symlink one does have a test;
`ex/p2/09-three-sources/` for SGE-E601 and the precedence.
