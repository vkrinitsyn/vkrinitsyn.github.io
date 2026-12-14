---
layout: book
book: cap
lang: en
kind: chapter
part: 2
chapter: "09"
order: 209
title: "Where scripts come from"
permalink: /cap/2/09-where-scripts-come-from/
---

# 09. Where scripts come from

> On one machine a script source needs no name: `source_dir` points at a folder,
> and the files that run are the files the operator is looking at. A cluster has
> to agree instead, and a path agrees about nothing - it names a different byte
> string on every node. This chapter is how the agreement is reached: three
> sources with one precedence, a resolved commit or an archive's md5 as the name,
> the origin's copy carried to every node rather than each node reading its own,
> and three columns on each node's row that an operator compares afterwards. It
> also refuses two claims made for the subsystem. There is no HTTP or
> object-store script source - it is specified in detail and nothing of it is
> built - and nothing signs a script archive: the signatures in the material are
> on the tool's own distribution, not on what it applies. No document measures
> the transfer, so no figure for it appears here.

## A path is not a name a cluster can agree on

On one node the source needs no name. `source_dir=./sql` is the whole contract,
and it is enough because the thing that runs and the thing that is recorded are
the same files on the same disk: an operator who wants to know what was applied
opens the folder. The history row carries each script's version and content
checksum - chapter 03's subject - and no path, because the path can be looked
at.

Across a roll the folder stops being one thing. Six nodes have six `/opt/db/sql`
directories on six filesystems, and the roll needs one answer to "what ran here"
that holds for all of them. So the rule is stated as a place rather than a path:
**put it on the node you start from.** A `yt:roll` row written on a node that
does not have the file or the folder is refused, with the reason on the row
rather than as a failure halfway through. Other nodes need nothing at that path,
and another file sitting there is not used - the origin's is what rolls.

Both halves are **tested** on the public six-node topology fixture.
`38_sge_worker.sh` starts a roll from a node with no archive and asserts the
operator's row comes back failed with the reason on it (W11), and does the same
for a missing folder (W12).

## Three sources, one precedence, and nothing downstream that can tell them apart

There are three, and exactly one is used per run; the order is fixed and the
first found wins:

| key | what a roll does with it | what makes it the same everywhere |
|---|---|---|
| `source_zip` | the file on the origin, carried to the others | its md5, checked by the receiver |
| `source_git` | each node clones it itself | the commit the origin resolved |
| `source_dir` | the folder on the origin, zipped there and carried | its md5 |

A zip set beside git is the zip: the cluster worker leaves git out, because sge
refuses the two together in one run. That refusal is **tested** as a unit check,
and the cluster case from the other end - the roll in W11 is configured with an
archive beside a repository URL that answers nothing at all, and it rolls from
the archive without reaching the network.

The property that makes the rest of this chapter safe is that none of it is
visible from below. A git source is materialised into a local cache and
`source_dir` is pointed inside it; a zip is unpacked and `source_dir` is pointed
at the unpacked directory. Everything downstream - the loader's file list, the
filters, the version parsing, the checksums, the history rows, the directory
`psql` is handed, the plan - reads a directory on disk and cannot tell where it
came from. This is **shipped**, and both module headers and the tool's
documentation state it in the same words: a source cannot alter which scripts
run or how they are recorded. Chapter 03's execution order and chapter 05's
rules therefore hold whichever source is configured, and this chapter is about
provenance alone.

The three are PostgreSQL's, and that is the one limit worth naming here.
`sge-sqlite` and `sge-mysql` share a command line that takes a database and a
directory and defines no source key at all, and a zip's unpacking and a
repository's checkout are both called from the PostgreSQL migrate path alone,
so neither an archive nor a repository reaches those two binaries. That is
**derived** from the two files rather than stated in any document, and it
settles a question this chapter used to carry forward.

*Example: `ex/p2/09-three-sources/`.*

