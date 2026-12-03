# 06-comment-cut - a `--` cuts a value, and a name is cut rather than refused

**Class: Verified** - both rules are pinned by two named unit tests of the
crate, which `cargo test` runs in its CI under each of its two feature sets,
and the 22 asserted pairs in part 1 below are theirs, copied from the test
file. `cut.py` is a **Simulated** port of the same three functions, run on the
authoring machine: part 1 is the port checking itself against those pairs, and
parts 2 to 5 are the port alone - real output of that program, evidence about an
argument and never about the crate's code. `P1_0__fn.sql` and `S1_0__cut.yaml`
need a PostgreSQL and were **not run**: they show no output at all.
**Requires:** Python 3 for `cut.py` - nothing else, no arguments. `run.sh`
needs `psql`, the `sge` binary, a database it may create a schema called `cut`
in, a role called `reader`, and the four connection lines of `sge.cfg`. No
cluster, no container runtime.

**Chapter:** 2.06, *Table templates and custom SQL in a schema*
**Supports:** the section *`--` cuts a value, and an identifier is truncated
rather than refused* - all of it: the three quoting forms kept since 2.3.1, the
`description` exemption, the value that begins with `--` and comes out empty,
the documentation's own four placeholder slots, and the five separators that
truncate a name.

## What it shows

Every SQL-bearing field of a declaration passes through one of two functions on
its way out of the YAML, and the two behave differently enough that knowing one
is worse than knowing neither.

**`as_esc` treats a `--` as the author's comment** and drops everything from it
to the end of the value. Since 2.3.1 a `--` inside a quoted text is kept, and
the quoting honoured is PostgreSQL's three forms - `'...'`, `"..."` and
`$tag$...$tag$`, the empty tag `$$` included. **Tested**, by
`a_double_dash_inside_a_quoted_text_is_kept` in `schema_guard/src/utils.rs`,
whose fifteen asserted pairs are part 1's first block. Its doc comment carries
the version the fix landed in.

**`safe_sql_name` truncates an identifier at the first space, dot, semicolon,
newline or tab** rather than refusing it. **Tested**, by `safe_test` in the same
file, seven pairs. `order id` is the column `order`; `a;b` is the column `a`; a
name starting with a separator is the empty string. Nothing warns, and the
statement that comes out is valid SQL for the wrong object - which is the worst
of the three possible outcomes, because neither the tool nor PostgreSQL has
anything to complain about.

**The edge is not contrived, and part 2 is where that is settled.** The crate's
own README prints a declaration with every custom-SQL slot filled, and fills
five of them with values beginning `--`. Read through `as_esc`, every one is the
empty string. Four are of the form `-- some SQL suffix on table create`, which
is the shape the chapter counts; the fifth is sharper:

- **`references: --fk_table` does not make a foreign key to nowhere - it makes
  no foreign key at all.** `references` is read with `as_esc` and nothing else,
  and the line that follows it is
  `let (foreign_key, fk_set) = if references.len() == 0 { (None, false) }`
  (**shipped**, `schema_guard/src/column.rs`, `Column::new`). The empty string
  takes the whole `foreignKey` block with it, and clears `fk_set`, which is one
  of the three conditions that decide whether the column gets a `constraint`
  object at all.

They are placeholders and a reader is meant to replace them. The trouble is what
they teach: a value whose first two characters are `--` is not a commented-out
example of a suffix, it is the absence of one, silently.

**One field is exempt, and it is the one that looks least like SQL.** A
`description` is read with `as_str` and goes into a `COMMENT` as one literal, so
a `--` in it is text (**shipped**, `schema_guard/src/column.rs` and
`src/table.rs`, each with its `[2.3.1]` note). `defaultValue` is not exempt -
part 3 is the two side by side on the same three values.

## `cut.py`, as run

