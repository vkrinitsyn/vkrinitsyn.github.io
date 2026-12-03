# 06-template-merge - what a template hands down, and in what order

**Class: Simulated** - `merge.py` is a self-contained program, no database, run
on the authoring machine, and the output below is its real output. It is a port
of two functions read out of the crate, so it is evidence about the shape of the
merge and never about the crate's code. `P1_0__fn.sql`, `S1_0__fields.yaml` and
`S2_0__list.yaml` need a PostgreSQL and were **not run**: they show no output at
all.
**Requires:** Python 3 for `merge.py` - nothing else, no arguments. `run.sh`
needs `psql`, the `sge` binary, a database it may create the schemas `tmpl` and
`tmpl2` in, and the four connection lines of `sge.cfg`. No cluster, no container
runtime: nothing in the cluster material mentions templates, so this directory
is single-node throughout.

**Chapter:** 2.06, *Table templates and custom SQL in a schema*
**Supports:** the section *What a template hands down, and what it keeps back* -
the six-row table of declarations and the reading of a list of several templates
that the chapter marks **derived**; and, under it, the claim that a template is a
construct the database cannot see.

## What it shows

Six rows of a table are easy to nod at, so `merge.py` writes the merge out as
data and runs it, field by field, over two declarations sitting beside it in the
directory.

**Part 1 is the table, demonstrated.** One template with every mergeable
declaration filled, and two children: `plain`, which declares one column and
nothing else, and `loud`, which overrides a column, a trigger, and all four of
the scalars. Three things are worth more than the row they come from:

- **An override replaces in place, so the child keeps the template's column
  order.** `loud` declares `changed_by` and `note`; it comes out
  `id, changed_by, changed_at, note` - the template's order, with the child's
  definition of `changed_by` sitting in the template's slot. A reader expecting
  the child's columns at the end does not get them (**shipped**,
  `schema_guard/src/table.rs`, `merge_from`'s column loop).
- **An override is a replacement and not a patch.** The template's `changed_by`
  carries `index: true`. `index`, `partition_by`, `defaultValue` and `encrypted`
  are fields of the *column*, so they ride the merged column - which means an
  index on a template's column is an index on every child, and a child that
  restates the column for its type alone takes the index off with it
  (**shipped**, `schema_guard/src/column.rs`, the index field).
- **Grants are appended and nothing is deduplicated.** `loud` restates
  `select: reader`, which the template already grants, and the merged list holds
  it twice (**shipped**, the `extend` in `merge_from`).

**Part 2 is the row that is in no document.** `data`, `data_file`,
`transaction` and `labelAdmin` are not merged at all - no line of `merge_from`
mentions them. Put dictionary rows on a template and the file is valid, the
parse is clean, and nothing reaches any child (**shipped**, `merge_from` by
omission; `derived` that the omission is deliberate - the chapter's own open
question).

**Part 3 and part 4 are the chapter's derived claim, which is the finding.** A
list of templates is applied in order, and *each* merge puts the incoming
template's columns in front of what is already there while letting what is
already there win a name collision (**shipped**,
`schema_guard/src/schema.rs`, `resolve_templates`, then `merge_from`). Two rules
pull opposite ways out of that one loop:

| | |
|---|---|
| collisions | the child beats every template; the template named **first** beats those after it |
| column order | the **reverse** of the list - the template named **last** supplies the leading columns |

So `template: [public.base_table, audit_template]` on the repository's own
`orders` gives a column list beginning with `audit_template`'s `changed_by`, and
reading the list as "a, then b, then c" gets the precedence right and the order
backwards. Nothing in either repository documents a list at all, and no test
covers one.

**Part 5 is the one row that has a test behind it.** `security` is not copied but
rewritten: a step naming the template's own table becomes that step on the child,
which is what makes one row-security declaration serve four children. It is
**tested**, by two named cases `cargo test` runs in CI - see
`ex/p2/06-template-refusals/`, which is where those cases live.

## `merge.py`, as run

