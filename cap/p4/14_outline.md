---
published: false
---

# 4.14 The lite node as a leaf AZ - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 30 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **A lite node has no az**
   The chapter's own title term is retired before the first paragraph: the
   shipped leaf names no az, has no setting for one, and is told which az it
   is taken to be in by the cluster node it signed in through -
   `yt-cluster-lite/yt-core/README.md` §No az, the file header of
   `yt-cluster-lite/yt-core/src/core/store.rs` ("A lite node has no az",
   `my_az` answers with none, `ABOVE` is the empty string), and the owner's
   2026-11-13 correction recorded in `yt-cluster/yt-lite.md` §2;
   `yt-cluster/ytserv/src/state/link/mod.rs` states the other side of it - no
   `Z` row, no roster entry, counted in nothing.

2. **One database, one node, and nothing below it**
   What the thing actually is, in the four forms that shipped: `yt-lite`
   beside one PostgreSQL instance (feature `service`), the library inside an
   application on Turso (feature `turso`), the SQLite loadable extension `yt`
   (`yt-sqlite`), and `yt-lite-mysql` (feature `mysql`) -
   `yt-cluster-lite/README.md` §Modules, `yt-core/README.md` intro and
   §§Beside MySQL, Inside an application, `yt-sqlite/README.md`; engine choice
   itself belongs to chapter 13 and the hybrid topology to chapter 15, and
   this section says so rather than repeating them.

3. **What went open, and where the line falls**
   The split is published, not described: `DBinvent/yt-cluster-lite` under MIT
   holds the three protos, the C extension and the leaf, while the cluster
   protos, `ytserv` and `ytctl` stay closed - `yt-cluster-lite/README.md`,
   `LICENSE`, `COPYRIGHT`, `SECURITY.md`, `SBOM.md` (CycloneDX per project,
   `cargo audit` and Trivy on every push), the public/private table of
   `yt-cluster/yt-lite.md` §1, and the line counts of `yt-core-proto/proto/`
   (base 170, db 161, link 160).

4. **The proto split: one `Link` service, three calls**
   `signin` offers a CA and gets a grant, `fetch` takes what crossed down,
   `deliver` sends what goes up; `db.LocalGrpc` is what the C extension speaks
   to the node beside the database; `cluster`, `wal`, `ping`, `leader`, `rg`
   and `skv` stayed private, and `skv_approve`, `DbCommitEntity` and
   `DbRollbackEntity` moved out of `db.proto` before it was published -
   `yt-core-proto/README.md` §What is in it, `yt-core-proto/proto/link.proto`
   and `db.proto`, `yt-cluster/yt-lite.md` §3 with its "Applied" note.

5. **The link code has one copy, and the cluster's server compiles it in
   place**
   Four shared files (`pos`, `route`, `relay`, `signin`) and four replaceable
   ones (`store`, `members`, `calls`, `offer`), about 1,100 lines in
   `yt-core/src/core/`; `ytserv` symlinks that directory, compiles the four
   shared files by `#[path]` and none of the lite versions, and its build is
   the only contract check there is - `yt-core/src/core/mod.rs`,
   `yt-core/README.md` §The link, `yt-cluster/ytserv/src/state/link/mod.rs`
   (the table of what it takes from each file), and the
   replaceable-files-against-a-trait comparison in `yt-cluster/yt-lite.md`
   §5.2.

6. **Checkin here is local: no party, no broadcast**
   The leaf is its own leader: each committed batch takes the next position,
   term and subterm locally, nothing above takes part in the commit, and a
   term holds at most 131,070 subterms before a new one starts -
   `yt-core/README.md` §yt-lite ("Commits"), `yt-core/src/core/store.rs`,
   `yt-cluster/yt-lite.md` §2 - which is the sentence that refuses Part 1
   chapters 14 and 16 on this node: a committed row exists on the device alone
   until the relay passes it up (derived, no source measures the window).

7. **Capture is a trigger into an outbox that commits with the row**
   Three triggers per table write each row change as JSON into `yt_outbox`,
   committing and rolling back with the row, savepoints included; on
   PostgreSQL the C extension does the same job over the unix socket; the loop
   guard is the apply deleting its own outbox rows inside its transaction, and
   `INSERT OR REPLACE` is the shape that goes up wrong - `yt-sqlite/README.md`
   §Use and §Limits, `yt-core/README.md` §§yt-lite, Inside an application,
   Beside MySQL, `ytpgc/README.md` intro, `yt-cluster/yt-lite.md` §§8.1, 8.3.

