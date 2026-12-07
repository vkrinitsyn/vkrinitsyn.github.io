---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "02"
order: 502
title: "`ytctl`: the console installer and operator"
permalink: /cap/5/02-ytctl-the-console-installer-and-operator/
---

# 02. `ytctl`: the console installer and operator

> `ytctl` is YT Cluster's own installer and terminal console, and it is a
> program of its own with its own documentation. This chapter is about the
> places where `yui` meets it: `yui` runs `ytctl` over SSH to set a node up and
> to take one down, `yui` and `ytctl`'s console read and write one
> configuration row, and `ytctl` is what installs `yui` as a service on a
> node. The reader should finish able to say what `yui` sends to a host when
> it provisions or purges a node, what comes back, how the shared row stays
> whole when two programs save it, and what of `ytctl` the browser does not
> show at all.

## Three places `yui` meets `ytctl`

`yui` does not link `ytctl` and does not call it as a library. The two meet in
three places, each of which `yui`'s own code makes explicit:

| where | what `yui` does | route or file |
|---|---|---|
| setting a node up | renders a shell script, sends it over SSH, runs it with `sudo`; the script ends in `ytctl --batch` | `POST /c/exec/{cid}/provision`, `src/ytc/provision.sh.hbs` |
| taking a node down | runs `ytctl --purge` over SSH, then drops the extension itself | `POST /c/purge/{cid}/{node}`, `POST /c/purge/{cid}` |
| its own configuration | reads and saves the same encrypted row `ytctl`'s console uses, when both are started on it | `src/ytc/config.rs`, `README.md` §One config with ytctl's TUI |

There is a fourth, older kind of meeting: the monitoring reads of chapter 04
are `ytctl`'s reads, copied into `yui`'s source so that `yui` need not build
`ytctl` to make them. That is shared code, not a call, and chapter 04 covers
it.

The rest of `ytctl` - its wizard, its terminal dashboard, its modes and their
checks - is `ytctl`'s own subject. `yui` shows none of it.

## Provisioning: `ytctl --batch` over SSH

An Admin of a cluster adds a node by posting the node's record - host, SSH
port, user, password or key, PostgreSQL URL, the node's id - to
`/c/exec/{cid}/provision`. `yui` then does five things, and reports each as a
step with its standard output, its standard error and whether it succeeded:

1. connects to the host over SSH with the password, the node's key, or the
   cluster's shared key;
2. renders `provision.sh.hbs` with the node's values;
3. writes the script to `/tmp/yt-cluster.sh` on the host, base64-encoded on
   the way so that no quoting of the script's text is needed;
4. runs it under `sudo -S`, with the password on the command's standard input
   and never on its command line;
5. removes the script (in a release build), and, when the request says so,
   stores the node in `yui`'s configuration and connects to it.

The script itself is short. It refuses to run as anyone but root, prints
`pg_config --version`, installs `curl` and `gpg` if the host lacks them, adds
the `yt-cluster` APT repository with its signing key unless the host already
lists it, installs the `yt-cluster` package, optionally writes a `pgbouncer`
configuration, and ends:

```sh
ytctl --batch -U <pg_user> -d <dbname> -i <node uuid> [--bind :<port>] \
  --max-prepared-transactions <n> [--pgbouncer <file>] --force --silent
```

**Shipped**; **tested** by suite S11 `c2_provision_a_node` on three
`dbinvent/yt` containers in the lab run.

Two values in that line are `yui`'s decisions, and each was a defect before it
was one. `-d` is the node's catalog - the database the node's record names as
`pg_db`, `postgres` unless set - and not the database in the node's
PostgreSQL URL, which is an application's and where the cluster refuses a
node's configuration. Only when no catalog is named does `yui` take the URL's
database, without its parameters. And `--bind` is passed only when the node's
recorded `ytserv` port is above 1000; otherwise `ytctl`'s own default stands.
**Shipped**; the first is one of the defects S11 found and its fix is what S11
now runs.

`--force` and `--silent` mean that the run does not stop to ask and does not
draw. What the operator gets back is the script's standard output and error,
as text, in the step named "Run provision script". `yui` does not parse it:
success is the script's exit status.

A second, narrower route installs only the package on a node `yui` already
reaches: `POST /c/exec/{cid}/{node}/install` runs `sudo apt install -y
yt-cluster` over the held SSH session. **Tested** by S11
`c1_install_yt_cluster_over_the_held_ssh`.

Both routes speak APT. The script writes an APT source and calls `apt-get`;
the install route calls `apt`. A host that installs with `dnf` is not
provisioned by `yui`. **Derived** from the script and the handler.

*Example: `ex/p5/02-provisioning-a-node/`.*

<figure>
<img src="/cap/img/p5-02-provision.svg" alt="the caller's POST, yui's five numbered steps over SSH, the script on the host ending in ytctl --batch with its flags, and the answer as a list of named steps">
<figcaption><b>Figure 5.02.1.</b>
Provisioning one node: the request, the five things `yui` does with it, the
script those steps run on the host with its last line in full, and the
answer the caller gets back.
</figcaption>
</figure>