<figure>
<img src="/cap/img/p2-09-three-sources.svg" alt="three source keys funnelling into one, above a line below which everything reads a directory on disk">
<figcaption><b>Figure 2.09.1.</b>
Three source keys, one precedence, and the line below which provenance stops
being visible: a zip is unpacked and a repository is materialised into a cache,
and then the loader's file list, the filters, the version parsing, the
checksums, the history rows, the directory `psql` is handed and the plan all
read a directory on disk.
</figcaption>
</figure>

## Git, because the operator's credentials already work

sge does not link a git library. It runs the `git` binary, for the same reason
it runs `psql` rather than embedding a client: the operator's existing
credentials work unchanged. ssh-agent, credential helpers, `~/.gitconfig`,
`insteadOf` rewrites, proxies and CA bundles are in effect because it is the
same `git` the operator already uses, with no second authentication model to
configure. The cost is a subprocess dependency on every node: chapter 01
concedes the same for `psql` and the rule it breaks, and `git` is that
concession one source wider.

Five keys configure it, **shipped** as the tool documents them:

| key | meaning |
|---|---|
| `source_git` | repository URL. Empty keeps the plain directory behaviour |
| `source_git_ref` | branch, tag or commit. Default: the remote's HEAD |
| `source_git_dir` | sub-directory inside the repository holding the scripts |
| `source_git_cache` | where clones live. Default `<tmp>/sge-git` |
| `source_git_depth` | shallow depth, default `1`; `0` fetches full history |

The cache is sge's own, and two behaviours follow. If `source_git` now points
somewhere other than the existing clone's origin, the cache is **re-cloned**
rather than reused, because silently deploying from a clone of a different
repository is the worst outcome available here; that is **tested**,
`a_cache_of_another_origin_is_cloned_again`. And the checkout is `reset --hard`
followed by `clean -fdx`: anything edited inside the cache was not put there
deliberately.

The rest of the git handling exists because a migration usually runs where
nobody is watching. git's own credential prompt is disabled and ssh is run with
`BatchMode=yes`, so a key that is missing, wrong or passphrase-protected fails
instead of waiting for a passphrase nobody is there to type - a hang that looks
exactly like a slow network until someone kills the job. That is **tested**, as
is the refusal of a URL beginning with a dash, which git would read as a flag
however the arguments are passed. These checks run in the tool's own public
workflow on every push rather than in the cluster's nightly; where a claim here
rests on one or the other, the text says which.

## The revision is the record, and it is fixed before the first node runs

This is the reason to point sge at a repository at all. With no explicit
`script_tag`, the resolved commit - twelve hex digits of it - is written into
`sge_history.script_tag`, so the history answers *which revision produced this
database*, the question a directory path cannot answer. An explicit `script_tag`
replaces it with whatever the operator wants recorded instead, which the tool's
`tag` example directory shows on one node.

In a cluster the same mechanism has to survive a branch moving while the roll
runs, and it does, by resolving once. Before the roll starts the origin resolves
`source_git_ref` to its whole commit; every node deploys that commit, and each
node's row holds it. A node finds it by fetching the hash directly, and failing
that by fetching every branch, so a commit on a non-default branch is still
found. That is also its reach: the commit has to be on a branch of that
repository, so a pull request's head from a fork is not found, and chapter 11
has the CI's side of that. A single-node run records the short commit; the
worker pins the whole commit on the roll's rows, which is what the public check
compares.

W13 is that case end to end, and the strongest **tested** claim in this chapter.
The fixture rolls from a non-default branch, then commits a second script onto
that branch mid-roll and re-ships the repository to every node - a script the
next node would otherwise be due to take. It asserts that the first commit's
column exists and the second's does not (W13b), and that every node's row names
the same whole commit (W13c). A branch that moves mid-roll therefore cannot
change what rolls, and cannot leave two nodes on two schemas that both believe
they are finished.

*Example: `ex/p2/09-git-source/`.*

<figure>
<img src="/cap/img/p2-09-branch-moves.svg" alt="a time axis with six node bars all pinned to the first commit while the branch moves on">
<figcaption><b>Figure 2.09.2.</b>
A branch moving while a roll runs, and why it changes nothing: the origin
resolves the ref to a whole commit before the first node starts, every node
deploys that commit, and the second commit - a script the next node would
otherwise have been due to take - is on no node's row.
</figcaption>
</figure>

