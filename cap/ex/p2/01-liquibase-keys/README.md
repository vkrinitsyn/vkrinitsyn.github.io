# 01-liquibase-keys - the mapping, key by key, and the key that is refused

**Class: Verified** - the refusal is `a_file_with_an_unknown_field_is_refused`
in `schema_guard/src/lib.rs`, which runs in `cargo test` in that repository's
CI, and `refused/S1__unknown-key.yaml` is that test's case written as a file.
The two schema files here were **not** deployed and show no output.
**Requires:** nothing to read the three files side by side. To deploy either
one: the `sge` binary, `psql` and a PostgreSQL to connect to - which the
authoring machine has none of. To run the test: a Rust toolchain and the
`schema_guard` repository.

**Chapter:** 2.01, *The industry standard, and what is kept*
**Supports:** §Liquibase's YAML, key by key - the six-row mapping, the three
fields it pairs with nothing, the singular `constraint`, and the validation
that refuses an unknown key by name. Also the changeset chain refused, one
section earlier.

## What it shows

The same two tickets written twice: once as a Liquibase changelog, once as this
tool's declaration. The mapping is six rows and they are worth reading as pairs
rather than as a table of synonyms, because two of the six are not translations
at all.

| Liquibase YAML | this tool's YAML | what kind of row it is |
|---|---|---|
| `databaseChangeLog` | `database`, the root document level | a rename |
| `changeSet` | `schema`, with `schemaName` and `owner` | a different unit |
| `changes` | `tables`, the list of tables | a different unit |
| `id`, `author` | not used | nothing to identify |
| `createTable`, `addColumn` and the rest | `table` | verbs become a noun |
| `column:constraints` | `column:constraint`, with `foreignKey.references` | singular |

**The fourth row is the chapter's argument in one line.** `id` and `author` go
unused because there is no chain for them to identify a link in. In
`changelog.liquibase.yaml` the state of `users` is spread over two changesets
and you read both to know what the table is; in `schema/S1__schema.yaml` there
is one declaration, no version inside the file, and the third ticket edits it
rather than appending to it. That is the vendor's own feature list - no
changeset as a predefined linked list, no unique version or order required on a
schema file, one file easy to handle with `diff` and `merge` - and the file
itself is chapter 04's.

**The second and third rows are where a reader loses time.** A `changeSet` is
not a schema and `changes` is not a list of tables; the units differ, so the
translation is not key-for-key but a collapse of many changesets into one
declaration per schema.

**Three fields sit beside the mapping rather than inside it**, as additions
this format has: a column's `defaultValue`, its `description` - which reaches
the database as a `COMMENT ON COLUMN` - and its `sql`, appended to the column's
own definition. A foreign key carries its own `sql` beside `references`. All
four are in the library's schema definition, `schema_guard/src/schema.yaml` -
**shipped** - and `created_at` in the translation carries three of them at once.

**And the singular `constraint` is the one that bites.** Liquibase's key is
plural. A file written from Liquibase habit says `constraints:`, which is not a
key the schema definition contains, so it is refused by name before anything is
deployed - `SG-E009`, with the key in the message. `refused/S1__unknown-key.yaml`
uses `colour`, the key the product's own test uses, so the file and the test are
the same case. A wrong indent fails earlier, as a parse error, and never reaches
the validator.

## How to run it

The refusal, as the test, in a clone of the `schema_guard` repository:

```sh
cargo test a_file_with_an_unknown_field_is_refused
```

The two files against a database:

```sh
# fill the four connection lines in sge.cfg first; it names no host
sge -c sge.cfg --source_dir=./schema  plan     # what the translation would do
sge -c sge.cfg --source_dir=./schema  migrate  # deploy it
sge -c sge.cfg --source_dir=./refused plan     # SG-E009, naming the key
```

`plan` is `migrate`'s dry run and changes nothing. Both commands connect to the
history database before they read a file, so neither runs without a server.

`changelog.liquibase.yaml` is reference material and is not run by anything in
this estate: no Liquibase was involved in writing it.

## What to look for

- **The two changesets against the one declaration.** Count what you have to
  read to answer "what columns does `users` have". That is the whole claim of
  the declarative half, and `ex/p2/01-second-folder/` is the other side of it:
  what you do when the chain already exists.
- **`id: 1` and `author: dev` have no counterpart.** Not dropped as redundant -
  there is nothing for them to name.
- **`constraint` against `constraints`.** The refusal is the same one
  `colour` gets. A key the schema definition does not contain is refused by
  name, and the name is the diagnosis.
- **The refusal is before the deploy, not during it.** Validation happens when
  the file is loaded, so a bad key stops the run with nothing applied -
  `load_schema_from_src` validates and then returns the document.
- **One bad key refuses the whole run.** Which is why the unknown key sits in a
  directory of its own here.

## What it cannot show

- **Neither schema file was deployed.** No SQL, no history row and no output is
  shown for them: the authoring machine has no PostgreSQL.
- **The test was not run here either.** It runs in `schema_guard`'s CI, and this
  example cites it.
- **The Liquibase side is a shape, not a reference.** It was written from the
  key names the author's article lists. This estate cites no Liquibase
  documentation, so nothing here is a statement about what Liquibase does today,
  and its other changelog formats, its preconditions, contexts, labels,
  placeholders and callbacks are described nowhere in the estate at all.
- **The mapping's exactness is a re-check, not a test.** Each of the six rows
  was read against `schema_guard/src/schema.yaml` and still holds; no test
  asserts the pairing, because the pairing is about another vendor's format.

## Source

The six-row mapping and the three additional fields are the author's article
*Migrating from Flyway and Liquibase* - **asserted** - re-checked against
`schema_guard/src/schema.yaml` and **derived** as still exact. The keys
themselves - `database`, `schemaName`, `owner`, `tables`, `table`,
`tableName`, `description`, `columns`, `column`, `name`, `type`,
`defaultValue`, `constraint`, `primaryKey`, `nullable`, `foreignKey`,
`references`, `sql` - are that file's own definitions, **shipped**. The
`COMMENT ON COLUMN` a description becomes is `schema_guard/src/table.rs`;
a column's `sql` appended to its definition is the same file - both
**shipped**. The refusal is `schema_guard/src/lib.rs`, test
`a_file_with_an_unknown_field_is_refused`, run by `cargo test` in
`schema_guard/.github/workflows/ci.yml` - **tested**; `SG-E009` is its message,
in `schema_guard/locales/lib.yml`, and the validation itself is
`load_schema_from_src` in the same file. The declarative feature list the
chain's refusal is stated in is the product page,
`dbinvent/scripts/content/sge.mjs` - **asserted**.