## Purging: `ytctl --purge`, then the databases

Purge is where `yui` does more than `ytctl` does, on purpose. For one node,
`POST /c/purge/{cid}/{node}` runs three steps and reports each:

| step | what `yui` does |
|---|---|
| PostgreSQL directories | asks the node's PostgreSQL for `PKGLIBDIR` and `SHAREDIR` from `pg_config`, because the `pg_config` on the host's path may be another major version's |
| `ytctl --purge` | runs `ytctl --purge '<libdir>:<sharedir>/extension'` over SSH, with `sudo -n` unless the SSH user is root |
| `DROP EXTENSION yt_cluster` | connects to every database of the server that allows connections, and in each that has the extension runs `DROP EXTENSION IF EXISTS yt_cluster CASCADE` |

The last step is `yui`'s own, because `ytctl --purge` leaves the databases
alone. When all three succeed, the node is removed from `yui`'s configuration
and the row is saved; when one fails, the node stays in `yui` and the steps say
which. `POST /c/purge/{cid}` does this for every node and drops the cluster
from `yui` only when every node went cleanly. Only Root, or an Admin listing
the cluster, may purge. **Tested**: S16 `c1_a_node_is_purged` and
`c2_the_cluster_is_purged`, run last in the suite because the second ends the
cluster, and S16 `a1` for who may.

Purge has no preview. It is one POST, it is not undone, and there is no
confirmation in the route: the caller is trusted to have meant it. No page of
the application offers it today (chapter 01), so the caller is a script or a
test.

*Example: `ex/p5/02-purging-a-node/`.*

<figure>
<img src="/cap/img/p5-02-purge.svg" alt="three purge steps in a row - the server's directories, ytctl --purge over SSH, DROP EXTENSION in every database - and the two outcomes: the node dropped from yui, or kept with the failing step named">
<figcaption><b>Figure 5.02.2.</b>
A node's purge as the three steps the answer reports, with the statement
or command each sends and whose step it is, and the two ways it ends.
</figcaption>
</figure>

## One configuration row, two programs

`ytctl`'s console keeps the clusters it watches - their nodes, how to reach
them - in an encrypted row of a table in the PostgreSQL it runs against. `yui`
keeps its own configuration the same way. The two formats are one format, and
`yui`'s README tells an operator how to make the two programs share one row:
start `yui` with the console's database (`--db`), table (`--config`),
instance id (`--uuid`) and key file (`--key`).

What makes that safe is in `src/ytc/config.rs`:

- **The same layout.** One row per instance: `instance uuid` as the key,
  `config bytea`, `checksum bytea`.
- **The same seal.** The row is `YTC2`, an 8-byte version, a 12-byte random
  nonce, then the JSON sealed with AES-256-GCM. The key for the row comes from
  the 32-byte key file by HKDF-SHA256, and the additional data binds the
  ciphertext to the instance id and the version, so a row copied from another
  instance does not open, and an older copy of this one - a rollback - is
  refused once a newer one has been read in the process. The checksum is an
  HMAC-SHA256 of the JSON. A row in the first, older format is still read,
  and written again in this one at once.
- **The same key file.** 32 bytes, base64, between `KEY` lines.
- **Each keeps the other's fields.** `yui` carries every field of the JSON it
  does not know - the console's per-cluster environment, a node's PostgreSQL
  port, the sampling interval - as it found them, and writes them back
  unchanged. None of them reaches a browser: a node sent to the page is
  screened first, and the screen drops them with the secrets.
- **A console-made row is completed once.** The console makes no certificate,
  address or port for `yui`. At its first start on such a row, `yui` makes a
  self-signed certificate and takes `127.0.0.1:8083`, and stores them, so the
  next start serves the same certificate.

**Shipped**. The format's test vector is shared - the same key, JSON and nonce
make the same bytes in both programs - and the field-keeping and completion
are covered by `yui`'s unit tests, which no recorded run of this book's
evidence includes. The test that starts both programs on one row is
`ytctl`'s, and it is marked to be run by hand.

Two writers on one row need a rule for the race. `yui`'s save is a
compare-and-swap: it updates the row only where the checksum is still the one
it read, inside one transaction, and one save at a time within the process. A
save that finds the checksum changed is refused with an error. **Shipped**;
`src/ytc/db.rs`. Nothing merges two programs' changes: the second writer
loses its save, and learns it from the error.

*Example: `ex/p5/02-the-shared-row/`.*

<figure>
<img src="/cap/img/p5-02-sealed-row.svg" alt="the key file feeding one HKDF key per purpose; the row's config bytes as YTC2, version, nonce and ciphertext with their associated data; and two programs saving through one update that matches the checksum read, the second writer refused">
<figcaption><b>Figure 5.02.3.</b>
The shared configuration row: the purposes one key file is split into, the
layout of the sealed bytes and what binds them, and the save both programs
go through, with the second writer's refusal.
</figcaption>
</figure>

