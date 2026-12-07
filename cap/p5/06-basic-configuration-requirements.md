---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "06"
order: 506
title: "Basic configuration requirements"
permalink: /cap/5/06-basic-configuration-requirements/
---

# 06. Basic configuration requirements

> Before `yui` shows anything, two sets of things must be true: `yui` must have
> what it needs to start, and the node it runs beside must have what `yui`
> needs to discover a cluster from it. Neither list is written down in one
> place in the repository; this chapter assembles both from what the code
> checks and refuses. It covers `yui`'s own four arguments and their
> defaults, the extension and the answers `yui` reads to build its first
> cluster, the routes that get a bare PostgreSQL to that state, the record a
> node needs, and the privilege all of it assumes. The reader should finish
> able to prepare a host for `yui`, start it, add the first cluster, and say
> which requirement a given refusal points at.

## Two lists, neither written down

The cluster's own configuration - which settings a node needs, which defaults
matter - is the cluster's subject and Part 1's. This chapter is narrower: the
minimum `yui` requires, read from what `yui` checks. It has two halves.

| | where it lives | who sets it |
|---|---|---|
| `yui`'s own configuration | its arguments, its key file, its row | the operator, or `ytctl --ui`, or the container's entry point |
| what `yui` needs of a node | the node's PostgreSQL: the extension, its answers, the credentials in `yui`'s row | the installer (chapter 02), then `yui`'s discovery |

## `yui`'s own minimum: four values

| argument | if absent | required of it |
|---|---|---|
| `--uuid` | generated, and the start then offers a systemd unit | names `yui`'s row; a row is sealed to its instance, so another id does not open it |
| `--key` | `~/.ssh/ytcc-rsa.pem` if it exists, else an offer to make one | exactly 32 bytes once decoded, or exit 7 |
| `--db` | - | a PostgreSQL that answers, or exit 4 |
| `--config` | `public.ytcc_cfg`; a missing schema part is `public` | the table exists, or the start may make it; a refusal is exit 3 |

**Shipped**; `src/main.rs`. Chapter 03 has the whole start and every exit
code; this table is what an operator must have decided before it.

Three things follow that are easy to miss.

**The key file is the configuration.** The row is sealed with keys derived
from it; without the file, the row is noise and every cluster, node, SSH key
and user in it is gone. The default file's name ends `-rsa.pem`, and what it
holds is not an RSA key: it is `yui`'s 32-byte key in base64 between `KEY`
lines.

**The role behind `--db` makes the table.** At a first start `yui` deploys its
table with `schema_guard` from `src/schema.yaml`: `instance uuid` as primary
key, `config bytea`, `checksum bytea`. The role needs to be allowed to create
it in that schema, or the table must exist.

**The first start's answers become the row.** The host name in the
certificate, the address and the port are asked once, defaulted from
`YUI_HOST`, `YUI_BIND` and `YUI_PORT`, and stored. Changing them later is a
change to the encrypted row, which no route of `yui` offers.

The README adds one requirement of a platform: built on Windows, `yui` needs
`OPENSSL_DIR` naming an OpenSSL installation. The same README says `yui` runs
on Windows and manages Linux nodes. **Shipped** as documentation; no source
records a Windows run, and the service unit `yui` writes is Linux's.

## What the node beside `yui` must answer

`yui` learns a cluster from the PostgreSQL it runs on. `PUT /c/init`, Root
only, takes a name and an id for the new cluster and reads, on `yui`'s own
database:

| read | what `yui` takes |
|---|---|
| `yt_info('roei')` and `yt_info('t')` | `self` - this node's id; `nodes` - the roster, comma-separated; for each node a row naming its `host:port` |
| `yt_info('r')` | `config` - the name of the cluster's configuration table, `yt_config` if the row is absent |

So the first requirement is that the YT Cluster extension is installed in
`yui`'s database and answers. Without it, `/c/init` fails with the database's
error, and the cluster pages have nothing to show. **Tested** against a
one-node stub of `yt_info()` by S4 `a1_init_makes_the_cluster_of_the_stub_node`,
and on three live nodes by S13 `a1_init_finds_the_three_nodes`.

The second requirement is quieter. `yui` builds each node's PostgreSQL URL
from its own: the same scheme, user, password, port, database and parameters,
with the host replaced by the one the roster names. Every node must therefore
accept the credentials `yui` itself was started with, on the same port and
database. A cluster whose nodes use different passwords, ports or catalogs is
discovered with URLs that do not connect, and each node's record must then be
corrected by hand. **Tested** that each node is read from itself: S13
`a2_each_node_is_read_from_itself`; the uniform-credentials consequence is
**derived** from `url_with_host`.

