---
published: false
---

# Part 5, step 4: the figure plan

*Not book content.* One entry per figure, written with the examples pass of
2026-12-06. The house form is Part 3's: a `<figure>` holding an
`<img src="/cap/img/p5-NN-slug.svg">` with alt text and a numbered
`<figcaption>`, and the drawing itself 720 wide with a title, a desc and the
dark-mode palette of `img/p3-07-row.svg`. Every status mark inside a drawing
is the chapter's own tag for that claim, from its status table.

There are no screenshots of `yui` in any source, and none is drawn here.
Every figure is a diagram of a mechanism read from `yui`'s code at `f1f521f`
(the published 0.4.1). Where a figure lays out a screen, it is derived from
the Vue source at that commit and its caption says so.

## 5.01

### Figure 5.01.1 - `img/p5-01-two-wires.svg`

- **alt:** a browser speaking HTTPS to yui, yui keeping its own PostgreSQL
  database, and two wires from yui to a node - PostgreSQL to its database and
  SSH to its host - with a crossed-out third line to ytserv's port
- **caption:** The wires of `yui` 0.4.1: HTTPS in from a browser, the two
  out to a node's database and host, each labelled with what crosses it, and
  `yui`'s own database below it. The dashed line to `ytserv`'s
  port is the one that is never dialled.
- **shows:** Browser, `yui`, `yui`'s own database, one node (host and sshd,
  PostgreSQL with the extension, `ytserv` on `yt_port`). The two wires
  labelled from the chapter's table; the third line dashed and crossed. A
  band with the chapter's rule. Placed at the end of *The face is a
  PostgreSQL client and an SSH client*.
- **rests on:** the wires - **shipped**, `Cargo.toml`, `src/ytc/db.rs`,
  `src/ytc/ssh.rs`; no third wire - **derived**, `yt_port` read only for
  `--bind` in `src/ytc/node_exec_api.rs`.

### Figure 5.01.2 - `img/p5-01-three-writes.svg`

- **alt:** three columns of writes - through the cluster's functions, by
  yui's own trigger statement, arbitrary SQL - and below them the all-nodes
  routes, trigger-all naming a refusing node and config-all and wipe-all
  answering true
- **caption:** `yui`'s writes to a cluster sorted by who defines the
  operation, each with the statement or call it sends and its tag; below,
  the three routes that act on every node and what each answers when a node
  does not take the write.
- **shows:** Column 1 (accent): `yt_ct_encode($2)` on the leader, `node_run`
  through `yt_complete`; tested S14, S16. Column 2 (warn): the trigger DDL in
  full; made and dropped tested, only statement derived. Column 3: a job and
  `/c/exec/{cid}/{node}/sql`; tested S12, S15. Below: `trigger-all` (names
  the node, an error; tested S14 `f2`), `config-all` and `wipe-all` (skip,
  ignore, answer true; derived). Placed at the end of *Re-typing an
  operation is how a view becomes a control plane*.
- **rests on:** `src/ytc/tabl.rs` (`upsert_table_config`,
  `create_table_trigger`, `create_trigger_all_nodes`, `add_config_all_nodes`,
  `wipe_table_all_nodes`); `src/ytc/purge_api.rs`; the lab run's S12, S14,
  S15, S16 logs.

### Figure 5.01.3 - `img/p5-01-ten-pages.svg`

- **alt:** the ten routed pages - seven doors and three pages behind a
  session - joined to the four GET routes they read, beside a dashed box of
  the Monitor, Jobs and Diff views and the no-code module, which no route
  reaches
- **caption:** The Vue application's routes at `f1f521f`: the seven doors,
  the shell and its three pages, the reads each page calls, and the views in
  the tree that no route reaches. A map drawn from `web/src/router.ts` and
  the views' calls, not a picture of the screens.
