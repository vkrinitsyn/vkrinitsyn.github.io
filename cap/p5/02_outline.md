---
published: false
---

# 5.02 `ytctl`: the console installer and operator - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 30 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **Three modes in one binary, and no path between them**
   Settles that ytctl is three programs chosen by flag - setup/uninstall CLI
   (`--batch`, `--purge`), setup wizard (`--setup`), control TUI (no flags,
   SECRET from `--secret`/env/`--pk`) - and that the wizard deliberately does
   not continue into the control TUI; the mode table and that sentence are
   verbatim design in yt-cluster/ytctl/README.md §Modes, repeated in the Modes
   block of the generated man page (yt-cluster/ytctl/ytctl.1.gz) and in
   yt-cluster/ytctl/tui-todo.md's opening paragraph.

2. **What it checks before it changes anything: GLIBC, PostgreSQL 14 to 19,
   and a binary that matches both**
   Settles the dependency half of the chapter's contract: `SUPPORTED_VERSIONS
   = 14..20` in yt-cluster/ytctl/src/consts.rs (so 14 through 19, with a unit
   test asserting it matches the built set), the hard exit on anything else
   via `EC_PG_VERSION = 22` in yt-cluster/ytctl/src/actions/utils.rs
   `pg_version()`, and the per-libc binary search - `action-check-file` /
   `action-check-postgres` / `err-action-check-so-found` in
   yt-cluster/ytctl/locales/en.yml - against the `ytserv-glibc2_35` / `2_34` /
   `musl` and `yt_cluster1_21-pgN-<libc>.so` variants named in
   yt-cluster/ytctl/PACKAGE.md.

3. **The eight steps of `--batch`, in the order it runs them**
   The chapter's spine: the numbered eight-step install - version and GLIBC
   check plus service role, config table schema, extension files and
   `conf.d/yt.conf`, `CREATE EXTENSION`, the config rows with their trigger
   and the `yt_join_gate`, the ytserv link and the `ytserver` unit, start plus
   a PostgreSQL restart when its config changed, then the job table, the
   optional extras and a test of the node - printed verbatim as the OVERVIEW
   section of yt-cluster/ytctl/examples.1 and of yt-cluster/ytctl/ytctl.1.gz.

4. **`--batch` is the primary mode because the primary caller is a script**
   Settles why the unattended path, not the wizard, is the one that is
   engineered: yt-cluster/ytctl/tui-todo.md opens with `--batch` as "the
   priority: scripts, packages and tests set nodes up with it", `--purge
   default` is the package's own pre-uninstall script
   (yt-cluster/ytctl/README.md §Purge), and the fan-out flags are built for
   callers - `--bootstrap <file>` plus `--deb` (scp then `apt install` then a
   remote `ytctl --batch` with this invocation's flags, keys from
   `YTCTL_SSH_KEY`/`YTCTL_SSH_PWD`), `--peers`, `--docker_bootstrap`,
   `--silent`, `--failfast`, `--safe` - all from yt-cluster/ytctl/ytctl.1.gz
   OPTIONS.

5. **"Shows every command it runs" means `-v`, `-n` and `--nosudo`, not the
   default**
   Settles the second clause of the contract against what the sources actually
   hold: the echo is three paired string families in
   yt-cluster/ytctl/locales/en.yml - `dry-run-sql` / `dry-run-service` /
   `dry-run-copy` under its own comment "fake the command" and `verbose-sql` /
   `verbose-service` / `verbose-copy` under "verbose the command" - plus
   `sudo-cmd`, `err-sudo-hint` and `err-sudo-example` for the `--nosudo` path,
   whose help line in yt-cluster/ytctl/ytctl.1.gz is "show root commands for
   manual execution instead"; no source states a default-on transcript, which
   is the gap pillar 25's wording hides (yt/pillars.md).

6. **The exit code is the whole interface for an unattended run**
   Settles how a script learns what happened: the 30-odd constants of
   yt-cluster/ytctl/src/exit_codes.rs, with the ones the newer subsystems
   added carrying their meaning in a doc comment - 32 `--skv-approve` refused,
   33 a `--users-db` database missing, 34 `--config-lint` found rows that do
   nothing, 35 `--db-remove` did not read detached in time, 36 sequences not
   switched, 100 unspecified - and that this namespace is not the `YT-Ennn`
   one that `docs.dbinvent.com/errors/<code>` documents
   (yt-cluster/ytctl/examples.1 §error codes).

7. **The wizard is thirteen checks with a fix behind each, and the fifth is
   five checks of its own**
   Settles what `--setup` actually is: the thirteen named rows built in
   yt-cluster/ytctl/src/tui/setup_wizard/mod.rs (GLIBC, PostgreSQL installed,
   extension binaries, extension in DB, YtServer service, tables with
   triggers, ClickHouse, users databases, ytserv build, DocumentDB, new
   cluster, zone, shard policy), the five statuses `[ ] [~] [+] [!] [X]`, the
   `WizardAction` confirm text each `[Enter]` runs, and the service row's own
   `[1/5]` binary presence through `[5/5] SQL yt_info('e')` sub-checks whose
   failures carry a "fix:" clause in the message.

8. **The control TUI keeps its own encrypted configuration, and shares the row
   with the web UI**
   Settles the boundary between the cluster's configuration and the
   operator's: the dashboard's clusters, nodes and reach live in ytctl's own
   table (default `public.ytctl`, not `yt_config`), one configuration per
   PostgreSQL instance, encrypted under the SECRET, connecting by default as
   the OS user over the local socket - the OVERVIEW paragraph of
   yt-cluster/ytctl/ytctl.1.gz - and the same table layout, AES-256 and
   32-byte base64 key format are read and written by yui, each side keeping
   the other's fields untouched, per ytcluster_ui/README.md §"One config with
   ytctl's TUI"; the cipher details and the honest cons of one shared key are
   in yt-cluster/ytctl/workflow.md §Encryption and ytcluster_ui/README.md's
   own "cons" list.

9. **Uninstall is a mode of its own, and `--dry_run` does not reach it**
   Settles the exit: `--purge default` stops and disables the service, deletes
   the working directory with the cluster WAL and removes the extension's
   `.so`, `.control` and `.sql` from the `pg_config` directories, never
   touches a database, prints `DROP EXTENSION ... CASCADE` for every database
   it replicates (`--drop-extension` runs them), needs neither the library nor
   ytserv so it works after itself, and is followed by a clean `--batch` -
   yt-cluster/ytctl/README.md §Purge and the `--purge` help in
   yt-cluster/ytctl/ytctl.1.gz, which also carries the warning that dry run
   does not affect purge.

10. **`--copy`: a node cloned with `pg_basebackup`, in ten steps that each say
    how to undo them**
    Settles the second install path, the one that starts from someone else's
    data: stop local PostgreSQL, rename its data directory to `_backup<date>`,
    commit the copy request as this node's position row on the source,
    propagate the roster row (refused when the source is a follower), take the
    base backup, record the source's position as the copy's window, undo the
    request, start PostgreSQL, clear the identity rows the snapshot carried
    over (`leader_uuid`, `term`, `data_version_dump`), write the backup's end
    - the `copy-step-1` through `copy-step-10` and `err-copy-step-*` strings
    of yt-cluster/ytctl/locales/en.yml, with the `sudo su - postgres` /
    `--copy_pgp_env` / `--nosudo` variant worked in
    yt-cluster/ytctl/examples.1 §1.1-1.2.

11. **Six locales, and an audit that proves only that the keys exist**
    Settles that every user-facing string is a key, not a literal:
    yt-cluster/ytctl/locales/ holds en, ru, de, fr, ja and zh at 473-476 lines
    each, and yt-cluster/ytctl/tests/audit_locale.sh compares the `t!("...")`
    keys in src against en.yml - a key used but undefined is an ERROR because
    the raw key would reach the user, a key defined but unreferenced only a
    WARNING - which is exactly as far as the check goes.

12. **What the nightly asserts about the installer, and what it never
    touches**
    Settles the evidence line by name: the LXC suite in yt-cluster-lite/tests/lxc/
    runs install, `--batch`, purge, reinstall and the negative paths in a
    disposable `ubuntu:24.04` container - `20_batch.sh` asserting the config
    table, the extension, the unit's presence, activity and binary;
    `30_purge.sh` the clean reinstall; `50_negative.sh` cases L5 (missing
    database, PostgreSQL stopped, an already configured node: exit 0 and
    change nothing unless `--force`), L2, L3 and L6 (exit 33,
    `--drop-extension` in every database), every run wrapped in `timeout` so a
    hang is a FAIL - and it stands at 99 checks, 0 failed, 2 minutes in the
    newest run of yt-cluster-lite/tests/nightly/results.yaml (20261130-040041, deb
    1.21.9), while yt-cluster-lite/tests/README.md's own table records that ytctl's
    TUI is not in the nightly at all and yt-cluster-lite/tests/nightly/coverage.md
    puts the crate at 78.1 % of 27,170 lines, 75.5 % from unit tests and 9.4 %
    from end-to-end suites.

13. **The agentic walk: how the terminal interface got its first real test**
    Settles how something interactive is tested when CI cannot see it: the
    design in yt-cluster/ytctl/test.md - a tmux driver (`tests/tui_drive.sh`),
    every screen snapped at 160x48 and 100x30, a fixture of two linked
    clusters and a bare node (`tests/tui_lab.sh`), five fixed questions per
    feature answered yes/partly/no with the snap that shows it - and its first
    result in yt-cluster/ytctl/test-report-2026-11-09.md: 4 severe, 10 warning
    and 1 low found and fixed during the run each with a named test, 16 more
    fixed the same morning, 2 low left open (O17, O18), and a "Not reached,
    and why" list naming the lab's limits (no systemd in a container, so the
    join, the build switch and the capability steps were never walked).

14. **Where the argument fails**
    Concedes, from the sources themselves: pillar 25's "showing every command
    it runs" is wider than the `-v`/`-n`/`--nosudo` strings support
    (yt/pillars.md against yt-cluster/ytctl/locales/en.yml); the wizard that
    pillar advertises had a fresh-node path that made `public.yt_config`
    before the extension and so never installed it, found by the walk and
    fixed as F2 (test-report-2026-11-09.md), and its join-an-existing-cluster
    and link steps are still open in tui-todo.md; neither TUI is in the
    nightly (yt-cluster-lite/tests/README.md), so the mode a human uses is the one
    with the least standing evidence; the LXC suite pins one Ubuntu image, so
    no rpm or EL9 install is asserted anywhere; `--dry_run` does not cover
    `--purge`, leaving the destructive mode the one with no rehearsal;
    `--batch` on a configured node is idempotent by refusal rather than
    convergence (50_negative.sh L5); and yt-cluster/ytctl/workflow.md
    contradicts itself - its W1-W6 tables still read "not implemented" for SQL
    terminal, SSH and provision while its own key tables above them list them
    as implemented - so that document cannot be read as a status report.

15. **What follows**
    Hands over: chapter 03 takes the Vue application built into the yui binary
    that `ytctl --ui` installs as a service (ytcluster_ui/README.md §Run as a
    service), 04 the dashboard this chapter only names, 05 the typed editor
    over one cell of `yt_config`; and points back to Part 1 chapter 29 for
    operating the cluster in SQL and chapter 11 for `--purge` as the way back
    to plain PostgreSQL, neither of which this chapter restates.

## What no source provides

- No wall-clock for an install: the LXC suite's 2 minutes covers install,
  purge, reinstall and the negative cases together
  (yt-cluster-lite/tests/nightly/results.yaml), and nothing measures `--batch` on
  its own, on a real host or at a given PostgreSQL size.
- No stated behaviour on a host without systemd beyond the wizard's `[3/5] no
  systemd unit`, and no non-Linux story for ytctl at all;
  ytcluster_ui/README.md says the web UI runs on Windows and manages Linux
  nodes, and there is no equivalent sentence for ytctl.
- No install check outside one image: yt-cluster-lite/tests/lxc/env.sh defaults to
  `ubuntu:24.04`, so the rpm, the EL9 glibc 2.34 build and the musl tarball
  are built and published but their install path is asserted nowhere.
- No mid-install recovery story: nothing says what state a host is in when
  step 5 of the eight fails, whether the steps already run are left behind, or
  whether `--purge` is safe at that point.
- No operator-facing table of process exit codes: they exist only as constants
  in yt-cluster/ytctl/src/exit_codes.rs, while the published error
  documentation (docs.dbinvent.com/errors) covers the `YT-Ennn` namespace
  instead.
- No interaction rules for `--silent`, `--yes`, `--force`, `--safe` and
  `--failfast` together; the only hint is a combined condition in
  yt-cluster/ytctl/src/actions/config.rs, which is code, not a contract.
- No evidence that the de, fr, ja and zh strings were reviewed by a speaker;
  audit_locale.sh checks key presence against en.yml only, so a wrong
  translation is invisible to it.
- No screens the book can reproduce: yt-cluster/ytctl/test-snaps/ is excluded
  from git, so any figure of the wizard or dashboard has to be rebuilt from
  the code's own strings rather than cited.
- No coverage figure for the TUI alone, and none for the installer alone: 78.1
  % is the whole ytctl crate.
- No stated supported-upgrade matrix for ytctl itself: PACKAGE.md gives the
  version-bump rules and the `ALTER EXTENSION ... UPDATE` ordering, but not
  which old node versions a new ytctl is allowed to meet.

## In the contract, in no source read

- "Every command shown" as an unconditional property. The sources support an
  echo of SQL, service and copy commands under `-v` and under `-n`
  (`verbose-*` and `dry-run-*` in locales/en.yml), and root commands printed
  for manual execution under `--nosudo` (`sudo-cmd`, `err-sudo-hint`,
  `err-sudo-example`). Nothing states that an ordinary `--batch` run prints a
  transcript of what it did. The chapter must state the flag, not the
  property.
- Pillar 25's "walks you through installing a node in a console UI ... then
  installs the extension, the configuration table and the service" as a
  settled capability. The wizard's fresh-node path did not install the
  extension at all until finding F2 on 2026-11-09, three of its steps (a node
  joining an existing cluster, clusters linked, the new cluster's alias) are
  open in tui-todo.md, and the wizard is verified by hand and not in the
  nightly. This is Shipped-with-named-gaps, not Tested.
- `--batch` converging an already-configured node to the flags given. The only
  source on repeat installs says the opposite: an existing `ytserver` unit
  cancels the setup unless `--force` (yt-cluster-lite/tests/lxc/50_negative.sh,
  case L5).
- The plan's named source `ytcluster_ui/README.md` §ytctl TUI does not exist
  under that heading. The section is "One config with ytctl's TUI" and it
  covers only the shared encrypted config row, not ytctl's modes, checks or
  batch install; the chapter's real sources are the ytctl subtree in
  yt-cluster/, which the plan's Part 5 source list does not name.
- Any claim that the control TUI's monitoring, health or alert views are this
  chapter's content. workflow.md documents them view by view, but the plan
  gives the dashboard to chapter 04 and configuration editing to chapter 05,
  so those sources are cited there.

## On the sources

Read in full: yt-cluster/ytctl/README.md (10.3 K, the mode table, batch, users
databases, purge, join approval, cluster linking), workflow.md (16.5 K),
tui-todo.md (11 K), test.md (7.2 K), test-report-2026-11-09.md (15.3 K),
PACKAGE.md (5.5 K), examples.1 (6 K), man-examples.md, and the generated man
page ytctl.1.gz expanded (about 25 K of option text, the authoritative flag
list). Read in part: src/exit_codes.rs, src/consts.rs (`SUPPORTED_VERSIONS =
14..20`), src/actions/utils.rs `pg_version()`, src/tui/setup_wizard/mod.rs
(the 13 checks, the statuses, `WizardAction`, the `[n/5]` service sub-checks),
src/output.rs, locales/en.yml (475 lines; the dry-run, verbose, sudo, check
and copy-step families), tests/audit_locale.sh, tests/README.md,
tests/tui_bench.sh header. Also yt-cluster-lite/tests/lxc/README.md,
lxc/50_negative.sh, lxc/20_batch.sh, nightly/results.yaml (newest run
20261130-040041: lxc 99 passed, 0 failed, 2 minutes, deb 1.21.9 published),
nightly/coverage.md (run 20261128-040032: ytctl 27,170 lines, 78.1 % covered,
75.5 % unit, 9.4 % end-to-end), README.md lines 47 and 54. Plus
ytcluster_ui/README.md (7.8 K) and vkrinitsyn.github.io/yt/pillars.md pillar
25. Style model: cap/p1/16-consistency-as-configuration.md (29.9 K, 14 H2 plus
Examples and Sources) and cap/p4/01-the-glue-moved-into-the-database.md (15.8
K); Russian fixed titles taken from cap/ru/p1/16: «Где довод не работает»,
«Что дальше». Three notes on the plan. (1) Part 5's source-volume estimate
(~95 K, \"thinnest\") counts ytcluster_ui, nocode and vue-plan only and omits
the yt-cluster/ytctl subtree, which alone supplies over 90 K of specific
material for this chapter; hence adequacy abundant, and a 30 K projection
rather than the part's low baseline. (2) The plan's source name for this row
is wrong, see unsupported item 4. (3) R4: yt-cluster is an internal
repository, so tui-todo.md's \"Decisions (owner, 2026-11-08)\" block and the
test report's per-finding log are used as mechanism and status, not reproduced
as a decision log or a dated deliberation; the fixed defects themselves are
the project's own published-style findings with named tests, which R2 treats
as content. One further caution for whoever writes it: workflow.md's W1-W6
status lines are older than the key tables in the same file and disagree with
them, so status in this chapter must come from tui-todo.md, the test report
and the nightly, never from workflow.md's W sections.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Три режима в одном бинарнике, и перехода между ними нет
2. Что проверяется до первого изменения: GLIBC, PostgreSQL 14-19 и бинарник,
   подходящий к обоим
3. Восемь шагов `--batch` в том порядке, в котором они выполняются
4. `--batch` - главный режим, потому что главный вызывающий - это скрипт
5. «Показывает каждую команду» - это `-v`, `-n` и `--nosudo`, а не поведение
   по умолчанию
6. Для неинтерактивного запуска весь интерфейс - это код выхода
7. Мастер - это тринадцать проверок с исправлением за каждой, а пятая сама
   состоит из пяти
8. Управляющий TUI хранит свою конфигурацию зашифрованной и делит строку с
   веб-интерфейсом
9. Удаление - это отдельный режим, и `--dry_run` до него не доходит
10. `--copy`: узел, склонированный через `pg_basebackup`, - десять шагов, и
    каждый говорит, как его отменить
11. Шесть языков и проверка, которая доказывает лишь наличие ключей
12. Что ночная сборка утверждает об установщике и чего она не касается вовсе
13. Агентный проход: как терминальный интерфейс впервые по-настоящему
    проверили
14. Где довод не работает
15. Что дальше
