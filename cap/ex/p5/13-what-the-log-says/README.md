# 13-what-the-log-says - `yui`'s own log of a suite's set-up, and the one kind of line that names a person

**Class: Verified** - the lines below are `yui`'s own standard output, as
suite S7a's log carries it in the lab run of `yui`'s suites
(`tests/run.sh`, 2026-12-06 23:52 UTC), read in `target/suites/s7a.log`
under the `yui` tree on lab3. The runner appends `yui`'s log to a suite's
log when the suite fails, and S7a failed (chapter 08), so this is the one
suite log of the run that holds it. Trimmed where marked. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. Nothing was run
on the authoring machine.
**Requires:** to read: nothing. To see the same: `KEEP=1 tests/run.sh s7a`
on a docker host, or the log of any `yui` service.

**Chapter:** 5.13, *Audit in the interface*
**Supports:** the section *What `yui` records of its own acts: log lines* -
which operations leave a line, and that only a sign-in's line names the
person.

## What it shows

The first twelve lines of `yui`'s log in that run, as the suite's set-up
drove it - a Root made, a cluster discovered, a node added, a user made and
signed in:

```
connecting to db: postgresql://postgres:***@pg:5432/postgres
[11111111-1111-4111-8111-111111111111] got SSH client connection...
[11111111-1111-4111-8111-111111111111] got PGSQL client connection...
stored to db [6421]
add node at cluster: 5c046e60-5bb4-4693-b051-b057d248aea1
[live] connecting ssh to pg:5432:22
connecting to db: postgresql://postgres:***@pg:5432/postgres
[live] got SSH client connection...
[live] got PGSQL client connection...
stored to db [6793]
stored to db [6911]
stored to db [6953]
registered login: u1x21
registered login: root
init: c1x22
[... the same pattern for each test's own cluster and user, cut ...]
```

`pg` is the fixture's PostgreSQL container, `11111111-...` the stub's node,
`live` a node the suite adds by name; `u1x21` and `c1x22` are the suite's
generated names. Each line, read for what an audit would ask:

| line | the act | names who did it |
|---|---|---|
| `connecting to db: ...` | a connection made, the password redacted | no |
| `stored to db [<bytes>]` | `yui`'s configuration row saved | no |
| `add node at cluster: <cid>` | a node added to a cluster | no |
| `registered login: <login>` | a sign-in | yes |
| `init: <name>` | a cluster made by `/c/init` | no |

## What to look for

- **One line in five names a person.** A sign-in says who; every act after
  it says what, and not by whom. The node added three lines above the
  sign-in was added by a Root this log does not name.
- **What is absent.** The suite's requests that fail with 404 leave no
  line; neither would a job, a statement through `/sql`, or a command
  through `/cmd` that succeeded.
- **A byte count, not a change.** `stored to db [6421]` says the row was
  saved and how large it was; nothing says what in it changed.

## What it cannot show

- **A log over time.** This is a test's few seconds; what a host keeps, and
  for how long, is the host's.
- **The lines of operations S7a does not make.** Pause, purge, a table's
  settings and a host key accepted print lines too (the chapter's table);
  none of them is in this run's kept logs.

## Source

`target/suites/s7a.log` of the lab run; the lines' sources in `yui` at
`f1f521f`: `src/ytc/db.rs` (`connecting to db`, `stored to db`),
`src/ytc/node.rs` (`got ... client connection`), `src/ytc/node_api.rs`
(`add node at cluster`), `src/ytc/auth.rs` (`registered`),
`src/ytc/config.rs` (`init`).