- **shows:** Doors with their guard (guest, first Root); `AppShell` with `/`,
  `clusters/:cid`, `clusters/:cid/runtime`; arrows to `GET /c/cfg`,
  `/c/stat/{cid}`, `/c/cfg/{cid}`, `/c/tree/{cid}`; a dashed box of
  `MonitorView.vue`, `JobsView.vue`, `DiffView.vue` and the no-code module.
  Placed at the end of *What a browser shows today*.
- **rests on:** `web/src/router.ts`, `web/src/api.ts`,
  `web/src/stores/clusters.ts`, `web/src/views/ClusterView.vue` at
  `f1f521f` - **shipped**; S9 - **tested**.

## 5.02

### Figure 5.02.1 - `img/p5-02-provision.svg`

- **alt:** the caller's POST, yui's five numbered steps over SSH, the script
  on the host ending in ytctl --batch with its flags, and the answer as a
  list of named steps
- **caption:** Provisioning one node: the request, the five things `yui`
  does with it, the script those steps run on the host with its last line in
  full, and the answer the caller gets back.
- **shows:** Three lanes (caller, `yui`, host as root). `yui`'s steps 1-5 as
  numbered dots; the script's lines; the `ytctl --batch` line in an accent
  box; the answer with S11 `c2`'s two step names; a band on the exit status,
  `-d`, `--bind` and APT. Placed at the end of *Provisioning: `ytctl
  --batch` over SSH*.
- **rests on:** `src/ytc/provision.sh.hbs`, `src/ytc/node_exec_api.rs`
  (`provision`, `provision_db`, `sudo_command`) - **shipped**; S11 `c2` -
  **tested**.

### Figure 5.02.2 - `img/p5-02-purge.svg`

- **alt:** three purge steps in a row - the server's directories, ytctl
  --purge over SSH, DROP EXTENSION in every database - and the two outcomes:
  the node dropped from yui, or kept with the failing step named
- **caption:** A node's purge as the three steps the answer reports, with
  the statement or command each sends and whose step it is, and the two ways
  it ends.
- **shows:** Three step panels, the third (accent) marked as `yui`'s own;
  the outcome split; a warn band: one POST, no preview, no confirmation.
  Placed at the end of *Purging: `ytctl --purge`, then the databases*.
- **rests on:** `src/ytc/purge_api.rs` - **shipped**; S16 `c1`, `c2`, `a1` -
  **tested**; the failure branch read from the code.

### Figure 5.02.3 - `img/p5-02-sealed-row.svg`

- **alt:** the key file feeding one HKDF key per purpose; the row's config
  bytes as YTC2, version, nonce and ciphertext with their associated data;
  and two programs saving through one update that matches the checksum read,
  the second writer refused
- **caption:** The shared configuration row: the purposes one key file is
  split into, the layout of the sealed bytes and what binds them, and the
  save both programs go through, with the second writer's refusal.
- **shows:** Key file and five HKDF purposes; the row's three columns; the
  config bytes as four segments with sizes; the associated data; the
  checksum; the two programs, the `update ... where checksum = $4` and the
  refusal text. Placed at the end of *One configuration row, two programs*.
- **rests on:** `src/ytc/config.rs` (`purpose_key`, `ytcc2_seal_row`,
  `ytcc2_aad`, `ytcc2_seen`, `ytcc2_checksum`), `src/ytc/db.rs` -
  **shipped**.

## 5.03

### Figure 5.03.1 - `img/p5-03-build-to-binary.svg`

- **alt:** npm run build as three gated steps, build.rs turning web/dist
  into a table inside the binary, the four published forms of 0.4.1, and the
  four routes that serve the application
- **caption:** The path from `web/` to a running page: the front end's three
  gated steps, the generated table `build.rs` compiles in and what an empty
  `dist` does, the four forms 0.4.1 was published in, and the four routes
  mounted after the API.
