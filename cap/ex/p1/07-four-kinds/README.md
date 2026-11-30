# 07-four-kinds - six business rules, written twice

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL, one session, and the `btree_gist` extension for
rule 4 (it ships with PostgreSQL's contrib and needs `CREATE EXTENSION`). No
cluster.

**Chapter:** 1.07, *The schema is not a suggestion*
**Supports:** the chapter's table of six rules, and its claim that reading the
right-hand column as one sentence says the same thing six times - "the
application's version has a window, and the constraint does not."

## What it shows

`schema.sql` declares the chapter's six rules as the four kinds of constraint
plus two index features, each preceded by the English sentence it encodes and
followed by a note on what the application version misses.

| Rule | Kind | Declaration |
|---|---|---|
| one e-mail, one account | unique | `CREATE UNIQUE INDEX ... ON account (lower(email))` |
| a permission needs a membership | foreign key | `REFERENCES membership(id) ON DELETE CASCADE` |
| a quantity is not negative | check | `CHECK (qty >= 0)` |
| two bookings do not overlap | exclusion | `EXCLUDE USING gist (room WITH =, during WITH &&)` |
| an invoice number is used once | unique | `PRIMARY KEY` over a sequence default |
| exactly one active version | unique, partial | `CREATE UNIQUE INDEX ... (fleet_id) WHERE active` |

`application-version.sql` then writes out the chapter's "The application
version" column as six plpgsql functions against tables that carry none of
those rules. Every window is marked in the source with `>>> WINDOW n <<<`, and
the file ends by counting them: the length of each function and how many
windows it contains.

They are plpgsql only so they can be read beside the schema. The window sits in
the same place in Java, Go or Python - wider there, because each statement is a
separate round trip.

## How to run it

```sh
psql -f schema.sql                      # the rules, and an inventory by kind
psql -f schema.sql -f application-version.sql   # and the same rules, moved out
```

Neither file changes anything outside the `fourkinds` schema, which the first
line drops and recreates.

## What to look for

- **Rules 1 and 6 are indexes, not constraints.** A unique index on an
  expression and a partial unique index cannot be written as table constraints,
  so neither appears in `pg_constraint`. `schema.sql` ends by listing them
  separately, from `pg_indexes`, precisely to make the omission visible. A rule
  inventory that reads one catalogue misses two of these six.
  `../07-what-the-rule-is/` is about that.
- **Rule 4 is the one the chapter says to dwell on.** An exclusion constraint
  enforces that no two rows satisfy a predicate *pairwise*. `app_book` in the
  other file is the honest attempt, and its comment says what closing its window
  would require: reading every potentially conflicting row and stopping anyone
  else inserting one while you decide.
- **Rule 6 enforces "at most one", not "exactly one".** The partial unique index
  cannot require that a fleet *has* an active version. That second half is not a
  constraint on this table, and saying so is the chapter's first honest limit -
  the closest thing is a deferred constraint trigger that counts at commit.
- **Rule 5 has two windows, not one.** `app_invoice` can hand the same number to
  two callers, and it can also *reuse* a number after a rollback, because a
  counter in a table is transactional in the wrong direction. A sequence is not
  a counter, and neither is the rule - the primary key is.
- **`ON DELETE CASCADE` is a second decision.** The foreign key forces someone to
  say what happens to the permission when the membership goes. The application
  version never asks the question, which is how systems end up with permissions
  pointing at nothing.

## What it cannot show

- No output is included, because this was not run. The refusals and their error
  codes are in `../../p1/06-invariants/`, which does the same thing from the
  invariant side; the concurrent case for rule 4 is in `../07-exclusion/`.
- It cannot show the part of the chapter that matters most in a cluster: that a
  constraint is "a rule plus a path by which its refusal reaches the decision."
  A single PostgreSQL owns both ends of that path. Jepsen finding 1, quoted in
  the chapter, is what happens when it does not.

## Source

The six rules and the four columns are the chapter's own table. `btree_gist`,
`EXCLUDE USING gist`, partial unique indexes and expression indexes are
documented PostgreSQL. The plpgsql versions are written for the book, and the
window markers are placed by hand at the statement boundary each one straddles.