## `ytctl` installs `yui`

The last meeting runs the other way. On a YT Cluster node, `ytctl --ui`
installs the `yui` package beside `yt-cluster` and runs it as `yui.service`,
with a key and an instance id `ytctl` makes once and keeps in
`/var/yt-cluster`, against the node's own PostgreSQL over its local socket and
a table `public.ytcc_cfg`. That is `yui`'s README describing `ytctl`'s
behaviour; this book has not read it in `ytctl`. What `yui` does at that first
start, with nobody to answer its questions, is chapter 03's.

## Where the argument fails

**The installer's output is a transcript, not a result.** `yui` reports
whether the provisioning script exited zero and hands back its text. What
`ytctl --batch` checked, what it changed, and why it stopped are in that text
and nowhere else; a script calling `yui` has to read prose to learn more than
pass or fail.

**APT only.** Neither route provisions a host that does not use APT.

**No rehearsal of a purge.** The route has no dry run and no confirmation, and
it removes the extension with `CASCADE` from every database that has it.

**The shared row is shared trust.** One key file opens the row for both
programs, and a person who can read it can read every node's URL and key in
both. That is the design's stated con, not a defect, and the reason the key
file is the one thing to protect on a `yui` host.

**The two-program path has no recorded run.** The format is shared by a test
vector and the field-keeping is unit-tested in `yui`, but the test that runs
both programs on one row is manual, and no run of it is on record.

## What follows

Chapter 03 is the `yui` that `ytctl --ui` installs: the binary, the Vue
application in it, its first start and its service unit. Chapter 04 is the
monitoring reads `yui` took from `ytctl`. Chapter 06 is what a node must have
before `yui` can manage it, much of which `ytctl --batch` is what provides.

## Examples

Two are **verified**: suites of `yui`'s own, as the lab run logged them,
with the script and statements read from the published source. One is
**illustrative**: the configuration row's format, read from the code, with
no output, because no run of its unit tests was read. `ex/README.md`
defines the classes.

- `ex/p5/02-provisioning-a-node/` - the provisioning request, the script
  `yui` renders for it in full with its last line, how the script is sent
  and run, and the step names the answer carries. Suite S11's run shows a
  wrong SSH password stopping at `SSH Connect` and the right one ending with
  the extension on the node. It marks that the script's own output is not in
  the log and no host without APT is tried.
- `ex/p5/02-purging-a-node/` - one POST, and the query, the command and the
  statements behind each of its three steps. Suite S16's run purges one node
  and then the rest, checks the extension gone from every database and the
  node and cluster gone from `yui`. It marks that no step fails in the run.
- `ex/p5/02-the-shared-row/` - the table, the bytes of the sealed row, the
  associated data that binds it to an instance and a version, the checksum,
  the compare-and-swap `update`, and the unit tests that cover the format by
  name. It marks that none of them was read as run and the two-program test
  is manual.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `README.md` - §Run as a service (`ytctl --ui`, `/var/yt-cluster`,
  `public.ytcc_cfg`), §One config with ytctl's TUI.
- `src/ytc/node_exec_api.rs` - `provision`, `provision_db` and its unit test,
  `install_yt_cluster`, `sudo_command`, `stdin_for_sudo`, `bind_arg`.
- `src/ytc/provision.sh.hbs` - the script.
- `src/ytc/purge_api.rs` - the module doc, `purge_one`, `purge_node`,
  `purge_cluster`, the access test.
- `src/ytc/config.rs` - `Other`, `[ytcc2]` (`YTCC2_MAGIC`, `purpose_key`,
  `ytcc2_seal_row`, `ytcc2_open_row`, `ytcc2_seen`, `ytcc2_checksum`),
  `complete_tui_made`, `NodeConfig::screen`; the `[tui]` and `[ytcc2]` unit
  tests (the shared vector, a TUI-made row, the TUI's fields kept).
- `src/ytc/db.rs` - `store_config` (the checksum compare-and-swap, the save
  guard); `src/schema.yaml`.
- `release-notes/0.4.0.md` - the row's second format, one key per purpose.
- `tests/SUITES.md` - the `[provision]` and `[pause]` rows; suites S11 and S16
  in the lab run of 2026-12-06/07 (`target/suites/s11.log`, `s16.log`).

External: none. `ytctl`'s own documentation is the place for `ytctl`; this
chapter cites only what `yui` sends it and reads back.

<!-- nav -->
*[&larr; 5.01 Why a cluster needs a face, and why SQL stays the API](01-why-a-cluster-needs-a-face-and-why-sql-stays-the-api.md) &middot; [up: Part 5](00-part.md) &middot; [5.03 The web UI, built in &rarr;](03-the-web-ui-built-in.md)*
<!-- /nav -->