- **shows:** Row 1: `check-locales`, `vue-tsc`, `vite build`, `build.rs`,
  the binary; a warn box for an empty `dist` and `YUI_REQUIRE_WEB=1`. Row 2:
  deb 7.2 MB, rpm 7.7 MB, tarball 14 MB, the image (checked, then pushed).
  Row 3: the four routes, the cache headers, the `..` refusal. Placed at the
  end of *Four routes serve the whole UI*.
- **rests on:** `web/package.json`, `web/scripts/check-locales.mjs`,
  `build.rs`, `src/web.rs`, `src/http.rs` - **shipped**; the publish run
  47723665764 for sizes and the smoke check.

### Figure 5.03.2 - `img/p5-03-start-order.svg`

- **alt:** the nine steps of yui's start as a ladder, each with its exit
  code, beside the first start's four questions and their defaults and the
  setup token's life
- **caption:** `yui`'s start as a ladder of nine steps with the exit code of
  each failure; beside it, what a first start asks and where each default
  comes from, and the setup token from its making to its end.
- **shows:** The chapter's start table as a ladder with exit chips; the four
  questions with `YUI_HOST`, `YUI_BIND`, `YUI_PORT` and defaults; the token
  panel. Placed at the end of *Starting: four arguments and a few
  questions*.
- **rests on:** `src/main.rs` - **shipped**; S10 (exit 7) and S1 (the token)
  - **tested**.

## 5.04

### Figure 5.04.1 - `img/p5-04-runtime-card.svg`

- **alt:** a wireframe of the Runtime state tab with two node cards -
  PostgreSQL client, versions, SSH client, a statistics line - beside the
  three reads that fill it and two warn notes on the statistics line and on
  connected
- **caption:** The Runtime state tab as `ClusterView.vue` lays it out at
  `f1f521f`, with the English strings of the application and placeholder
  values; the three reads that fill it; and what its statistics line and its
  "connected" carry. A wireframe derived from the code, not a screenshot.
- **shows:** Heading, Refresh, the two tabs; two cards (one `self host`
  without an SSH group); the three GET routes; warn notes for the zero count
  and the pool's "connected"; a band: no level, state, term or alert on the
  page. Placed at the end of *What the cluster page shows*.
- **rests on:** `web/src/views/ClusterView.vue`, `web/src/locales/en.json`,
  `web/src/api.ts` - **shipped**; S13 `c1`, S9 `a2` - **tested**;
  `src/ytc/node.rs`, `node_api.rs` `worker` - **derived**.

### Figure 5.04.2 - `img/p5-04-five-levels.svg`

- **alt:** the five levels as a rising ladder, Ok, Info, Unknown, Warn,
  Crit, with the node states placed above it, the health monitor's words
  below it, and attention as the larger of the two
- **caption:** The ladder with both readings placed on it: the node's states
  above, the health monitor's first word below, and `attention` beside it
  with three cases from the grading's unit test.
- **shows:** Five rising steps, Unknown hatched (shape, not colour alone);
  states above, monitor words below; `attention = max`; three cases; a band
  on Unknown's place and on the ungraded `pg_ok: false`. Placed at the end
  of *Five levels, and where Unknown sits*.
- **rests on:** `src/api/yt_info.rs` - **shipped**; S13 `b1` for the probe -
  **tested**.

## 5.05

### Figure 5.05.1 - `img/p5-05-table-status.svg`

- **alt:** a two by two grid of trigger and settings giving the four
  statuses not_configured, needs_trigger, needs_config and ok, beside where
  each fact is read on the leader
- **caption:** The four statuses of the table list as a grid of its two
  facts, what each cell means for replication, and where `yui` reads the
  facts.
- **shows:** The grid (two warn cells, `ok` in accent); the leader lookup
  and the two sources; a band on the list's scope. Placed at the end of
  *Reading: the table list*.
- **rests on:** `src/ytc/tabl.rs` `get_tables`, `leader_of` - **shipped**;
  S14 `a1`, `b1`, `b3` - **tested**.

