---
published: false
---

# 2.09 Where scripts come from - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 13 sections; the sources carry the chapter.

## The sections

1. **A directory is not a source a cluster can agree on**
   Settles the problem the chapter exists for: on one node `source_dir` is
   enough, because the thing that runs and the thing that is recorded are the
   same files on the same disk; across a roll "a folder" names a different
   byte string on every node, and the roll needs one. Backed by sge_worker.md
   §3 ("Put it on the node you start from"; the origin's copy is what rolls)
   against sge/README.md §Usage, where `source_dir=./sql` is the whole
   single-node contract.

2. **Three sources, one precedence, and nothing downstream that can tell them
   apart**
   Settles the selection rule and the property that makes the rest of the
   chapter safe: `source_zip`, then `source_git`, then `source_dir`, first
   found wins, and a zip beside git is the zip because sge refuses the two
   together; and filters, version parsing, checksums and history read a
   directory on disk and cannot tell where it came from, so a source cannot
   change which scripts run or how they are recorded. sge_worker.md §3 table,
   sge/README.md §§Git/zip ("One source"), sge/src/dbm_zip.rs module doc and
   its test `zip_and_git_together_are_refused`.

3. **Git, because the operator's credentials already work - and the cache sge
   owns**
   Settles why sge shells out to the `git` binary rather than linking a
   library - the same reason it shells out to `psql`: ssh-agent, credential
   helpers, `~/.gitconfig`, `insteadOf` rewrites, proxies and CA bundles work
   because it is the operator's own git, with no second authentication model -
   and the two cache behaviours that follow: a repointed `source_git` is
   re-cloned, not reused ("silently deploying from a clone of a different
   repository is the worst outcome available here"), and the checkout is
   `reset --hard` plus `clean -fdx`. The key table (`source_git_ref`,
   `source_git_dir`, `source_git_cache`, `source_git_depth`) sits here.
   sge/README.md §"Git as a script source", sge/src/dbm_git.rs module doc and
   §"Why shell out to git", with `a_cache_of_another_origin_is_cloned_again`
   and `a_deploy_key_is_offered_alone` as the named unit tests.

4. **The resolved commit is what the history records**
   Settles the chapter's title claim for git: with no explicit `script_tag`,
   the resolved commit goes into `sge_history.script_tag`, so the history
   answers *which revision produced this database* - the question a directory
   path cannot. An explicit `script_tag` overrides it. sge/README.md §Git,
   sge/src/dbm_git.rs §"What is recorded" and `GitSource::short()`; the
   override has a runnable example directory, `sge/examples/tag/`.

5. **One revision per roll, fixed before the first node runs**
   Settles that a branch moving mid-roll cannot change what rolls: the origin
   resolves `source_git_ref` to its whole commit before the roll starts, every
   node deploys that commit and holds it in its own row's `script_tag`, and a
   node fetches it by hash, then by every branch, so a commit on a non-default
   branch is still found. sge_worker.md §3 "One revision per roll"; tested by
   `yt-cluster-lite/tests/topology/38_sge_worker.sh` W13 (branch moves during the
   roll), W13b (the next commit's column is absent on every node) and W13c
   (one commit on every row).

6. **A zip is unpacked for the run, and refused rather than trusted**
   Settles the archive source's own contract: unpack into `<tmp>/<archive
   name>/`, read, remove when the run ends either way; `source_zip_dir`,
   `source_zip_tmp`, `source_zip_max_mb` (default 1024); the tag
   `zip:<name>@<md5, 12 hex>`; and the four refusals - zip slip (`../`, an
   absolute path), a symlink, inflation past the cap, and a directory another
   live run claims by its `<name>.pid` file, which is cleared only when the
   pid is gone. sge/README.md §"A zip archive as a script source",
   sge/src/dbm_zip.rs §Safety, with its seven named tests including
   `an_entry_outside_the_directory_refuses_the_archive` and
   `a_directory_in_use_is_refused_and_a_stale_one_taken_over`.

7. **In a cluster the source becomes a transfer, and the origin's copy wins**
   Settles the cluster mechanics: the tag is known before the roll starts,
   every node is told to fetch at once ahead of its turn so each copy is one
   more sender, 1 MiB chunks over `sge_zip`, landing at
   `<fs_dir>/sge-zip/<md5>/<name>` mode 0700 with only the latest kept; a node
   sends only a file it holds under that tag with the md5 checked first, a tag
   that is not a name and an md5 is refused, and a linked cluster or an
   unconfirmed member gets nothing; a node silent for 30 s is dropped and the
   next asked, and no sender for 30 s fails the row and halts the roll. A row
   written on a node without the file is refused with the reason on the row,
   and another file at that path elsewhere is not used. sge_worker.md §3 "The
   transfer"; tested by 38_sge_worker.sh W11 (refused from a node without it),
   W11e (nothing written at the operator's path), W11f-g (the origin's scripts
   beat another file on a peer) and W11i (the origin killed mid-roll, the
   others complete from a copy).

8. **A folder is zipped deterministically, so the tag means the files**
   Settles the fourth shape, the one most operators will actually use and
   which the plan's thesis does not name: `source_dir` on the origin is zipped
   there with its files sorted and no timestamps, so the same files make the
   same archive and the same tag; hidden files stay out (a checkout's `.git`)
   and a symlink is refused; the origin runs from the archive too, not from
   the folder. sge_worker.md §3 "A folder"; tested by 38_sge_worker.sh W12
   (refused from a node without the folder), W12b (zipped and carried to every
   node) and W12d (one archive tag on every row).

9. **The row is the record: `script_tag`, `checksum`, `size`**
   Settles what the operator can actually check afterwards, which is the
   chapter's deliverable: each node's own row records the tag (the archive's,
   or the commit), the archive's whole md5, and the bytes transferred, with
   the origin's row saying what it sent - and "the same `checksum` on every
   node's row is the same scripts" is the one sentence an operator needs.
   sge_worker.md §3 "On the row"; the notify message's `commit` field carries
   the same value (§5 "Notifying"), and 38_sge_worker.sh W11d/W11k/W12d assert
   the tag, md5 and size agree on every row.

10. **Credentials are never in the row, and `*_secret` is the notify side**
    Settles the real credential rule, which is not the one the plan's thesis
    states: because a `yt_config` row replicates, `db_password` is never in it
    (ytserv uses its own login), `source_git_credentials` and
    `source_git_ssh_key` stay **file paths** with the file placed on every
    node, and `source_git=https://token@...` is refused at the statement
    because git's errors name the URL and those reach a row and a queue
    message - while `git@host:path` holds no secret and stays. sge itself
    redacts userinfo from logs and keeps it out of the cache directory name,
    and runs ssh with `BatchMode=yes` so a missing or passphrased key fails
    instead of waiting. The `*_secret` convention is real but belongs to
    delivery, not to the source: `bridge_to_secret` names a store secret for
    the bridge's HTTPS or Kafka call. sge_worker.md §2 ("Never in the row", "A
    login in a URL") and §5 "Notifying"; sge/src/dbm_git.rs `redact`,
    `without_userinfo`, `ssh_command`, with
    `credentials_in_a_url_reach_neither_logs_nor_the_cache_dir` and
    `ssh_never_waits_for_a_passphrase_nobody_can_type`; yt-cluster/secrets.md
    §"The rule" for why a secret's *name* is not a secret.

11. **Designed, not built: a fetched source, and a signed archive**
    Settles the two items the plan's thesis promises and the code does not
    have, as design rather than feature. An HTTP or S3 source is specified
    down to its mechanics - the fetch is one step in front of the directory,
    the same claim and pid file, the same unpacking checks, the object's
    checksum as the tag, the download removed with the directory, credentials
    from the environment the platform's own tools read and never from the
    command line - and "Nothing of that is built yet"; there is also no HTTP
    way to start a roll at all. A signed *script* archive does not exist
    either: only sge's own distribution is signed (apt repository key,
    `.sha256`, a detached `.sig` by the repository key), which signs the tool,
    not the scripts, and the designed content-addressed archive is explicitly
    unsigned, with node keys and AZ signatures named as material already
    present. sge/README.md §"Next: blob and S3 storage" and §Packages,
    sge/src/dbm_zip.rs module doc, sge_worker.md §10 "Not built",
    yt-cluster/rdbm.md §4 and §6 ("Archives are unsigned"; the file's own
    first line is "Analysis only - nothing here is implemented").

12. **Where the argument fails**
    Concedes, from the sources themselves: md5 is a transfer check and a tag,
    not a signature, and the sources make no security claim for it; the origin
    and the operator's path are trusted, and `source_dir` can be edited
    between the row and the roll; only the latest archive is kept under its
    md5, so the row can name an archive whose bytes are gone, and retention is
    an open gap for the designed store too; a CI's commit must be on a branch
    of that repository, so a pull request's head from a fork is not found; a
    check stays on the node that made it, so the CI must name one node's host
    and not the DNS alias; `psql` and, for a git source, `git` must be on
    every node, with no named test for the missing-binary case; and none of
    this orders a migration against in-flight DML - sge_worker.md §10 says not
    to roll a schema change through a cluster under heavy write load on the
    tables it touches. Sources: sge_worker.md §§3, 5 "A CI's plan, review and
    roll", 10; rdbm.md §§3, 6.

13. **What follows**
    Points forward without restating: chapter 11 takes the same commit through
    dry run, plan and approval, chapter 13 is the roll itself and `sg_history`
    as the operator interface, chapter 14 is the state check and the halted
    roll, and chapter 17 collects what is verified against what is not wired.
    Backed by the plan's own Part 2 table and by sge_worker.md §§4, 5, 7, 8,
    which are those chapters' sources.

## What no source provides

- No measurement of the transfer at all. The 1 MiB chunk size, the 30 s drop,
  the 1024 MiB cap and the fan-out-from-every-copy design are stated
  mechanisms with no number beside them: no transfer time for an archive of
  any size, no throughput, no observed archive sizes from the nightly. R3
  therefore forbids the chapter printing any figure here, and a reader asking
  "how long does a 200 MB script archive take to reach six nodes" gets no
  answer from any source.
- No stated bound on fan-out. The sources say every node is told to fetch at
  once so each copy becomes another sender, but nothing says how many
  concurrent pulls one node serves, what the origin's outbound cost is, or how
  this behaves past the three-node test rig. The test estate is three nodes;
  the design is described as if it scales.
- Nothing on archive retention for the shipped path. "Only the latest is kept"
  under `<fs_dir>/sge-zip/<md5>/` means the row can name an archive whose
  bytes no longer exist anywhere in the cluster. The sources name retention as
  a gap only for the *designed* archive store (rdbm.md §6), never for the zip
  source that actually ships, so the chapter has to raise it itself.
- No operating procedure for the credential files. `source_git_credentials`
  and `source_git_ssh_key` are "file paths, the file on every node" and that
  is the whole instruction: no owner, no mode (compare `node.key`, 0600, which
  secrets.md states), no placement tool, no rotation, no statement of what
  happens on a node that joins later and lacks the file. This is the chapter's
  weakest practical spot and no source fills it.
- No named test for a missing `git` or `psql` binary on one node mid-roll.
  sge_worker.md §1 states the requirement; 38_sge_worker.sh asserts nothing
  about its violation, so the failure shape is unknown.
- md5 is never justified. Nothing in sge, sge_worker.md or rdbm.md discusses
  why md5 rather than a collision-resistant hash for the archive tag and the
  transfer check, nor states that it is not a trust boundary. The book must
  say this on its own, as analysis, and tag it accordingly.
- Nothing tested for a git or zip source on the non-PostgreSQL binaries.
  sge/README.md says the library without a database feature keeps "the config
  and the script sources (files, git, zip)", but `sge-sqlite` and `sge-mysql`
  are documented as taking a directory argument and no example or test
  exercises a fetched source through them - which chapter 16 will need.
- No figure source. The transfer (origin, tag known ahead, peers fetching out
  of turn, a node dropped at 30 s) is the one thing in this chapter that wants
  a drawing, and no existing SVG or diagram in any source covers it.

## In the contract, in no source read

- "HTTP archive" - no HTTP or S3 script source exists. sge/README.md §"Next:
  blob and S3 storage" and sge/src/dbm_zip.rs specify it in detail and both
  end with the same sentence: nothing of it is built. Separately,
  sge_worker.md §10 records that YT Cluster has no HTTP way *in* either -
  starting a roll takes a database connection. The chapter can publish the
  design, tagged **design**, and must not let it read as a third shipped
  source.
- "signed package" - no signed script package exists. The only signatures in
  the sources are on sge's own distribution (the apt repository key,
  `sge-latest.tar.gz.sha256`, a detached `.sig` by the repository key,
  sge/README.md §Packages), which authenticates the tool, not the scripts it
  applies. A signed script archive is an explicit open gap: rdbm.md §6,
  "Archives are unsigned. yt already has node keys (`ConfigModule::Keys`) and
  az signatures, so signing a manifest digest is available, not new work" - in
  a file whose first line is "Analysis only - nothing here is implemented". If
  the plan meant the distribution's signature, the thesis row should say so;
  if it meant a signed script bundle, the row is wrong and should be corrected
  rather than satisfied by prose.
- "credentials by `*_secret` reference" - no script source reads the secret
  store. The shipped rule is a different shape and arguably a better one:
  credentials are kept out of the replicating config row by using ytserv's own
  database login, by keeping `source_git_credentials` and `source_git_ssh_key`
  as file paths whose files the operator places per node, and by refusing an
  https URL that carries a login at the statement (sge_worker.md §2). The
  `*_secret` convention is genuine - `bridge_to_secret`,
  `clickhouse_password_secret`, module B's `secret` for S3, with secrets.md
  stating that a secret's *name* is not a secret - but in this chapter's scope
  it governs the notification bridge, not the script source. Even the designed
  blob/S3 source says credentials "come from the environment the platform's
  own tools read, as git's do", i.e. `AWS_*` or a credentials file, not a
  `*_secret` row. The thesis row needs rewording.
- The thesis omits a shape that ships and is tested: `source_dir` on the
  origin, zipped there deterministically and carried as an archive
  (sge_worker.md §3; 38_sge_worker.sh W12). This is the shape an operator with
  a checkout on one box will actually use, and it is the one the plan's "git,
  zip or HTTP archive" does not name. Proposed as section 8 regardless, since
  it is supported; flagged here so the plan row can be widened to match
  reality.

## On the sources

Read in full: yt-cluster/sge_worker.md (51.9 K; §0, §1, §2 incl. the \"Never
in the row\" bullet list, §3 and its \"From git\" subsection, §4, §5 incl.
\"Notifying\" and \"A CI's plan, review and roll\", §10 \"Not
built\"/\"Tested\", §11); sge/README.md (22.8 K; §§Usage, Schema files,
Packages, Git as a script source, A zip archive as a script source, Next: blob
and S3 storage, YT Cluster); yt-cluster/rdbm.md (§§1-6); sge/src/dbm_git.rs
(module doc, `redact`, `without_userinfo`, `userinfo`, `cache_name`,
`ssh_command`, `materialize`, 21 `#[test]` names); sge/src/dbm_zip.rs (module
doc incl. §Safety and §\"Next: blob and S3 storage\", 7 `#[test]` names);
yt-cluster-lite/tests/topology/38_sge_worker.sh (the W1-W27 assertion header and
the W11/W12/W13 bodies, lines 460-560). Skimmed: yt-cluster/secrets.md §§The
rule, Roots, YT Cluster; yt-cluster/s3.md §Requirements (module B's `secret`);
sge/examples/ (16 directories; `tag/` is the `script_tag`-override example
this chapter can cite).  Versions to date the status tags with: sge 2.5.1
(sge/version.md), ytserv 1.21.7 (yt-cluster/version.md). sge_worker.md's own
header is dated 2026-11-04 against sge 2.3.0 / ytserv 1.20, so every \"works\"
row in it is two minor versions behind the tree and the chapter should date
its claims from the file, not from today.  Disclosure (R4): `sge/**` is MIT
and `yt-cluster-lite/tests/**` is PolyForm Noncommercial and public - quote both
freely with attribution, and the unit-test and W-check names are quotable
verbatim as assertions, which is where most of this chapter's **tested** tags
come from. `yt-cluster/sge_worker.md`, `rdbm.md`, `secrets.md` and `s3.md` are
**internal**: use them for shipped behaviour and mechanism, do not reproduce
their decision logs, dated deliberations or owner attributions. secrets.md is
additionally §Findings-restricted - this chapter touches only its §\"The
rule\" and the store-secret row, which are mechanism, and must not reach the
V1/V2/A8 finding rows.  Not used: vkrinitsyn.github.io/sge/ and /etcd/ site
copies (the plan's §\"Where the source material is\" names them as the wrong
source). Every file the plan's Part 2 row 10 names exists; nothing was
missing.  Existing files to replace rather than create:
cap/p2/09-where-scripts-come-from.md (1,070 bytes, stub, front matter `order:
410`, permalink and nav trailer already correct) and its Russian counterpart
cap/ru/p2/09-where-scripts-come-from.md (title already set: «Откуда берутся
скрипты»). cap/p2/10_status.md exists as an empty R2 table and must be filled
with the chapter, carrying `published: false`.  Section count: 13 H2 above.
The house trailers `## Examples`, `## Figures` and `## Sources` (Russian:
«Примеры», «Иллюстрации», «Источники») come after \"What follows\" as in p1/16
and p4/01, and are not counted in the 13.  Russian vocabulary fixed for this
chapter, per R8: «раскатка» for a roll (already the established term in the
written ru/ tree), «узел-источник (origin)» glossed on first use then `origin`
in code voice, and every identifier left as it is - `source_zip`,
`source_git`, `source_dir`, `script_tag`, `checksum`, `size`, `sge_history`,
`yt_config`, `*_secret`. Closers are the book's fixed «Где довод не работает»
and «Что дальше».  Size projection: 27,000 characters. Reasoning, not a target
- the mechanism sources are unusually dense for Part 2 (sge_worker.md §3 alone
is ~3.5 K of compressed prose that expands roughly threefold when its
conditions are stated, and 28 named unit tests plus 12 named W-checks give
nearly every claim a **tested** tag, which costs characters), but three
neighbours are drawing on the same well: the roll itself is chapter 13, plan
and approval is chapter 11, and the verified/not-built inventory is chapter
17. R8's \"a sentence is written once\" caps this chapter at its own subject -
the source, the tag and the transfer - so it lands above the part's median and
below the 30-35 K nominal. Run `cap/dupes.py` against p2/10, p2/11, p2/13 and
p2/17 together once all four are written; the transfer-and-tag vocabulary is
the likely collision.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Каталог - не тот источник, о котором кластер может договориться
2. Три источника, один порядок выбора - и ничто дальше их не различает
3. git: доступы оператора уже работают, а кэшем распоряжается сам sge
4. В истории остаётся коммит, а не путь к каталогу
5. Одна ревизия на всю раскатку, зафиксированная до первого узла
6. zip распаковывается на время запуска, и архив отклоняется, а не принимается
   на веру
7. В кластере источник становится передачей, и решает копия с origin
8. Каталог упаковывается детерминированно, поэтому тег говорит о файлах
9. Что раскатилось, записано в строке: `script_tag`, `checksum`, `size`
10. Доступов в строке нет никогда, а `*_secret` - это сторона уведомлений
11. Спроектировано, но не построено: загружаемый источник и подписанный архив
12. Где довод не работает
13. Что дальше