## A zip is unpacked for the run, and refused rather than trusted

An archive is the first source that is *fetched* rather than read in place, and
its contract follows from that. A `migrate` or `prepare` run unpacks
`source_zip` into `<tmp>/<archive name>/`, reads the scripts from there, and
removes the directory when the run ends, completed or failed. Three more keys go
with it: `source_zip_dir` for a sub-directory inside the archive,
`source_zip_tmp` for where archives are unpacked, and `source_zip_max_mb`, the
most an archive may unpack to, default 1024. Without an explicit `script_tag`
the history rows are tagged `zip:<archive name>@<md5>`, twelve hex digits of the
archive's md5, as a git source tags them with its commit. That is **shipped**,
and the unpack-and-remove cycle is **tested**.

The interesting half is what the archive is not allowed to do. An entry that
would land outside the directory - a `../` component, an absolute path - fails
the run and takes the half-unpacked directory with it, and so does one that
inflates past the cap, counted as bytes are written rather than trusted from the
entry headers. Both are **tested**. A symlink entry is refused too; that one is
**shipped** without a check of its own among the module's seven.

The fourth refusal is about two runs rather than about the archive. The
directory is this run's own: one already there belongs to another run and is
refused, never removed - unless the run that made it is gone, read from the
`<archive name>.pid` file beside it naming a process that no longer exists, as a
killed run leaves. Then it is cleared and unpacked again, and where there is no
`/proc` to ask every process is taken to be alive, so a directory is never
removed on a guess. That pair is **tested** too.

*Example: `ex/p2/09-zip-refusals/`.*

## In a cluster the source becomes a transfer, and the origin's copy wins

A zip on the origin is not a source the other nodes can read, so the roll turns
it into a transfer.

The archive's tag - `zip:<name>@<md5, 12 hex digits>`, the same tag sge gives
its own rows - is computed before the roll starts, so the name of what is being
rolled exists before any node has the bytes. It travels with the roll, and every
other node is told to fetch at once, ahead of its turn, so that each copy
becomes one more node that can send it. A node's run waits for that fetch or
fetches for itself: from the origin first, then from any other node, in 1 MiB
chunks. The copy lands at `<fs_dir>/sge-zip/<md5>/<name>`, mode 0700 and owned
by the daemon, with only the latest kept. Nothing is ever written at the path
the operator named in `source_zip`.

What a node will send is narrow by construction: only a file it actually holds
under that tag, md5 checked before anything leaves. The caller names a tag and
never a path, a tag that is not a file name and an md5 is refused outright, and
a linked cluster or an unconfirmed member gets nothing. Two timeouts are stated,
both 30 s - a node gone silent that long is dropped and the next asked, and if
nothing has been sent for that long the node's row fails and the roll halts,
which an operator's retry fetches again (chapters 13 and 14).

Four assertions make this **tested** rather than merely documented: the refusal
from a node without the archive (W11), nothing written at the operator's path on
a node that was not the origin (W11e), a decoy archive planted at that path on a
peer and the peer running the origin's scripts instead (W11f, W11g), and the one
that proves the fan-out - the origin killed mid-roll while holding the archive,
the remaining nodes completing from a copy, and the origin's own part still
standing when it returns (W11i, W11j).

What no document provides is a single number about any of it: no transfer time
for an archive of any size, no throughput, no observed archive size from the
nightly, no bound on concurrent pulls per node. The design is described as
though it scales and is checked on six nodes; a reader asking how long a 200 MB
archive takes to reach six of them gets no answer here.

<figure>
<img src="/cap/img/p2-09-origin-fanout.svg" alt="six nodes, the origin's archive copied outward, each copy becoming a sender">
<figcaption><b>Figure 2.09.3.</b>
The transfer: the archive's tag exists before any node has the bytes, every
other node is told to fetch at once rather than at its turn, and each copy
becomes one more node that can send. The copy lands under the daemon's own
directory; nothing is ever written at the path the operator named. No figure
for the transfer's cost appears, because no document measures it.
</figcaption>
</figure>