### Figure 5.05.2 - `img/p5-05-whole-value.svg`

- **alt:** the request's ten fields with one changed, the twenty-one fields
  yui writes with eleven fixed, a stored value whose fields set another way
  are struck through as reset, the plain UPDATE, and a dashed panel of what
  a safe edit would need
- **caption:** One save of a table's settings: the request, the value built
  from it alone, a stored value with settings set another way and the ones
  the save resets, and the statement that lands. The dashed panel is what
  the chapter's title asks for and 0.4.1 does not do.
- **shows:** Request column (one field highlighted); the written value in
  two groups; the stored value with struck lines (strike, not colour alone)
  and a crossed "not read" arrow; the `UPDATE`; the dashed not-built panel.
  Placed at the end of *A save writes the whole value*.
- **rests on:** `TableConfigRequest::to_db_json`, `upsert_table_config` -
  **derived**; the stored fields are an illustration.

## 5.06

### Figure 5.06.1 - `img/p5-06-discovery.svg`

- **alt:** the three yt_info answers on yui's own database, the cluster of
  three node records PUT /c/init builds from them, and each node's URL as
  yui's own with only the host replaced
- **caption:** Discovery: the names `/c/init` reads from the extension on
  `yui`'s own database, the node records it builds, and the URL each record
  gets. Hosts and credentials are placeholders.
- **shows:** The answers (`self`, `nodes`, the per-node row format,
  `config`); three records; three URLs with the host highlighted; a warn
  band on one set of credentials; a band of what a node must have. Placed at
  the end of *What the node beside `yui` must answer*.
- **rests on:** `src/ytc/db.rs` `info`, `yt_cfg`; `src/ytc/config.rs`
  discovery and `url_with_host` - **shipped**; S4, S13 - **tested**.

### Figure 5.06.2 - `img/p5-06-node-record.svg`

- **alt:** a node's record as three groups of fields - SSH, PostgreSQL, the
  installer - beside the host-key and cluster-key rules, and a band on
  secrets screened on the way out and absent from the stored row
- **caption:** A node's record grouped by the wire each field serves, the
  two rules enforced on it, and what happens to its secrets on the way out
  of the server and in the stored row.
- **shows:** The chapter's field table regrouped by wire; two rule panels
  with their tests; a band naming the secrets in words. Placed at the end of
  *A node's record*.
- **rests on:** `src/ytc/config.rs` `NodeConfig`, `SCREENED` - **shipped**;
  S4, S11 - **tested**.

## 5.07

### Figure 5.07.1 - `img/p5-07-three-formats.svg`

- **alt:** three lanes - a form, a flow, BPMN - each with its format, the
  table it is kept in and what follows or runs it, solid where it is in the
  tree and dashed where it is design
- **caption:** The base as three formats, one per part of the problem: where
  each is kept and what renders, runs or translates it, with the state of
  each piece; below, the filters and measures the choice was made by.
- **shows:** Three lanes of format, store, follower; solid vs dashed for in
  the tree vs design (stroke, not colour alone); a band with the two filters
  and the four measures. Placed at the end of *BPMN: read and written, not
  run*.
- **rests on:** `web/package.json`, `web/src/nocode/`, `src/nocode/flow.rs`,
  `src/nocode/yt_nc.yaml` - in the tree; the mapping and BPMN - design.

### Figure 5.07.2 - `img/p5-07-form-layers.svg`

- **alt:** a form in five layers left to right - the base, the form
  generated from the catalog, the document's overrides, the thirteen-rule
  validator, the saved version in yt_nc_form - with a model's draft feeding
  the validator and answering 501
- **caption:** How a form is made in the tree: generated from its base,
  overridden by a document, checked, and saved as a version; a model's draft
  enters at the same check.
- **shows:** Five panels; a warn box for the draft route's 501. Placed at
  the end of *A form drafted by a model, checked like any other*.
- **rests on:** `src/nocode/generate.rs`, `model.rs`, `validate.rs`,
  `api.rs` - in the tree.