```

======================================================================
PART 1 - one template, two children, field by field
======================================================================

  declared: audit_t, plain, loud
  created:  plain, loud
            a template is not a table on any deploy path, so the
            database cannot say that either child came from one

  plain declares one column and nothing else. loud declares its own
  owner, description, sql, constraint, one overriding column and one
  overriding trigger.

  columns
  ----------------------------------------------------------------------
    plain  id, changed_by, changed_at, note
    loud   id, changed_by, changed_at, note
           ^ one list, same order, on both children. loud's
             changed_by replaced the template's entry IN PLACE, so
             the child keeps the template's column order.

  triggers
  ----------------------------------------------------------------------
    plain  tr_stamp (before update)
    loud   tr_stamp (after update)
           ^ matched by trigger name, the child's definition wins.

  grant
  ----------------------------------------------------------------------
    plain  select: reader
    loud   select: reader + select: reader + insert: writer
           ^ two identical `select: reader` entries on loud: grants
             are the template's then the child's, appended, and
             nothing is deduplicated.

  owner
  ----------------------------------------------------------------------
    plain  postgres
    loud   postgres

  description
  ----------------------------------------------------------------------
    plain  every child of this template gets this comment
    loud   the child's own comment, so the template's is not used

  sql
  ----------------------------------------------------------------------
    plain  tablespace pg_default
    loud   with (fillfactor = 70)

  constraint
  ----------------------------------------------------------------------
    plain  CHECK (changed_by <> '')
    loud   CHECK (changed_by <> 'nobody')

  The four above come down only when the child set none, so plain
  reads the template's and loud reads its own.

  and the index: changed_by carries index: true on the template, and
  index/partition_by/defaultValue/encrypted are fields of the COLUMN,
  so they ride the merged column:
    plain  changed_by  index=True  type=varchar(80)
    loud   changed_by  index=False type=varchar(200)
  loud overrode the whole column, so it took the index off with it -
  an override is a replacement, not a patch.

======================================================================
PART 2 - the four declarations a template does not hand down
======================================================================

  on the template:
    data         ["the template's own row"]
    data_file    None
    transaction  table
    labelAdmin   audit_admin

  on the children, after the merge:
    plain  data=None, data_file=None, transaction=None, labelAdmin=None
    loud   data=None, data_file=None, transaction=None, labelAdmin=None

  Nothing is wrong with the file and nothing reaches either child.
  Dictionary rows on a template are the surprise of the set: `data`
  parses, validates, and is dropped on the floor by the merge.

======================================================================
PART 3 - a list of two templates: the sample's own order
======================================================================

  declared: template: [tmpl2.base_table, audit_template]   (on orders)

  users  (one template)   id, created_at, updated_at, email, name
  orders (two templates)  changed_by, id, created_at, updated_at, total

  The list is applied in order and EACH merge puts the incoming
  template's columns in front, so the result is the reverse of the
  list: audit_template was named second and leads.

  step by step, as resolve_templates runs it:
    as declared
      total
    after merge_from(base_table)
      id, created_at, updated_at, total
    after merge_from(audit_template)
      changed_by, id, created_at, updated_at, total

  grant on orders: ['all: app_user']
  base_table's `all: app_user` came down; audit_template declares none.

======================================================================
PART 4 - so what wins what, on a list of three
======================================================================

  template: [a_t, b_t, c_t], each declaring a column `k`

  child   (declares `own`)  order: k, c, b, a, own
          k came from:            from a_t
  child_k (declares `k`)    order: k, c, b, a
          k came from:            the child's own

  Two rules, pulling opposite ways, out of one loop:
    collisions    the child beats every template; the template named
                  FIRST beats those after it
    column order  the REVERSE of the list - the template named LAST
                  supplies the leading columns

  Reading `template: [a, b, c]` as `a, then b, then c` gets the
  precedence right and the order backwards. Nothing in either
  repository documents a list at all, and no test covers one.

======================================================================
PART 5 - the one declaration that is rewritten rather than copied
======================================================================

  on the template    schemaPath: ['orders_t.dept']
  on orders_2025     schemaPath: ['orders_2025.dept']
  on orders_2026     schemaPath: ['orders_2026.dept']

  A row-security declaration names a path through the schema by table
  and column, and a template is not a table - so a straight copy
  would give every child a path to nothing. A step naming the
  template's own table becomes that step on the child. A step naming
  any other table is left alone, and a bare column name stands.

  This part is the one with a test behind it: two named cases in the
  crate's row-security tests, which `cargo test` runs in CI. The rest
  of this program has none - see the README.

all assertions passed

```

## How to run it

```sh
python3 merge.py                   # needs nothing

# the live half, which was not run for the book
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # plan, migrate, then read the catalog back
```