## A folder is zipped deterministically, so the tag means the files

The fourth shape is the one most operators will actually use, and it is not a
fourth source: `source_dir` on the origin is zipped *on the origin* and carried
as an archive, so a folder gets the same tag, the same transfer and the same
three columns as a zip an operator built by hand.

It is zipped with its files sorted and with no timestamps, which is what makes
the tag mean the files: the same files produce the same archive and so the same
md5, and two rolls of an unchanged folder are visibly two rolls of the same
scripts. Hidden files stay out, which keeps a checkout's `.git` directory from
travelling with the scripts, and a symlink is refused here as inside an archive.
The archive is named after the folder, and the origin runs from the archive
rather than the folder, so it is not a special case that read different bytes.

W12 rolls a folder that exists on the origin alone: refused from a node without
it, reaching every node from the origin (W12b), the column present (W12c), and
one archive tag named after the folder on every node's row (W12d). The
determinism itself is **shipped** as stated rather than tested - the fixture
zips the folder once per roll, so no check compares two archives built from the
same files at different times.

*Example: `ex/p2/09-folder-tag/`.*

## The row is the record: `script_tag`, `checksum`, `size`

Everything above exists to make three columns on each node's own row answerable:

| column | holds |
|---|---|
| `script_tag` | `zip:<name>@<md5>`, or the commit |
| `checksum` | the archive's whole md5 |
| `size` | the archive's bytes - what was transferred; the origin's says what it sent |

And then one sentence an operator can use: **the same `checksum` on every node's
row is the same scripts.** That is the deliverable of this chapter, and it is
**tested** directly rather than by implication. The fixture computes the
expected tag, md5 and byte count from the archive it built, then asserts every
node's row reports exactly those three values - for a plain zip (W11d), for a
re-roll with a decoy file on a peer (W11h), for the roll whose origin was killed
(W11k), and in its tag-only form for a folder (W12d) and for git (W13c). The
message put on the notification queue when a roll ends carries the same value in
its `commit` field, which is chapter 13's surface.

What they do not settle is what an agreeing md5 proves, and §What a tag does
not settle opens on that.

*Example: `ex/p2/09-row-check/`.*

<figure>
<img src="/cap/img/p2-09-three-columns.svg" alt="one history row with three columns picked out, beside a script row whose checksum is a different length">
<figcaption><b>Figure 2.09.4.</b>
The row is the record. A roll row carries the archive's tag, its whole md5 and
its byte count; a script row beside it carries the base64 of that script's own
md5. Both columns are called a checksum, they are never compared with each
other, and the one an operator compares across nodes is the thirty-two hex
digits.
</figcaption>
</figure>

## Credentials are never in the row, and `*_secret` is the notify side

The configuration a roll runs under lives in cluster config rows, and those rows
replicate. That single fact produces the whole credential rule, **shipped**:

- `db_password` is never in a row at all. The daemon connects with its own
  login, so the password a roll would otherwise carry does not exist as a value
  in the configuration.
- `source_git_credentials` and `source_git_ssh_key` stay **file paths**, with
  the file itself placed on every node. The path is not the secret, and what it
  points at never replicates.
- `source_git=https://token@...` is refused at the statement, and the reason is
  worth keeping: git's error messages name the URL, and those messages reach a
  history row and a queue message, so a login in the URL would be published by
  the subsystem's own failure reporting. `git@host:path` carries no secret and
  is accepted.

The tool is built to the same rule underneath, and **tested** on both halves of
it: a URL's user part is redacted from the log and kept out of the cache
directory's name, and a credential file reaches git as a path rather than as a
token in an argument list every local user could read.

The plan's contract for this chapter says credentials arrive by a `*_secret`
reference. The convention is real and belongs to the other end of a roll:
`bridge_to_secret` names a store secret for the notification bridge's HTTPS or
Kafka call, under the cluster's rule that no secret is stored in a database
unencrypted while a secret's *name* is not a secret and stays plain. No script
source reads the store, and the designed object source does not propose to - it
takes credentials from the environment, as git's do. The store itself is Part
3's subject.

## Designed, not built: a fetched source, and a signed archive