```

======================================================================
PART 1 - the pairs the two CI tests assert, through the port
======================================================================

  as_esc - 15 cases from a_double_dash_inside_a_quoted_text_is_kept

   ok   'now() -- when it was made'          -> 'now()'
   ok   '-- all of it'                       -> ''
        a value that BEGINS with -- is nothing at all
   ok   'plain'                              -> 'plain'
   ok   ''                                   -> ''
   ok   'a - b'                              -> 'a - b'
        one dash is no comment
   ok   "'a--b'::text"                       -> "'a--b'::text"
   ok   "'a--b'::text -- the default"        -> "'a--b'::text"
   ok   "'it''s -- fine' -- cut here"        -> "'it''s -- fine'"
        a doubled quote stays inside
   ok   '"odd--name" -- c'                   -> '"odd--name"'
   ok   '$$ a -- b $$ -- c'                  -> '$$ a -- b $$'
   ok   '$fn$ x -- y $fn$::text -- c'        -> '$fn$ x -- y $fn$::text'
   ok   'price > $1 -- a parameter, no quote' -> 'price > $1'
   ok   "'never closed -- so it is its text" -> "'never closed -- so it is its text"
   ok   '$$never closed -- text'             -> '$$never closed -- text'
   ok   "\u0442\u0435\u0441\u0442 '--' -- \u0434\u0430" -> "\u0442\u0435\u0441\u0442 '--'"
        not cut inside a character

  safe_sql_name - 7 cases from safe_test

   ok   'a;'                                 -> 'a'
   ok   'a'                                  -> 'a'
   ok   'a '                                 -> 'a'
   ok   ''                                   -> ''
   ok   'a. '                                -> 'a'
   ok   'a\n '                               -> 'a'
   ok   'a\t '                               -> 'a'

  22 of 22 cases agree with what CI asserts.

======================================================================
PART 2 - the documentation's own declaration, read through as_esc
======================================================================

  on         field                  what the parse keeps
  ------------------------------------------------------------------
  table      constraint             ''
  table      sql                    ''
  column id  foreignKey.references  ''
  column id  foreignKey.sql         ''
  column id  sql                    ''

  Five values, five empty strings. Four of them are of the form
  `-- some SQL suffix on ...` and the chapter counts those four; the
  fifth, `references: --fk_table`, is a different shape with a
  sharper consequence than a missing suffix:

    references is read with as_esc and nothing else, and
    `if references.len() == 0 { (None, false) }` follows it
    (schema_guard/src/column.rs, Column::new). So the empty string
    does not make a foreign key to nowhere - it makes NO FOREIGN KEY
    AT ALL, and clears fk_set with it, which is one of the three
    things that decide whether the column gets a constraint object.

  They are placeholders, and a reader is meant to replace them. The
  trouble is what they teach: a value whose first two characters are
  `--` is not a commented-out example of a suffix, it is the absence
  of one, silently.

======================================================================
PART 3 - the one SQL-bearing field that is exempt, and the one that is not
======================================================================

  description  as_str      - whole, `--` and all: it goes into the
               (no as_esc)   COMMENT as one literal, so a `--` in it
                             is text and not the start of a comment
                             (schema_guard/src/column.rs, with its
                             [2.3.1] note; table.rs the same)

  defaultValue as_esc      - cut like any other SQL

    defaultValue: "'a--b'"               -> "'a--b'"
    description:  "'a--b'"               -> "'a--b'" (unchanged)
    defaultValue: '-- to be decided'     -> ''
    description:  '-- to be decided'     -> '-- to be decided' (unchanged)
    defaultValue: 'now() -- on insert'   -> 'now()'
    description:  'now() -- on insert'   -> 'now() -- on insert' (unchanged)

  Since 2.3.1 the quoting is honoured, so a default of 'a--b' is the
  whole string where before 2.3.1 it was 'a - a statement that does
  not parse. That is the fix the first test above pins.

======================================================================
PART 4 - an identifier is truncated rather than refused
======================================================================

  The separators are space, dot, semicolon, newline and tab, and the
  name is cut at the first one of them. Nothing warns.

  written                  the object     and so
  ------------------------------------------------------------------
  'order id'               'order'        the column `order`, and `id` is gone
  'a;b'                    'a'            the column `a`
  'public.orders'          'public'       the column `public`
  ' leading'               ''             the empty string
  ';'                      ''             the empty string
  'ok_name'                'ok_name'      itself - nothing here is wrong

  The statement that comes out is VALID SQL for the wrong object,
  which is the worst of the three possible outcomes: not a refusal,
  not a syntax error from PostgreSQL, but a different column.

  Which names go through it: a column's, a trigger's, every grantee
  of a grant block, labelAdmin and a versionColumn. Which do NOT:
  type, defaultValue, sql, constraint and a trigger's proc - those
  are passed through as_esc and then written verbatim.

======================================================================
PART 5 - the two functions on one declaration
======================================================================

  A column declared

      - column:
          name: order id
          type: integer
          sql: -- not null for now

  is the column 'order' with no suffix at all.
  Both halves are silent, and between them the file says one thing
  and the database gets another. This is why the crate's own guidance
  reads as it does: a schema file is code, to be reviewed as code,
  and never built from user input.

all assertions passed

```

## How to run it

```sh
python3 cut.py                     # needs nothing

# the two tests the pairs come from, which need only the crate
cd schema_guard && cargo test a_double_dash safe_test

# the live half, which was not run for the book
psql -c 'create role reader'
$EDITOR sge.cfg                    # the four connection lines
sh run.sh                          # plan, migrate, then read the catalog back
```