8. **Self-healing is two cursors, and a batch sent twice costs only the
   transfer**
   Up: ask the node above where it is, send from there, keep the rows until
   the answer has passed them. Down: fetch from the node's own cursor, apply
   and move it in one transaction. Every receiver skips what is at or below
   its cursor, so a re-send changes nothing - `yt-core/src/core/relay.rs` (its
   header, and the limits `BATCH_ROWS` 500, `MAX_EXAMINE` 5000, `MAX_ROUNDS`
   20, `CALL_TIMEOUT` 60 s), `yt-core/src/core/members.rs` (the leaf's
   `after_apply` does nothing), `yt-core/src/main.rs` (a turn a second),
   `yt-cluster/yt-lite.md` §2.

9. **A table crosses only when both sides say so**
   Above: a table crosses only if it is routed and the az of the node the leaf
   signed in through holds or may write it, with `no_up`/`no_down` per
   direction and every routed table crossing in a cluster with no azs. Below:
   only with an A row in the leaf's own config table, re-read within two
   seconds. Both are one pure function with unit tests -
   `yt-core/src/core/route.rs` (`crosses_lite`, `accepts_lite`, `role_for` and
   their asserts), `yt-core/README.md` §Tables, `yt-sqlite/README.md` §Tables
   and names, and the three counters `rows_not_synced_here`,
   `rows_not_held_here`, `rows_missed_here` in `yt-core/README.md` §yt_info().

10. **Admission is one approved CA, renewed every minute**
    The cluster needs no entry for the leaf: it makes its own CA at first
    start, logs a fingerprint, the operator runs `ytctl --skv-approve <uuid>
    --fingerprint <fp>`, the cluster countersigns, and from then on fetch and
    deliver are TLS 1.3 - `yt-core/README.md` §Linking it to a cluster,
    `yt-sqlite/README.md` §Linking, `yt-core/src/core/signin.rs` (the framed
    byte layouts both sides sign, `PROOF_DOMAIN`, `CONT_DOMAIN`), and the
    upper side in `yt-cluster/ytserv/src/state/az.rs` - admission held in
    memory for 300 s (`LITE_ADMITTED`), the leaf signing in every 60 s, in no
    roster.

11. **What the leaf must declare before a row can cross**
    The leaf owns its schema and its column types: the `migrate` setting
    applies sge's own files locally (`S*.yaml` through `schema_guard_tokio`,
    `V*`, `R*`, each kept in `yt_migrations` by MD5) and then sets up every
    table with a primary key, with the cluster's PostgreSQL types kept in
    `yt_columns`; a value goes up with its PostgreSQL type id and comes down
    cast to the local column's type, a value that does not read as its type
    refuses the batch (`YT-E081`) - `yt-core/README.md` §§Migrate then sync,
    Inside an application (Types, Down), Beside MySQL (Types),
    `yt-sqlite/README.md` (`yt_migrate`), and `yt-cluster/yt-lite.md` §9 gap
    U2, which this closed.

12. **The limits, and which of them are deliberate**
    One database per instance, refused with SQLSTATE `0A000` naming the full
    version; a leaf is a leaf, so nothing goes further down; one hop, so rows
    the cluster itself received over a link are not passed on; a schema change
    is not followed by itself; and a local write to a table that comes down is
    not refused and has no read-only guard - `yt-core/README.md` §Limits,
    `yt-sqlite/README.md` §Limits, `yt-cluster/yt-lite.md` §§6.1-6.3 and
    §16.5, where the last two are the ones the source itself marks as not
    built rather than as design.

13. **Checked: a leaf on a cluster, three engines, and a cluster mid-upgrade**
    The named public checks and exactly what they assert:
    `yt-cluster-lite/tests/hier/85_lite.sh` L1-L9 (approval refused until the
    fingerprint matches, plaintext refused, rows both ways, a restart keeping
    the CA, the A row gate), `87_load.sh` P1-P6 with pg, Turso and SQLite
    leaves - 98 checks each, 3 nodes under pgbench, 1 M rows, 10,000 accounts,
    600 s, 100 transactions per leaf, six dumps compared - `88_converge.sh`,
    and `86_mixed.sh` M1-M4 for a 1.20/1.21 cluster (`YT-E077`, `YT-E078`);
    with the honest note that `hier/run_all.sh`'s default sequence, which the
    nightly runs, is the nine scripts before them.

