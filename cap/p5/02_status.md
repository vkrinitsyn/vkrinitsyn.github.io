---
published: false
---

# 5.02 `ytctl`: the console installer and operator - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| `yui` does not link or call `ytctl` as a library; three meeting places as tabled | **derived** - `Cargo.toml` (no `ytctl` dependency); `node_exec_api.rs`, `purge_api.rs`, `config.rs` |
| The monitoring reads are `ytctl`'s, copied | **shipped** - `src/api/mod.rs`, `yt_info.rs`, `sampler.rs` module docs |
| Provision: connect (password, node key or cluster key), render, write base64 to `/tmp/yt-cluster.sh`, `sudo -S` with password on stdin, remove in release, optionally store and connect; each a reported step | **shipped** - `node_exec_api.rs` `provision`, `sudo_command`, `stdin_for_sudo` |
| The script's steps and its final `ytctl --batch` line | **shipped** - `src/ytc/provision.sh.hbs` |
| Provision passes on three containers | **tested** - S11 `c2_provision_a_node`, lab run |
| `-d` is the node's catalog (`pg_db`, else `postgres`), the URL's database only without one, parameters cut | **shipped** - `provision_db` and its unit test; the defect and fix: `tests/SUITES.md` `[provision]` row (S11) |
| `--bind` only when the port is above 1000 | **shipped** - `bind_arg` in `provision` |
| `yui` does not parse the output; success is the exit status | **derived** - `provision` (`r.success`) |
| `POST /c/exec/{cid}/{node}/install` runs `sudo apt install -y yt-cluster` over the held SSH | **shipped** - `install_yt_cluster`; **tested** - S11 `c1_install_yt_cluster_over_the_held_ssh` |
| APT only; a `dnf` host is not provisioned | **derived** - the script and the handler |
| Purge's three steps (pg_config dirs from the server, `ytctl --purge '<dirs>'` with `sudo -n` unless root, `DROP EXTENSION IF EXISTS yt_cluster CASCADE` in every connectable non-template database with it) | **shipped** - `purge_api.rs` `purge_one` |
| `ytctl --purge` leaves the databases alone | **shipped** as `yui`'s documented reason - `purge_api.rs` module doc ("ytctl leaves the databases alone"); not checked in `ytctl` (out of scope) |
| Node dropped from `yui` only when all steps succeed; cluster dropped only when all nodes do | **shipped** - `purge_one`, `purge_cluster` |
| Root or a listing Admin only | **tested** - S16 `a1_only_an_admin_of_the_cluster_pauses_resumes_or_purges` |
| Purge of a node and of the cluster | **tested** - S16 `c1_a_node_is_purged`, `c2_the_cluster_is_purged`, lab run |
| No preview, no confirmation in the route | **derived** - the handlers |
| `yui`'s README: start `yui` with the console's `--db`, `--config`, `--uuid`, `--key` to share | **shipped** - `README.md` §One config with ytctl's TUI |
| Layout `instance uuid` PK, `config bytea`, `checksum bytea` | **shipped** - `src/schema.yaml` |
| `YTC2`, 8-byte version, 12-byte nonce, AES-256-GCM; HKDF-SHA256 key; AAD binds instance and version; copied row does not open; older version refused once a newer was read in the process; HMAC-SHA256 checksum; first format read and rewritten | **shipped** - `config.rs` `[ytcc2]` (`ytcc2_seal_row`, `ytcc2_aad`, `ytcc2_open_row`, `ytcc2_seen`, `ytcc2_checksum`), `main.rs` (legacy rewritten at load); `release-notes/0.4.0.md` |
| Key file 32 bytes, base64, between `KEY` lines | **shipped** - `README.md`; `main.rs` `read_key`/`parse_key` |
| Unknown fields carried and written back; screened from the browser | **shipped** - `config.rs` `Other`, `NodeConfig::screen`; unit tests `[tui]` (not in a read run) |
| A console-made row gets a self-signed certificate and `127.0.0.1:8083`, stored | **shipped** - `complete_tui_made`, `main.rs` `store_completed`; `README.md` |
| Shared test vector; field-keeping unit-tested; the two-program test is `ytctl`'s and manual | **shipped** - `config.rs` `VECTOR_HEX` test and `[tui]` tests; the live test named in the doc comment of the `[tui]` round-trip test. No run read |
| Save is compare-and-swap on the checksum in one transaction, one at a time in the process; a changed checksum is refused | **shipped** - `db.rs` `store_config`, `[review L19]` guard |
| `ytctl --ui` installs `yui` as `yui.service` with key and id in `/var/yt-cluster`, local socket, `public.ytcc_cfg` | **shipped** as `yui`'s documentation - `README.md` §Run as a service; `ytctl` itself not read (out of scope) |
| The installer's result is a transcript | **derived** - `ProvisionStep` carries stdout/stderr |
| No recorded run of both programs on one row | **open** - absence |