`S1_0__cut.yaml` puts each shape where a declaration actually puts it, and
`P1_0__fn.sql` creates the two objects it names and cannot declare - among them
a function called `"odd--name"`, so that the double-quoted case is a real object
rather than a fragment.

## What to look for

- **In the `plan` output, the generated statements.** That is the only place
  both functions are visible at once: a `CREATE TABLE` whose column list says
  `order integer` where the file said `order id`, with no suffix after it, and a
  `GRANT SELECT ... TO reader` where the file said
  `reader; drop table cut.cut_me`. Neither is accompanied by a warning.
- **The column list in the catalog, against the file.** Eleven columns are
  declared and the names of three of them are not the names in the file. A
  reader who has the file open is the only person who will notice.
- **`no_default`, which should have no default at all** - not a default of the
  text, and not an empty `DEFAULT` clause that fails to parse. The guard is
  `def.len() > 0` (**shipped**, `schema_guard/src/loader.rs`, the column DDL
  assembly), and it is why a value that cuts to nothing is a missing clause
  rather than a broken statement.
- **`quoted_single`, `quoted_double` and `quoted_dollar`, which should each
  carry their whole value.** These are the 2.3.1 fix against a real parser. If
  `quoted_single` comes out `'a` the fix is not in the build being run, and
  before 2.3.1 that statement did not parse at all.
- **The table's comment, with its dashes intact.** The one SQL-bearing field
  that keeps them.
- **That the table still exists at the end.** The `drop table` in the grantee's
  name is truncated away, which is the one place where truncation is the safe
  behaviour rather than the surprising one. It is the same rule either way: the
  name is cut, never refused.

## What it cannot show

- **`cut.py` does not call the product.** There is no connection, no YAML parser
  and no generated statement in it. Part 1 is the only part with an authority
  behind it, and that authority is the test file rather than this program: if
  part 1 printed `BAD` on any line, the port would be wrong and parts 2 to 5
  worthless. It was run on 2026-12-01 against crate version 2.6.0.
- **The port is not faithful on non-ASCII identifiers, and the crate may not be
  either.** `safe_sql_name` takes a *character* position from
  `chars().position(...)` and then slices the string by *byte*
  (**shipped**, `schema_guard/src/utils.rs`); this model slices by character
  throughout. The two agree on every ASCII name, which is every name in both
  tests. What a name mixing multibyte characters with a separator does is
  **derived** from reading those two lines and is not settled here: the byte
  index can land before the intended cut, and can land inside a character. It
  belongs on a list to verify, with a case added to `safe_test`, and this
  directory does not assert an answer.
- **No run and no output for the YAML.** This machine has no PostgreSQL, so
  `S1_0__cut.yaml` has never been applied. Everything under *What to look for* is
  written as an expectation to check, not as a result.
- **The six languages are not exercised.** Nothing here produces a message at
  all, which is rather the point: neither function warns, in any language.
- **It says nothing about the file-level comment scanner.** The `--` that opens
  a script's `--single-transaction=false` marker is a different function reading
  a different thing, and it is `ex/p2/06-single-transaction/`.

## Source

`schema_guard/src/utils.rs` for all three ported functions - `as_esc`,
`comment_start` with its three quoting forms and `dollar_tag`, and
`safe_sql_name` - and for the two tests the pairs are copied from,
`a_double_dash_inside_a_quoted_text_is_kept` (whose doc comment carries the
2.3.1 mark) and `safe_test`.
`schema_guard/.github/workflows/ci.yml` for `cargo test` under the default
features and under `--features slog`, which is what makes them **Verified**.
`schema_guard/src/column.rs` for which fields go through which function - the
`as_str_esc` calls on `type`, `defaultValue`, `sql`, a trigger's `event`, `when`
and `proc`, an index's four fields, and a foreign key's `references` and `sql`;
the `safe_sql_name` calls on a column's and a trigger's name and on
`versionColumn` - and for `Column::new`'s `if references.len() == 0` line, which
is part 2's finding. `schema_guard/src/table.rs` for the same on a table's `sql`
and `constraint`, on `labelAdmin`, and on every field of a `grant` block, and
for `description` being read with `as_str`. `schema_guard/src/loader.rs` for the
`def.len() > 0` guard that turns a cut-away default into a missing clause.
`schema_guard/README.md` for the declaration whose five `--` values part 2 reads.
Chapter 2.06 for the argument; `ex/p2/06-sql-slots/` for where each of those
fragments would have gone had it survived, and
`ex/p2/06-single-transaction/` for the other, unrelated, comment scanner.