Two things in this chapter's contract do not exist, and both are specified well
enough to be mistaken for features.

**An object-store source is a design.** A zip has already made the shape: put
the scripts on local disk, read them as a directory, remove them when the run
ends. A blob or S3 source adds only the fetch in front of that - an object named
by an `s3://` or `https://` URL, downloaded into the temp directory and then
handled exactly as `source_zip` is, with the same claim and pid file, the same
unpacking checks, the object's checksum as the tag, and credentials from the
environment rather than from a command line. Both the tool's documentation and
the module that would carry it end the same way: nothing of that is built yet.

**A signed script archive does not exist either.** The signatures in the
material are on the tool's own distribution: the apt repository's key, a
`.sha256` beside the static tarball, and a detached `.sig` by the repository's
key. Those authenticate *the tool*, and this chapter is about the scripts the
tool applies, which nothing signs. What would sign them is a content-addressed
archive store - an ordered manifest of versions with their checksums, the blobs
addressed by those checksums, the archive identified by its manifest's digest -
and that store is **not built**: schema archives, deltas and promotion between
environments are on the subsystem's own not-built list, which adds that a roll
carrying a script zip is not that. The analysis proposing the store lists the
archives being unsigned among its gaps and notes that node keys and zone
signatures are already present, so signing a manifest digest would be available
rather than new work - a **design** in a document whose first line states that
nothing in it is implemented.

<figure>
<img src="/cap/img/p2-09-signed-and-fetched.svg" alt="the tool's own signatures on one side, the scripts it applies unsigned on the other">
<figcaption><b>Figure 2.09.5.</b>
What the signatures in the material actually cover. The apt repository's key,
the `.sha256` beside the static tarball and the detached `.sig` authenticate
the tool; the scripts the tool applies are signed by nothing. The
content-addressed archive store that would sign them, and the object-store
source that would fetch them, are specified and not built.
</figcaption>
</figure>

## What a tag does not settle

Three boundaries, worth knowing before trusting a tag.

**md5 is a tag, not a trust boundary.** The three columns answer whether every
node ran the same bytes under accident or corruption; they do not answer whether
someone able to choose the bytes made two archives agree.

**The origin and the operator's path are trusted.** Everything here makes the
other nodes agree with the origin; nothing makes the origin right. `source_dir`
can be edited between the moment the `yt:roll` row is written and the moment the
folder is zipped, and the tag then describes the edited folder faithfully. The
archive records what rolled, not what was reviewed.

**Nothing here orders a migration against writes.** A tag proving six nodes ran
the same bytes says nothing about *when* each ran them relative to the traffic
on the tables being changed. That is chapter 01's argument and chapter 17's
status, and no provenance mechanism touches it.

## What follows

Chapter 11 takes the same commit onward: a plan made on every node, a reviewer
approving what each node said it would do, and the commit on the row as what
ties the approval to the roll that follows. Chapter 13 is the roll itself, with
`sge_history` as the interface an operator works through, and chapter 14 is
reading state back across every node and recovering a roll that halted, which is
where a failed transfer is picked up. Chapter 03 owns the history's columns and
what scoping a checksum per environment buys, chapter 16 the same declaration
against other engines, and chapter 17 the inventory of what is verified against
what is specified and unwired - the object-store source among its rows.

## Examples

Three are **verified**: the same script offered four ways to one database, the
branch case written out for an operator, and the fixture's own per-node row
check. Two are **simulated** and ran here - the four archive refusals as four
archives built and read back, and one folder zipped three times, twice
unchanged and once after a one-byte edit, with the three tags beside the
builds. `ex/README.md` defines the classes.

- `ex/p2/09-three-sources/` - the precedence made visible: the same scripts
  offered three ways on one database, then a zip beside a repository URL that
  answers nothing, to show which is read and that the other is not reached.
- `ex/p2/09-git-source/` - a repository on local disk over `file://`, a roll from
  a branch that is not the default, the branch moved on with one more script, and
  each node's row read back for the commit it pinned.