A second `/c/init` of an id already present is refused. **Tested**: S4 `a2`.

*Example: `ex/p5/06-discovering-a-cluster/`.*

<figure>
<img src="/cap/img/p5-06-discovery.svg" alt="the three yt_info answers on yui's own database, the cluster of three node records PUT /c/init builds from them, and each node's URL as yui's own with only the host replaced">
<figcaption><b>Figure 5.06.1.</b>
Discovery: the names `/c/init` reads from the extension on `yui`'s own
database, the node records it builds, and the URL each record gets. Hosts
and credentials are placeholders.
</figcaption>
</figure>

## Getting a bare PostgreSQL to that state

Three routes exist for the step before discovery. Before any `yui` user
exists they take the setup token of chapter 03; afterwards, Root.

| route | what it does |
|---|---|
| `POST /c/test/url` | connects to a URL given in the body and answers whether it connected, the server's version, and whether the extension is installed; a wrong password is reported without echoing it |
| `POST /c/setup/pg-user` | connects with an admin URL and runs `CREATE USER <name> WITH PASSWORD <literal> SUPERUSER`; the name is letters, digits and underscores, the password an escaped literal |
| `POST /c/setup/ext?schema=<s>` | runs `CREATE EXTENSION IF NOT EXISTS yt_cluster SCHEMA <s>` on `yui`'s own database; a privilege refusal answers 403 naming the current user and the schema |

**Tested**: S5 for the URL test - a good URL, a wrong password, an unknown
host, a non-URL, the token before any user and Root after; S11
`d1_setup_pg_user_makes_a_user_that_connects` and
`d3_setup_ext_on_yuis_database`.

These routes are a setup wizard's back end. The application has no wizard
page: the browser's first-run page is Register, which makes the first Root.
**Derived** from `web/src/router.ts`.

*Example: `ex/p5/06-from-a-bare-postgresql/`.*

## A node's record

Each node in `yui`'s row is a record of how to reach it. What each field is
for:

| field | for |
|---|---|
| `host_addr`, `ssh_port`, `user` | the SSH session |
| `rsa_pem`, `ssh_pwd`, `use_ssh_pwd`, `use_cluster_key` | how the session authenticates: the node's key, a password, or the cluster's shared key |
| `ssh_fingerprint` | the host key, pinned on first use |
| `url` | the PostgreSQL client URL every read and write uses |
| `pg_db` | the node's catalog, where its configuration rows are; `postgres` by default |
| `pg_user`, `pg_pwd` | a user for the connection test |
| `yt_port` | `ytserv`'s port, passed to the installer only |

**Shipped**. Two rules are enforced on them.

**Host keys are pinned.** A node's SSH host key fingerprint is recorded at its
first good login; a later connection that sees another key is refused, with
both fingerprints named, until an Admin of the cluster accepts the new one.
**Tested**: S11 `a1_a_node_is_added_by_its_key_and_its_host_key_pinned` and
`b1_a_changed_host_key_is_refused_until_accepted`.

**A cluster key is long or absent.** The cluster's shared SSH key is set only
when it is 100 characters or more; an empty value clears it; a short one is
refused rather than silently dropped. **Tested**: S4
`b1_a_cluster_is_read_renamed_and_its_key_set`; a node added by the cluster's
key, S11 `a2_a_node_is_added_by_the_clusters_key`.

Every secret in the record - the key, the passwords, the URL's password - is
replaced by `*****` before a record leaves the server, and the row as stored
holds none of them in clear. **Tested**: S4 `c1` and
`e2_the_stored_config_holds_no_secret_in_clear`, which reads the stored row
over SQL.

*Example: `ex/p5/06-a-nodes-record/`.*

<figure>
<img src="/cap/img/p5-06-node-record.svg" alt="a node's record as three groups of fields - SSH, PostgreSQL, the installer - beside the host-key and cluster-key rules, and a band on secrets screened on the way out and absent from the stored row">
<figcaption><b>Figure 5.06.2.</b>
A node's record grouped by the wire each field serves, the two rules
enforced on it, and what happens to its secrets on the way out of the
server and in the stored row.
</figcaption>
</figure>

## The privilege it all assumes

No source states the PostgreSQL privileges `yui` needs on a node. Read from
what it does, the list is long: it creates and drops triggers on any table,
writes the configuration table, creates and drops the extension in every
database that has it, and - through the setup route, with an admin URL -
creates superusers. In practice the URL in a node's record is a superuser's,
and the one `yui` is started with must be able to read `yt_info()` and
create `yui`'s table. **Derived**.