## 5.08

### Figure 5.08.1 - `img/p5-08-phase-graph.svg`

- **alt:** the no-code phases as a dependency graph inside four milestone
  outlines, each phase box marked in the tree, outside yui or nothing, with
  a warn box listing what stands between the tree and milestone 1
- **caption:** The plan's phases as a graph, grouped into its four
  milestones, each box with what the tree holds of it; below, the steps
  between the tree and a form a person can open.
- **shows:** P0, P1, P2, P4, P5, P6, P7, P8 with arrows; milestone outlines;
  three box styles (solid, dotted, dashed) with the state also in words; the
  warn box; a note on what is left out. Placed at the end of *The phases, as
  a dependency graph*.
- **rests on:** the plan (`nocode.md` §6.2) - **design**; the files at
  `f1f521f`, `tasks.md`, `tests/SUITES.md` - **derived**.

## 5.09

### Figure 5.09.1 - `img/p5-09-account-to-group.svg`

- **alt:** a signon account passing the allowed-domains check, the sample
  file's four rules read in order, the default group, and the five yui
  groups with their cluster scopes
- **caption:** How an account becomes a group: the domain check, the rules
  of `sso.sample.toml` in file order, the default, and the five groups with
  the scope each carries. Each refusal is marked where it happens.
- **shows:** The account; the domain check (warn, 403 with reason); the four
  numbered rules; the default; the five groups; a band on the per-request
  computation and the empty-list rule. Placed at the end of *Five groups,
  three of them scoped*.
- **rests on:** `sso.sample.toml`, `src/ytc/sso.rs`, `src/ytc/config.rs`
  `UserClusterGroup` - **shipped**.

### Figure 5.09.2 - `img/p5-09-request-under-sso.svg`

- **alt:** four numbered checks a request meets under --sso - origin guard,
  signon's cookie, the session and group read again, the route's expect -
  each with the refusal it can give
- **caption:** A request to a guarded route with `--sso` on: the four checks
  in the order it meets them, the answer each gives when it refuses, and
  which of them a suite has exercised.
- **shows:** Four panels with their refusals below; a band: no proof of
  possession on this path. Placed at the end of *A cookie, and an origin
  guard in place of a proof*.
- **rests on:** `src/ytc/sso.rs` `origin_guard`, `Sso::caller`;
  `src/ytc/config.rs` `expect` - **shipped**; S10 `d1`, `e1` - **tested**.

## 5.10

### Figure 5.10.1 - `img/p5-10-session-and-proof.svg`

- **alt:** the page and yui as two lifelines: a key pair made at login and
  its public half sent once, the token returned inside an encrypted cookie,
  and on every later request a signed proof checked five ways against the
  stored key
- **caption:** `yui`'s own session as a sequence: the key made and
  registered at login, the token and the cookie that carries it, the proof
  each later request signs and the five checks it meets; a warn note on the
  query, and where a key ends.
- **shows:** Two lifelines; login request and answer; a later request with
  cookie and `DPoP`; the server's checks numbered; the query warn box; a
  band on where a key ends. Placed at the end of *What `yui` signs, field by
  field*.
- **rests on:** `web/src/dpop.ts`, `web/src/api.ts`, `src/ytc/auth.rs`,
  `DPOP_KEYS` in `src/ytc/mod.rs` - **shipped**; S2 `a1` - **tested**.

### Figure 5.10.2 - `img/p5-10-rfc-vs-yui.svg`

- **alt:** a table of nine elements of proof of possession, RFC 9449 beside
  yui's own session, each row marked same, different or absent
- **caption:** RFC 9449 and `yui`'s own session element by element, each row
  marked same, different or absent.
- **shows:** Nine rows with chips in words (same, different, absent; dashed
  for absent). Placed after the first paragraph of *Where the argument
  fails*, which it draws.