- `ex/p2/09-zip-refusals/` - the four refusals as four archives: a `../` entry, a
  symlink, one that inflates past a deliberately small cap, and a directory
  claimed by a live process beside one claimed by a dead one.
- `ex/p2/09-folder-tag/` - a folder zipped twice with the same files and once
  after a one-byte edit, the three tags side by side, with a `.git` directory and
  a symlink in it to show what does not travel.
- `ex/p2/09-row-check/` - the operator's check as one query: every node's
  `script_tag`, `checksum` and `size` for one version, and the same query when
  one node is on a different archive.

## Sources

Project material:

- `yt-cluster/sge_worker.md`, 52 K, status header 2026-11-04 at `sge` 2.3.0 and
  `ytserv` 1.20 - section 3 is this chapter's spine: the precedence table, "put
  it on the node you start from", the transfer and its two 30 s timeouts, the
  landing path, what a node will send, the folder's deterministic zip and the
  three columns on the row. Section 2 for the refused and node-set configuration
  keys, the credential rules among them; section 5 for the notification
  message's `commit` field; section 10 for what is not built. Its header is two
  minor releases behind the tool's tree, so claims here are dated from the file.
- `sge/README.md`, 24 K - *Git as a script source* and *A zip archive as a
  script source* for the two key tables, the recorded tag and the four refusals;
  *Next: blob and S3 storage* for the design and its closing sentence;
  *Packages* for what the distribution's signatures cover; *Usage* for the
  single-node contract; and the other engines' binaries taking a directory.
- `sge/src/dbm_git.rs` and `sge/src/dbm_zip.rs`, MIT - the module headers, and 28
  named unit checks between them, 21 and 7, which carry most of this chapter's
  **tested** tags. They run in `coverage.yml`, the repository's own public
  workflow, on every push and pull request, and the git checks need no network:
  each builds a repository on local disk and reaches it over `file://`.
  `sge/src/lib.rs` for the one place a zip and a repository are materialised,
  inside the PostgreSQL migrate path, and `sge/src/xdb_cli.rs` for the command
  line the SQLite and MySQL binaries share, which carries no source key at all. A
  second workflow that runs the examples unattended, `e2e.yml` with `e2e/run.sh`,
  is part of `sge` 2.6.0 and ran on its release push as run `46928947673`, and it
  hands those two binaries a directory in any case.
- `yt-cluster-lite/tests/topology/38_sge_worker.sh`, PolyForm Noncommercial and
  public - the W11, W12 and W13 groups on the six-node fixture `env.sh` defines,
  which are every cluster-side assertion cited here.
- `yt-cluster/rdbm.md`, 8.9 K, 2026-09-19, headed "Analysis only - nothing here
  is implemented" - the content-addressed archive, and the gap list recording
  archives as unsigned and retention as unsolved. `yt-cluster/secrets.md` for
  the rule that a secret's name is not a secret, and the node key's mode, which
  is the comparison the credential files lack.
- `sge/examples/tag/` - the `script_tag` override, the only one of the sixteen
  example directories this chapter can cite. `sge/version.md` line 1 is `sge`
  2.6.0, published 2026-12-02. Chapter 01 for the mixed window and the ordering
  problem that is not built, chapter 03 for the row this chapter adds provenance
  to.

To verify before publication: any measurement of the transfer at all - a time
for an archive of a stated size across a stated number of nodes, and a bound on
concurrent pulls per node - without which the fan-out design is described rather
than demonstrated. Whether md5 is deliberate, and whether it should be stated as
not being a trust boundary. What an operator is to do about
`source_git_credentials` and `source_git_ssh_key`: owner, mode, placement,
rotation, and a node that joins later without the file. And what a roll does
when a node lacks `psql` or `git`. Whether a fetched source works through the
SQLite and MySQL binaries has left this list with an answer: it does not reach
them, because their shared command line has no source key in it, and the text
above now says so.

<!-- nav -->
*[&larr; 2.08 Dump, compare, reverse engineer](08-dump-compare-reverse-engineer.md) &middot; [up: Part 2](00-part.md) &middot; [2.10 Dry run, plan, approval &rarr;](10-dry-run-plan-approval.md)*
<!-- /nav -->