That is the requirement behind chapter 01's remark that the connection is the
authority. A narrower role would make some routes fail with a privilege
error, which only the extension route reports in a form a page can read.

## Defaults `yui` supplies

Where `yui` writes something on an operator's behalf, it chooses values:

| where | default |
|---|---|
| provisioning (chapter 02) | `max_prepared_transactions` 100; PostgreSQL user `postgres`; the catalog `postgres` |
| a table's settings (chapter 05) | timeout 8 s, aggregate timeout on, commit `half`, sequential consistency off |
| `yui`'s listener (chapter 03) | `localhost`, `127.0.0.1`, `8083`; a certificate for 100 days |

**Shipped**. Each is a constant in `yui`'s source; none is read from the
cluster.

## Where the argument fails

**No single list.** The requirements above are assembled from refusals in
the code; no document of the repository states them, and the README's
"needs access to postgres" is the whole of what it says.

**Uniform credentials are assumed.** Discovery builds every node's URL from
`yui`'s own, so a cluster that does not share one user, password, port and
database across nodes needs every record corrected after `/c/init`.

**Superuser by default.** Nothing narrows what a node's role may do, and no
source says what a narrower role would break.

**The row cannot be changed from `yui`.** Address, port and certificate are
set at the first start and kept; no route edits them.

**Windows is claimed, not shown.**

## What follows

Chapters 07 and 08 turn from the operator's console to the no-code forms in
the tree. Chapter 09 is the other way to configure who may sign in: a file
given with `--sso`.

## Examples

All three are **verified**: suites of `yui`'s own, as the lab run logged
them, with the statements and the stub read from the published source.
`ex/README.md` defines the classes.

- `ex/p5/06-discovering-a-cluster/` - the stand-in `yt_info()` the suites
  load into a plain PostgreSQL, trimmed to the answers discovery reads, the
  two reads `/c/init` makes, the format a node's row must have, and how each
  node's URL is made from `yui`'s own, with the unit test's examples. Suites
  S4 and S13 show the cluster made on the stub and on three live nodes, each
  read from itself. It marks that no suite tries mixed credentials.
- `ex/p5/06-a-nodes-record/` - a node's record as a test posts it, and
  what S4 and S11 assert of it: secrets screened in every read and kept on a
  screened save, none in clear in the stored row read over SQL, the record
  surviving a restart, the host key pinned and a changed one refused until
  accepted, and the cluster key's length rule.
- `ex/p5/06-from-a-bare-postgresql/` - the three setup routes, the user and
  extension statements behind two of them, and what S5 and S11 assert: a URL
  tested without echoing its password, the setup token before the first user
  and Root after, a user made that connects, a hostile name refused. It marks
  that the user is a superuser and that no page calls these routes.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `README.md` - the head matter, §Run as a service, §[NOTE] (`OPENSSL_DIR`).
- `src/main.rs` - `DEFAULT_PK_DIR`, `DEFAULT_PK_FILE`, `DEFAULT_SCHEMA_NAME`,
  `DEFAULT_TABLE_NAME`, the key and table handling, `first_run_default`;
  `src/schema.yaml`.
- `src/ytc/config.rs` - `InstanceConfig::discover`, `url_with_host`,
  `NodeConfig` and its `Default`, `ClusterConfig::set_key`,
  `NodeConfig::screen`, `SCREENED`.
- `src/ytc/db.rs` - `info` (`yt_info('roei')`, `('t')`), `yt_cfg`
  (`yt_info('r')`, `YTC_CFG_TABLE`).
- `src/ytc/node_api.rs` - `init`, `accept_ssh_key`; `src/ytc/node.rs` - the
  host-key pinning (`[review L11]`).
- `src/ytc/node_testing_api.rs` - `test_pg_url`; `src/ytc/node_setup_api.rs`
  - `setup_pg_user`, `pg_string_literal`, `create_extension`.
- `src/ytc/node_exec_api.rs`, `src/ytc/tabl.rs` - the defaults tabled.
- `tests/SUITES.md` - S4, S5, S11, S13, the `[init-url]`, `[cluster-key]`,
  `[review L11]` rows; the lab run.

External: none.

<!-- nav -->
*[&larr; 5.05 Configuration as rows, edited safely](05-configuration-as-rows-edited-safely.md) &middot; [up: Part 5](00-part.md) &middot; [5.07 No-code forms and flows: choosing a base &rarr;](07-no-code-forms-and-flows-choosing-a-base.md)*
<!-- /nav -->