`run.sh` applies both S files in version order with the P file before them, then
reads the column order, the trigger, the grants and the comments out of the
catalog. The P file is there because `S1_0__fields.yaml`'s template names
`set_changed_at()` in a trigger's `proc`, which no declaration can create.

## What to look for

- **`\d+ tmpl.plain` and `\d+ tmpl.loud`, side by side.** Same column order on
  both, the fourth column `note` on both, `changed_by` `varchar(80)` on one and
  `varchar(200)` on the other. If `loud`'s columns come out with `note` and
  `changed_by` at the end, the in-place override is wrong and part 1 of the model
  with it.
- **The index.** `plain` should have an index on `changed_by` and `loud` should
  have none, from a difference of one restated column. That is the sharpest edge
  in the merge and it is invisible in the file.
- **The grant rows.** Whether the duplicate `select: reader` reaches PostgreSQL
  twice is PostgreSQL's business - a `GRANT` of a privilege already held is
  not an error - so the thing to read is the generated SQL in the `plan`
  output above the migration, not the catalog.
- **`\dt tmpl.*`: two tables where three were declared.** And nothing anywhere
  saying that either came from a template. This is not `CREATE TABLE ... LIKE`,
  not inheritance and not a partition parent; there is no catalog row to find.
- **`tmpl2`'s `ordinal_position` for `orders`.** `changed_by` at 1 is part 3's
  whole claim against a real catalog. If `id` comes out at 1, the list is applied
  the other way and the chapter's derived paragraph is wrong.
- **The row count on both children: zero.** The template declares one `data` row
  and hands it to nobody.

## What it cannot show

- **`merge.py` does not call the product.** There is no connection, no parse and
  no generated statement in it. The two declarations are TRANSCRIBED by hand from
  the YAML beside them, and a transcription can be stale: it was written on
  2026-12-01 against crate version 2.6.0. The assertions at the bottom are what a
  later reader should run first - they fail on an order that has moved, not on a
  message that has been reworded.
- **Nothing here is **tested** except part 5.** Triggers, grants, owner,
  description, `sql`, `constraint` and the whole list-order behaviour have no
  test in either repository. The two integration tests that would cover the
  column merge end to end - `schema_guard/tests/sqlite_samples.rs` and
  `tests/mysql_samples.rs`, which take every YAML file in the test directory as a
  sample and assert every non-template table's columns against a real catalog -
  sit behind the `sqlite` and `mysql` features, and the crate's CI matrix builds
  only the default features and `--features slog`
  (**shipped**, `schema_guard/Cargo.toml` `[features]` and the `[[test]]`
  `required-features` entries, with `.github/workflows/ci.yml`). So neither runs,
  and no test deploys a template against PostgreSQL at all.
- **It says nothing about what a template may legally hold.** The skip comes
  before each vendor plan's own refusals, so a template declaring triggers passes
  the MySQL plan without complaint and the child inheriting them is the
  declaration refused (**shipped**, `schema_guard/src/mysql.rs`, the
  `is_template` continue above the trigger check; the same shape in
  `src/sqlite.rs`). `ex/p2/06-template-refusals/` is the refusals; this directory
  is the merge.
- **No part of it is the cluster's.** A template is resolved at parse time on one
  node, and nothing in the cluster material mentions templates.

## Source

`schema_guard/src/table.rs` `merge_from` for all six rows of the merge and for
the four it omits; `schema_guard/src/schema.rs` `resolve_templates` for the
order a list is applied in and for the lookup over one parsed document;
`schema_guard/src/security.rs` `of_child` for the path rewrite of part 5, with
its review mark dated 2026-11-22. `schema_guard/src/table.rs` `is_template` and
the two deploy plans of `src/schema.rs`, with `src/mysql.rs`, `src/sqlite.rs`
and `src/superset.rs`, for the skip on every path that would create something.
`schema_guard/src/column.rs` for `index`, `partition_by`, `defaultValue` and
`encrypted` being fields of a column. `S2_0__list.yaml` is
`schema_guard/tests/example_template.yaml` with its schema renamed, and its
`template: [public.base_table, audit_template]` is the sample's own order.
`sge/README.md` names columns, triggers and grants and stops there, which is the
whole of the published account. `P1_0__fn.sql` is shaped after
`sge/examples/sql-and-yaml/P1_0__sp.sql`. Chapter 2.06 for the argument;
`ex/p2/06-template-refusals/` for what a bad reference does, and
`ex/p2/06-sql-slots/` for the `sql` and `constraint` fields this directory only
passes down.
