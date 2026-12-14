# 15-declare - two sides written by two people, and nothing joins them

**Class: Illustrative** - **not run for the book, so no output of any kind is
shown below.** The declaration half is asserted by one public cluster check -
`yt-cluster-lite/tests/topology/92e_rppd_test.sh` T7, that rppd's start adds
`required_version` one character wide and that it is NULL unless somebody sets
it - and the history half by `sge`'s own unit tests. **What no test joins is
the join**: there is no assertion anywhere that reads a function's three
columns and the same node's `sge_history` against each other, because no code
does. That is this directory's claim and the reason the class is Illustrative
rather than Verified. The authoring machine has no PostgreSQL, no container
runtime and no cluster.
**Requires:** a three-or-more-node lab with rppd's tables installed - an
install that already has `rppd_function`, since rppd's startup pass is additive
- and the service running; `psql` reaching **every** node; the privilege to
create two small tables and to write `rppd_function` on each; and `NODES`,
`YX_DB` and `FN_ID` in the environment. `both-sides.sh show` only reads.
`both-sides.sh install` writes one function row per node. Nothing here needs a
roll in progress, and nothing here starts one.

**Chapter:** 2.15, *Server functions and schema version requirements*
**Supports:** the sections *A function's body is a row, and its schema is
somebody else's deploy* and *The declaration is three columns: two say what, one
says which* - that the body's dependency on a column is invisible to every
comparison the cluster performs, that the requirement is therefore written down
by hand in three columns, and that `min_schema_version` is a `varchar(80)` no
code parses.

## What it shows

**The declaration, all three columns, on one row.** `declare.sql` installs a
function with `min_schema_version = '1.4'`, `schema_git_tag = 'v1.4-r7'` and
`required_version = 'B'`, which asks a deploy to meet both. The four values the
flag takes are **shipped** and the same in three places - `rppd/README.md`,
`rppd/rppd/rppd.yaml` and the extension's column comment:

| `required_version` | A deploy must meet |
|---|---|
| NULL | nothing |
| `V` | `min_schema_version`, the database's version from its `V` scripts |
| `R` | `schema_git_tag`, which `R` scripts ran |
| `B` | both |

**And the sentence printed beside that table in the product's own README:**
rppd only keeps these columns and reads none of them, and forcing them is up to
the deploy. The release note that introduced the flag, dated 2026-11-04, is
blunter - a column of a function, stored only - and the extension's comment on
the column repeats it. Three documents, one statement. So `declare.sql` records
an intention, and the directory says so rather than implying a gate.