14. **Where the argument fails**
    Concedes what the sources concede: nothing about the leaf is measured - no
    relay-turn latency, no catch-up time, no scale figure for leaves per upper
    node (`yt-cluster/yt-lite.md` §9 U5, "not measured"); two leaves writing
    one table is the case U3 was needed for and `87_load.sh` deliberately
    gives each leaf its own schema; routing across the link is per table, and
    nothing checks on arrival that a row belonged to the sender; the
    down-table guard trigger that §8.3 designed is not in the shipped limits;
    and the published checks are run on demand, not by the nightly.

15. **What follows**
    Chapter 15 takes the same leaf across engines - PostgreSQL, MySQL, SQLite
    in one topology - and prices what each boundary gives up; Part 2 chapter
    16 is the one-schema-several-engines claim this chapter's `migrate`
    section leans on; the glossary's "leaf AZ" entry is corrected to "lite
    node" here, in `yt-cluster-lite/yt-core/README.md`'s own words.

## What no source provides

- No measurement of anything on the lite path. There is no latency for a relay
  turn, no throughput for a leaf, no catch-up time for the 1 M-row
  `common.big` table that `87_load.sh` loads, and no figure for how many
  leaves an upper node can hold (`yt-lite.md` §9 U5 says "not measured" and
  nothing since does). R3 therefore lets the chapter print no cost figure at
  all for the leaf, which is unusual for this book and has to be said out loud
  rather than filled with the cluster's numbers.
- No recorded pass for the lite checks. `hier/85_lite.sh`, `86_mixed.sh`,
  `87_load.sh` and `88_converge.sh` are not in `hier/run_all.sh`'s default
  sequence, which is what `nightly/nightly.sh`'s `s_hier` runs; the newest
  `nightly/results.yaml` entry reads `hier: 111 passed, 0 failed`, and those
  111 are the nine scripts before 85. No results file in `yt-cluster-lite/tests`
  records a run of the lite scripts, so the strongest honest tag is "a named
  public check exists" plus the 98-checks-per-leaf count from
  `yt-cluster-lite/tests/release-notes/1.21.8.md`, not "running in the nightly".
- Nothing states what a leaf does when its cursor falls off the end of what
  the cluster above still holds. The relay is cursor-driven and a re-send is
  free, but no source gives a retention bound above, or the behaviour of a
  device that was off the network longer than that.
- No revocation story. `ytctl --skv-approve` is documented on both sides;
  nothing public says how an operator un-approves a lost device, or what
  expiry a countersigned leaf CA has beyond the 300 s in-memory admission
  window.
- Two leaves writing one routed table is undefined rather than refused.
  `yt-core/README.md` lists no conflict handling across a link, `yt-lite.md`
  §9 U3 says the per-row check on arrival is not built and is "needed before
  several devices write one table", and `87_load.sh` gives every leaf its own
  schema, so no source says what actually happens.
- No confirmation that the crates are published. `yt-core/Cargo.toml` carries
  a comment implying `yt-core-proto` is on crates.io from 1.21.0, and
  `yt-lite.md` §12 phase 8 plans it, but no public document in the repository
  states that either crate is published; `yt-sqlite` is distributed by sqlpkg
  and release assets instead.
- No independent description of the C extension's capture for a reader who has
  not read Part 1 chapter 11. `ytpgc/README.md` is public and detailed, but
  the lite chapter needs only the comparison, and the full treatment is
  chapter 11's - the risk is this chapter either duplicating it or assuming
  it.

## In the contract, in no source read

- "Leaf AZ", the plan's title and Appendix A's glossary term. The shipped node
  has no az: it names none, has no setting for one, and
  `yt-core/src/core/store.rs` and `yt-core/README.md` §No az both lead with
  that. The chapter can only retire the term, and the plan row, the chapter
  title and the glossary entry should be corrected to "the lite node" rather
  than the chapter widening "leaf az" to mean "a leaf that is told someone
  else's az".
- "One database under a cluster above it" is supported for the service form,
  where the limit is real and refused with SQLSTATE `0A000`; for the embedded
  forms there is nothing to limit (the application has one file), so the
  thesis's phrasing overstates a limit that only exists beside PostgreSQL -
  `yt-lite.md` §16.2 says so itself.
- The plan names `yt-lite.md` as a main source, but that file is a plan with
  phases, token budgets, a "Decisions for the owner" table and dated owner
  directives, and it sits under the internal `yt-cluster/` tree. R4 allows its
  shipped behaviour (the "Applied" block, §§1-3, 5, 6, 8, 9, 16) and not its
  decision log, so roughly a third of the named source cannot be used as
  content.
