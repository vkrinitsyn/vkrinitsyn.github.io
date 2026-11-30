# 07-what-the-rule-is - asking the running system what the rule currently is

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL and one session. Read-only against the catalogue,
except for the small schema `drift.sql` makes and drops. No cluster.

**Chapter:** 1.07, *The schema is not a suggestion*
**Supports:** the chapter's §The schema as a reviewed artifact, and the sentence
that for a rule living in application code "there is no single diff that changes
the rule, no review that sees all of it, and no way to ask the running system
what the rule currently is."

## What it shows

**`inventory.sql`** asks the question and gets one result set back: every rule
in a schema, with its definition and whether it can be overridden. It reads six
places, because a rule can live in any of them:

| Where | Why a `pg_constraint` query misses it |
|---|---|
| `pg_constraint` - primary key, unique, foreign key, check, exclusion | it does not |
| unique **indexes** - expression and partial | an expression or partial unique index cannot be a table constraint, so it has no `pg_constraint` row |
| `NOT NULL` | a column attribute, not a constraint row, in PostgreSQL 17 and earlier |
| triggers | where every rule that is not expressible as a constraint ends up |
| row-level security policies | a rule about who may read or write a row, stored nowhere near the others |
| domain checks | attached to a type, so enforced on every column of that type, present and future |

It ends with a count by kind - the number worth watching - and the four
properties of that number: exact, current, complete, diffable.

**`drift.sql`** turns the inventory into a function, keeps snapshots of it in a
table, and diffs two of them. It then stages a worked drift: one reviewed change
(a new partial unique index), one harmless one (a new column), and one
`ALTER TABLE ... DROP CONSTRAINT` of the sort that happens at a prompt during an
incident. The diff reports all three, labelled `ADDED` and `REMOVED`, and the
last query reduces it to the one line worth an alarm.

## How to run it

```sh
psql -f inventory.sql                    # defaults to the public schema
psql -v schema=fourkinds -f inventory.sql    # after ../07-four-kinds/schema.sql
psql -f drift.sql                        # the worked before-and-after
```

`inventory.sql` only reads. `drift.sql` creates two schemas it owns,
`ruleaudit` and `drifty`, and drops both on its last two lines - the first of
which is the line you would omit in real use, because the function and the
snapshot table are the things worth keeping.

## What to look for

- **Point `inventory.sql` at `fourkinds`.** Two of that schema's six rules are
  unique *indexes* and will not appear in `pg_constraint` at all. The chapter's
  rule 1 (one e-mail, one account, on `lower(email)`) and rule 6 (exactly one
  active version) are both in that blind spot. A constraint inventory that reads
  one catalogue misses a third of the rules in the chapter's own example.
- **`NOT NULL` is usually the largest row count.** It is the most common rule in
  any schema and the one nobody counts. Counting it changes how the rest of the
  list reads: most of what a schema enforces is not the clever part.
- **The `override` column.** `immediate`, `deferrable` or `deferred`, read from
  `condeferrable` and `condeferred`. It is the audit question for
  `../07-override/`: which rules in this database *have* a session-level escape
  hatch, and is that the set somebody chose?
- **`REMOVED` is the line that matters in `drift.sql`.** Nothing else in a
  system reports a dropped constraint. The application still compiles, the tests
  still pass, the schema file in the repository still says the rule is there,
  and the data quietly begins to contain exceptions nobody has counted - which
  is the chapter's "the exceptions are discovered later, by a report that does
  not balance."
- **The diff is the chapter's argument, mechanised.** A rule in the schema has a
  version, an author, a diff, a review and a plan phase. The inventory is how
  you check that the plan phase told the truth.

## What it cannot show

- No output is included, because this was not run. The output depends entirely
  on which schema you point it at, which is rather the point.
- **It cannot find the rules that are not there.** A rule enforced only in
  application code produces no catalogue row, by definition, and that absence is
  indistinguishable from the rule not existing. This is the asymmetry the
  chapter is about, and the only way an example can show it is by the question
  having no answer on the other side.
- It reads one database. A cluster's rules are per-node and should be identical;
  verifying *that* is a different query against several nodes, and chapter 29's
  configuration-as-a-table is where the book takes it up.
- Triggers and policies are listed, not interpreted. The inventory tells you a
  rule exists and gives you its definition; whether a trigger's body enforces
  what its name claims is a code review, not a query.

## Source

`pg_constraint`, `pg_indexes`, `pg_attribute.attnotnull`, `pg_trigger`,
`pg_policy`, `pg_get_constraintdef`, `pg_get_triggerdef`, `pg_get_expr`,
`condeferrable` and `condeferred` are documented PostgreSQL catalogues. The
chapter's §The schema as a reviewed artifact, and the schema tool it describes -
declarations in YAML, applied in order, each file once, recorded in a history
table, with a plan step and a snapshot - are the chapter's own; this is the one
property of that tool the chapter's argument needs, written for the book.