**The pairing is not redundancy, and the second file is why.** sge versions a
schema two ways at once: `V` scripts by version, and repeatable `R` scripts by
the git tag they carry. A repeatable script runs again on a node whenever its
content has changed, and its content can change inside one version, so a version
number cannot say which `R` ran (**shipped**, the two columns' own descriptions).
`what-the-database-is.sql` reads both sides of that from `sge_history`: the
highest version its successful rows hold, and the `script_tag` the `R` rows
name. One value orders; the other identifies.

**Both halves are per node, by construction.** A node writes history rows with
`target` naming itself and reads only rows naming itself, so a deployed version
is a per-node fact (**shipped**, `sge/src/dbm_log.rs`). `both-sides.sh` is one
connection per node for exactly that reason, and the table it prints has one
line per node because there is no cluster-wide line to print.

**The ordering the column gives for free is the wrong one, and the file says
so.** `max(version)` on a `varchar(80)` is text order. That is printed here as
what the column gives, not as the answer; `ex/p2/15-version-check/order.py`
runs sge's rule beside it and shows eight of thirty-six pairs coming out
differently. The claim this directory makes is narrower and **shipped**: the
history's `version` is a `varchar(80)` (`sge/src/hl_table.yaml`) and so is
`min_schema_version` (`rppd/rppd/rppd.yaml`), and nothing in rppd parses either
- the three names are in neither of the loader's two column lists
(`rppd/rppd/src/rd_fn.rs`), and the row the loader builds has no field for them.

**What the body actually depends on is a string inside a row.** `body.py` has
the shape rppd's own documented sample has: the SQL is assembled as a Python
string at call time - `"select ref_code, settled_at from {} where id = %s"
.format(TABLE)` - and handed to `cur.execute`. So the columns the function
depends on are named inside a string, inside the `code` column, inside a row of
a table. **Derived**, from three stated limits: a history row keeps the checksum
of the script file that ran; a YAML snapshot covers tables and columns, their
defaults, keys and owners, and no functions or view queries at all; and
`pg_dump --schema-only`, which does see catalog functions, does not see a Python
body held in a table row, because that is data. Section 4 of
`what-the-database-is.sql` is therefore a `position()` call on the body text and
a look in `information_schema` - which is the whole of the tooling available.

**The comment in the body is the other half of the joke.** `body.py` carries
three `rppd-requires-*` lines in a comment, because a person will read them.
Nothing else will: rppd does not read a marker in the source for this, and no
marker for it exists. (The sandbox's design notes do describe a source marker
for the *runtime* - `# rppd: RustSandbox`, which may only ask for the sandbox
and whose disagreement with the column holds the row back - and that is a
different column and listed there as design; `ex/p2/15-held-back/` covers what
of the runtime gate is built.)

**And a column can simply be missing.** The extension's CREATE-only script has
grown an ALTER for `required_version` and not for the two columns it points at:
its own header says that is how the git-source columns, `min_schema_version` and
`schema_git_tag`, came to be missing from installs made by it (**shipped**,
`rppd/rppd-pg-c/pg_setup.sql`). rppd's startup pass over `rppd.yaml` adds them,
additively and without dropping anything. So the last query in `declare.sql`
can legitimately come back short, and a deploy that reads these columns has to
cope with their absence - which is cheap, because a column nothing reads costs
nothing to add and nothing to be missing.

## How to run it

Three terminals or one, plus the environment:

```sh
export NODES="n1 n2 n3" YX_DB=app FN_ID=1501
```

1. `sh both-sides.sh install` - `declare.sql` on every node, with `body.py`
   read in as the `code` column. It creates `dec_t` and `dec_sink`, installs
   the one function row with all three columns set, and reads the declaration
   back together with which of the four columns this install actually has.
2. `psql -X -h "$NODE1" -d app -v fn_id=1501 -f what-the-database-is.sql`, then
   the same on each other node. It writes nothing.
3. `sh both-sides.sh` - the pair, one line per node.

To see the halves move apart, roll a schema change on part of the cluster
between steps 1 and 3; `ex/p2/13-one-row/` is the roll and `ex/p2/14-check-row/`
is how to read where it got to. Nothing in this directory starts a roll.

## What to look for when it is run

- **The two version columns on the same line, and nothing having happened.**
  A node whose `node-ver` is below the row's `wants-ver` runs the body anyway,
  on the next commit to its table. That non-event is the finding.
- **`error` still NULL on the function row.** The contract in `rppd.yaml` names
  `error` as the place a version refusal's reason goes. Nothing writes one
  there, and nothing reads it: rppd never selects `error`.
- **Which of the four columns the install has.** An install made by the
  extension alone can hold `required_version` and neither of the columns it
  points at, until rppd's startup pass adds them. A short answer here is not a
  broken lab.
- **`required_version` coming back as `character 1`.** That is T7 of the public
  check, asserted on a real cluster, and the one fact about these columns that a
  test covers.
- **The `R` tag differing between nodes while the versions agree.** That is the
  case `min_schema_version` cannot express and `schema_git_tag` exists for: same
  version, different repeatable content.
- **The last column of `both-sides.sh`, `n of 2`.** Fewer than two means this
  node's schema lacks a column the body selects, and the only thing that will
  notice is the body, at the next event - unless `test_level` is set, which is
  `ex/p2/15-test-level/`.

## What it cannot show

- **Any of it running.** Nothing here was executed. No node answered, no row
  was printed, there is no timing and no row count anywhere in this directory.
- **A refusal.** There is none to show. The chapter describes no refusal on a
  schema mismatch because none exists.
- **Whether `rppd_function` is meant to replicate.** The column descriptions
  assume the table replicates, which is what makes its GRANTs the boundary of
  who may deploy a function; both public cluster checks say in their own
  comments that it is a plain local table there. `both-sides.sh install` writes
  one row per node for that reason, and the chapter lists the question as one
  for the author.
- **A cluster-wide version.** There is no query for it here because there is no
  query for it anywhere. `ex/p2/15-version-check/` gathers it node by node and
  prints what that costs.
- **The correct ordering.** This directory prints `max(version)`, which is text
  order, and labels it. The rule to copy, and what it changes, is
  `ex/p2/15-version-check/order.py`.
- **A git-sourced body.** `rppd_function` has five `source_git*` columns and
  `script_tag` beside the three this directory sets, and none of the five
  appears anywhere in rppd's source: the `code` column's own description
  explains that such a row is inserted with a placeholder which the cluster
  then replaces. They exist; a body arriving from git does not, and
  `ex/p2/09-git-source/` is where the commit a row may name is read.

## Source

`rppd/rppd/rppd.yaml` - the three columns with their descriptions, including
`min_schema_version`'s enforcement contract and the sentence that a tag is
identity and not ordering; `code` as `text NOT NULL` with its note on the
placeholder a git-sourced row carries; `checksum` as the sha256 rppd watches;
`error` and `runtime` beside them; `script_tag` and the five `source_git*`
columns; and the statement that this table's GRANTs are the boundary of who may
deploy a function. The file's own header for the additive deploy - absence means
unchanged, and no DROP is generated.

`rppd/README.md` - *What a function requires of the schema* for the table of
four values and for the sentence that rppd only keeps these columns and reads
none of them; *Usage* and *Test a function* for the one-line deploy statement;
*Python samples* for the body shape `body.py` follows, the SQL assembled with
`.format(TABLE)` and handed to `cur.execute`; *Schema* for rppd's own startup
pass with SchemaGuard. `rppd/release-notes/0.2.19.md`, 2026-11-04, for
`required_version` as a column of a function, stored only.

`rppd/rppd-pg-c/pg_setup.sql` - the same tables in the extension's CREATE-only
form, its header saying which columns went missing because such a script cannot
express an ALTER, the later ALTERs including `required_version`, and the column
comment repeating that rppd only keeps the flag.

`rppd/rppd/src/rd_fn.rs` - the loader's ten always-read columns and its
seventeen optional ones with the comment saying why that second group exists.
None of the three names is in either list, and neither is `error`.

`sge/src/dbm_log.rs` (`load_ok`) for a database's version read as the highest
its history holds per target and catalog, with the baseline row and the
cluster's `yt:` rows left out. `sge/src/hl_table.yaml` for `sge_history`'s
columns - `target`, `version` as a `varchar(80)`, `script_tag`, `source_type`
with its five kinds, `ok` and `times`. `sge/README.md`, *Schema snapshot
restriction notice*, for what a snapshot does and does not keep.

`yt-cluster-lite/tests/topology/92e_rppd_test.sh` T7 for `required_version` arriving
one character wide and NULL unless set, asserted on a real cluster in the
nightly's `PY_SCRIPTS` group (`topology/run_a.sh`); its header, and
`92_rppd.sh`'s, for `rppd_function` being a plain local table there and for
rppd having no `rppd_event` trigger in a YT Cluster, so a deploy is picked up at
a start or at the next whole-table reload a minute later.

`rppd/monty.md`, design notes of 2026-11-29, for the source marker that exists
for the *runtime* and not for these columns.

Chapter 2.15 for the argument, Part 1 chapter 16 for the per-table
configuration that decides whether a written row reaches another node, and
Part 4 chapter 02 for the deploy mechanism at length.
`ex/p2/15-version-check/` for the ordering and for gathering the cluster's
lowest, `ex/p2/15-held-back/` for the one gate of this shape that is built,
`ex/p2/15-test-level/` for the check that does fire on a deploy, and
`ex/p2/08-what-a-snapshot-keeps/` for what a snapshot does not record.