- `yt-lite.md` §6.2's limit list is partly out of date and cannot be quoted as
  the current contract: it says a lite node has no sge, while
  `yt-core/README.md` §Migrate then sync now applies sge's own file formats
  locally through `schema_guard_tokio`. What is still absent is the
  cluster-wide roll, not sge.
- Any claim that the leaf inherits Part 1's guarantees. There is no party, no
  quorum and no HA on a leaf, so nothing in Part 1 chapters 12 to 18 prices a
  row that exists only on the device - this is the chapter's main refusal and
  the sources support stating it, not softening it.

## On the sources

Read in full: yt-cluster/yt-lite.md (44.8 K, internal, R4-restricted);
yt-cluster-lite/README.md, agent.md, SBOM.md, SECURITY.md, COPYRIGHT, VERSION,
version.md, release-notes/1.21.7.md, yt-core/README.md (16.3 K),
yt-core-proto/README.md, yt-sqlite/README.md (7.2 K), and ytpgc/README.md
§§Version, Behaviour notes. Read as code:
yt-core/src/core/{mod,store,members,relay,route,signin}.rs (1,109 lines;
`BATCH_ROWS` 500, `MAX_EXAMINE` 5000, `MAX_ROUNDS` 20,
`CALL_TIMEOUT`/`MEMBER_FRESH` 60 s, `crosses_lite`/`accepts_lite` with their
unit tests), yt-core/src/main.rs (a one-second turn, sign-in refreshed at 60
s, a 10 s sweep), yt-core/Cargo.toml features, and the public protos (base
170, db 161, link 160 lines). Upper side verified in the internal repo, as
shipped behaviour only: yt-cluster/ytserv/src/state/link/mod.rs (the `core`
symlink, the table of what ytserv takes from each shared file, and that it
compiles none of the lite versions), state/register.rs `handle_lite_signin`,
state/az.rs `LITE_ADMITTED` = 300 s. Tests read:
yt-cluster-lite/tests/hier/85_lite.sh (L1-L9), 86_mixed.sh (M1-M4), 87_load.sh
(P1-P6 and its fixture: 3 upper nodes, 3 leaves, 7 schemas, 1 M rows, 10,000
accounts, 600 s, 100 transactions per leaf, three leaf kinds by YX_LOAD_LEAF),
hier/run_all.sh (the default nine-script sequence), nightly/nightly.sh
`s_hier`, nightly/results.yaml (newest entry: hier 111 passed, 0 failed, 9
minutes), demo/lite/run.sh, and release-notes/1.21.8.md (98 checks per leaf
kind). Also read for style and scope: cap/PLAN.md §§2, 3, 4 Part 4,
cap/p1/16-consistency-as-configuration.md,
cap/p4/01-the-glue-moved-into-the-database.md, cap/p4/00-part.md,
cap/ru/p1/{14,16,20} for Russian register (zone = «зона», party members =
«участники записи», the modify stage = «рассылка»). Not found: nothing in
vkrinitsyn.github.io/yt/pillars.md mentions a lite, leaf or embedded node, so
this chapter has no pillar to hang on - unlike most of Part 4. The public
repository has grown past the plan it was built from: yt-sqlite, the `mysql`
feature, `migrate`, yt-turso-load and the SQLite leaf of 87_load all post-date
yt-lite.md, which is why the public READMEs are the contract here and
yt-lite.md is background. The repository is on GitHub under MIT with CI
(audit, trivy, coverage at an 80 % line target, sqlite release builds), so
every quotation from it is R4-clear.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. У lite-узла нет зоны
2. Одна база, один узел, и ничего под ним
3. Что стало открытым и где проходит граница
4. Разделение протоколов: один сервис Link, три вызова
5. У кода связи одна копия, и сервер кластера компилирует её на месте
6. Checkin здесь местный: ни участников записи, ни рассылки
7. Захват - это триггер в исходящую таблицу, фиксируемый вместе со строкой
8. Самовосстановление - это два курсора, а повторно отправленная пачка стоит
   только передачи
9. Таблица переходит границу только когда обе стороны это сказали
10. Допуск - один одобренный CA, продлеваемый каждую минуту
11. Что лист должен объявить, прежде чем строка перейдёт
12. Ограничения и какие из них сделаны намеренно
13. Что проверено: лист на кластере, три движка и кластер в середине
    обновления
14. Где довод не работает
15. Что дальше