## Notes for the editor

- Scope: the author's yui-only rule removes almost all of the outline. Dropped
  as `ytctl` internals: sections 1 (modes), 2 (version and GLIBC checks), 3
  (the eight steps of `--batch`), 4 (why `--batch`), 5 (`-v`/`-n`/`--nosudo`),
  6 (exit codes), 7 (the wizard's thirteen checks), 9 (purge's internals), 10
  (`--copy`), 11 (locales and their audit), 12 (the nightly's LXC suite), 13
  (the agentic walk). Kept from `yui`'s side: what `yui` sends (`--batch`
  line, `--purge`), the shared row (outline section 8, now owned here for the
  whole part), and `ytctl --ui` as `yui`'s README describes it. The chapter is
  short because `yui` touches `ytctl` in three places; that is the evidence,
  not a gap to fill.
- Outline corrections: the shared row is AES-256-GCM (`YTC2`), not "AES-256"
  over blocks; the plan's "`ytcluster_ui/README.md` §ytctl TUI" is headed "One
  config with ytctl's TUI".
- One finding about the provisioning route was left out of the book and this
  file under R4 (a weakness, not a mechanism) and reported to the author
  directly.
- Open items: no recorded run of the two-program shared-row test; whether a
  `dnf` provisioning path is planned (none in `TODO.md`, `tasks.md`).

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/02-provisioning-a-node/` - the request, the rendered script, the step names | **Verified** example; **tested** - lab run, `target/suites/s11.log` (9 passed, `c2_provision_a_node`); script from `src/ytc/provision.sh.hbs`, handler from `src/ytc/node_exec_api.rs` at `f1f521f` |
| `ex/p5/02-purging-a-node/` - the three steps' statements and the step names | **Verified** example; **tested** - lab run, `target/suites/s16.log` (5 passed, 1 ignored: `b3`, the cluster's finding); statements from `src/ytc/purge_api.rs` at `f1f521f` |
| `ex/p5/02-the-shared-row/` - the row's bytes, its binding, the save | **Illustrative** example; **shipped** - `src/ytc/config.rs`, `src/ytc/db.rs` at `f1f521f`; its unit tests named, no run read |
| Figure 5.02.1 `img/p5-02-provision.svg` | **tested** - S11 `c2`; the APT-only band **derived**, as the chapter |
| Figure 5.02.2 `img/p5-02-purge.svg` | **tested** - S16 `c1`, `c2`, `a1`; the failed-step branch read from the code (**shipped**, not exercised) |
| Figure 5.02.3 `img/p5-02-sealed-row.svg` | **shipped** - `src/ytc/config.rs`, `src/ytc/db.rs`; the figure abbreviates the save's `where` clause, which also lets a first save over an empty checksum through |

Open (steps 3 and 4):

- S11 `c2`'s successful answer carries two steps, "Write provision script"
  and "Run provision script"; the handler names "SSH Connect" only when the
  connection fails and "Store node config" only when asked to store. The
  chapter's "reports each as a step" is read as the handler's capability,
  not as five steps in every answer; left as written.
- The purge answer has a fourth step, "Drop the node from yui" (S16 `c1`);
  the chapter describes it in words after the table of three. Left as
  written.
