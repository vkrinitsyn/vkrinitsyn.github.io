# 14-a-tree-not-a-text - a condition added to the parse tree, and the refusal categories

**Class: Simulated** - `model.py` in this directory is a self-contained Python
program with no database, no proxy and no `signon`. It was run on the
authoring machine on 2026-12-04, and the output shown is its real output from
that run. It parses a small grammar of its own into a tree, adds a row
condition to the tree and prints the tree again, and it sorts sample
statements into the refusal categories the chapter names. It does not
exercise `ytproxy` or its parser, so it is evidence about the argument, not
about the code. Its tables, columns, department and grammar are its own, and
the grammar is deliberately small: what it does not read says nothing about
any real parser.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.14, *Filtering input and output*
**Supports:** the sections *The rewrite happens on the parse tree, never on
the text* - a condition added to the tree keeps the statement's own condition
whole, and a name inside a string is a value; and *Failing closed is a list
of refusals, and the list is the design* - the categories, as categories.

## What it shows

1. **The tree, against the text.** A statement whose own condition is an
   `OR` gets the row condition. Appended as text, the new condition binds to
   the last term only; added to the tree, it is ANDed with the statement's
   condition as a whole, and the printer brackets it.
2. **A string is a value.** A search of the text for a covered table's name
   finds it inside a string; the tree reads the table the statement names,
   which is not covered, and the statement is printed again as it was.
3. **The categories.** Each sample is sorted into one of the chapter's
   categories, by name: rewritten; passes, reading no table or naming no
   covered table; refused because it could hide a read, cannot be read and
   names a covered table, reads a covered table in a form not conditioned,
   has nobody to filter for, or would compute on ciphertext. A test of an
   encrypted column for `NULL` is the one comparison that passes.

## The run

```
$ python -I model.py
== 1. a condition added to the tree, and to the text
statement: SELECT id, note FROM crates WHERE note = 'red' OR note = 'blue'
text     : SELECT id, note FROM crates WHERE note = 'red' OR note = 'blue' AND dept IN ('north')
tree     : SELECT id, note FROM crates WHERE (note = 'red' OR note = 'blue') AND dept IN ('north')
the text form reads as: note = 'red' OR (note = 'blue' AND dept ...)
the tree form keeps the statement's own condition whole

== 2. a name inside a string is a value, not a table
statement: SELECT id FROM labels WHERE note = 'moved from crates'
text search says it names a covered table: True
the tree reads table: labels - covered: False
printed again: SELECT id FROM labels WHERE note = 'moved from crates'

== 3. sample statements, sorted into the chapter's categories
SELECT id, note FROM crates                    -> rewritten
                                                  SELECT id, note FROM crates WHERE dept IN ('north')
SELECT id FROM labels                          -> passes unchanged: names no covered table
SHOW search_path                               -> passes: its first word reads no table
DO $$ BEGIN NULL; END $$                       -> refused: could hide a read from the filter
CREATE VIEW all_crates AS SELECT * FROM crates -> refused: could hide a read from the filter
TABLE crates                                   -> refused: reads a covered table in a form not conditioned
COPY crates TO STDOUT                          -> refused: reads a covered table in a form not conditioned
SELEKT id FROM crates                          -> refused: cannot be read, and names a covered table
SELECT id FROM crates                          -> refused: nobody to filter for  [no subject]
SELECT id FROM crates WHERE manifest = 'x'     -> refused: would compute on ciphertext
SELECT id FROM crates ORDER BY manifest        -> refused: would compute on ciphertext
SELECT id FROM crates WHERE manifest IS NULL   -> rewritten
                                                  SELECT id FROM crates WHERE manifest IS NULL AND dept IN ('north')
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **Brackets come from the tree.** The printer adds them because the tree
  says the `OR` is one operand of the `AND`; nothing in the text had to be
  found or moved.
- **One rule for every sample.** Each statement is either rewritten, passed
  because it reads nothing covered, or refused with its category. There is no
  fourth outcome in which a statement on a covered table goes on as written.

## What it cannot show

- **That `ytproxy` behaves so.** The proxy's own rewrite and refusals are
  tested in its unit tests, `ex/p3/11-the-proxys-rewrite/`; its refusals on
  an encrypted column are in tests no run read compiled,
  `ex/p3/13-the-proxys-own-tests/`.
- **What the real parser reads.** The model's grammar is a few productions.
  The chapter says the filter reads what `sqlparser` reads and refuses an
  unreadable statement that names a covered table; the model has the same
  rule over a much smaller grammar.
- **Error codes and messages.** The model prints a category, not what a
  client is told.

## Source

`model.py` in this directory. The categories are the chapter's section
*Failing closed is a list of refusals, and the list is the design*.