- **rests on:** the chapter's RFC 9449 section; `dpop.ts`, `auth.rs`.

## 5.11

### Figure 5.11.1 - `img/p5-11-approval-step.svg`

- **alt:** the six-action scale beside an approval step's states - waiting
  with a count, approved, vetoed, past the deadline - and the events that
  move it, with where each part would live
- **caption:** An approval step as the plan describes it: the scale that
  decides who may act, the step's states and the events between them, and
  the component each part would live in. All of it is design.
- **shows:** The scale as stacked levels (approve and veto highlighted, with
  words); four states; arrows for approve, veto, override, deadline; a dashed
  box of components; a band: design, nothing built. Placed at the end of
  *Six actions, one scale*.
- **rests on:** the chapter's account of the plan; `src/nocode/flow.rs` for
  the step's numbers - **design**.

## 5.12

### Figure 5.12.1 - `img/p5-12-role-matrix.svg`

- **alt:** a matrix of six kinds of operation against the five groups Root,
  Admin, Oper, User and Guest, each cell yes or empty, with the suite that
  checks each row
- **caption:** What `yui` 0.4.1 decides, as a matrix of operations against
  groups on a cluster the group lists, each row with the suite that checks
  it.
- **shows:** Six rows, five columns of chips (YES in words, empty outlined
  for a refusal); a "checked by" column; a band on cluster lists, the empty
  list, and no level. Placed at the end of *What `yui` decides today: a
  group, per route*.
- **rests on:** `src/ytc/config.rs` `UserClusterGroup`, `expect`; the
  handlers' guards - **shipped**; S2, S3, S8, S12, S14, S16 - **tested**.

### Figure 5.12.2 - `img/p5-12-hide-and-decide.svg`

- **alt:** two callers feeding the server's rights for a form, the rights
  going to the browser for drawing, a write coming back and decided again in
  four checks on the server, with a warn box of what is not yet wired
- **caption:** The access module in the tree: the two callers, the rights
  the server computes and the browser draws with, and the four checks every
  write meets on the way back. A warn box names what keeps a level off the
  screen.
- **shows:** Callers (LABAC dashed, not wired); rights; the browser; the
  four checks with the predicate; who edits a form; the warn box. Placed at
  the end of *The browser hides; the server decides*.
- **rests on:** `src/nocode/access.rs`, `runner.rs`, `cells.rs` - in the
  tree.

## 5.13

### Figure 5.13.1 - `img/p5-13-who-is-recorded.svg`

- **alt:** yui's operations in three groups - a log line naming the person,
  a line naming no one, no line at all - beside where a line goes, with a
  dashed band of what the no-code tree adds
- **caption:** Every operation of `yui` 0.4.1 sorted by what it leaves: a
  line that names the person, a line that does not, or nothing; where a line
  goes; and, dashed, the two records the tree declares.
- **shows:** Three grouped panels (accent, neutral, warn - each headed in
  words) with the log line's text and the act; the standard-output panel;
  the dashed in-the-tree band. Placed at the end of *What `yui` records of
  its own acts: log lines*.
- **rests on:** the `println!` and `eprintln!` calls in `src/ytc/` at
  `f1f521f` - **shipped**; the lab run's S7a log for a sample; absence -
  **derived**.

## 5.14

### Figure 5.14.1 - `img/p5-14-state-map.svg`

- **alt:** five lanes - on a page, API only, in the tree, design, in no
  plan - with each part of yui as a chip in its lane and the suites that
  test it
- **caption:** Each part of `yui` this part describes, placed in the lane
  of its state on 2026-12-07, with the suites of the lab run that cover it;
  below, the evidence each word stands on.
- **shows:** Five lanes with chips (outline differs per lane: solid, solid,
  thin, dashed, dotted); TESTED marks in words; a band on the evidence.
  Placed at the end of *What is shipped*.
- **rests on:** chapters 01-13's status tables; the lab run; `TestYUI` run
  47723229542.
