# 27-one-name - a wrapper that claims to be transparent must be tested on what it omits

**Class: Illustrative** - the feature does not exist. The chapter's own status is
"analysis and architecture, **no code**", with four phases planned and their test
criteria written, and this is one of those criteria.

**But phase 1 needs no cluster, no extension and no feature** - one stock
PostgreSQL, about ten seconds, and it produces a result a reader can reproduce
today. **It was still not run for this book**, because the authoring machine has
no local PostgreSQL either, so **no output is shown in this directory**. Of
everything in `ex/p1/`, phase 1 is the cheapest thing in the tree to settle.
Reasoning below is marked as reasoning wherever it is not something the chapter
states outright.
**Requires:** phase 1, one PostgreSQL and `HOST`. Phases 2 to 6, the unbuilt
feature plus `NODES`, `TBL`, `OWNED`, `FOREIGN`, `VIEW`, `CFG_ON`,
`CFG_FLAG_ONLY` and `SHADOW`.

**Chapter:** 1.27, *Infinite DML: writing rows this node does not hold*
**Supports:** §One name the application writes - the whole section: the
pass-through, the forward, the column defaults, and the three-field
configuration triple with its two enforcement points; §The copies: one parent,
children that come and go, for the parent being empty by construction and the
privileges; §What is being added, and what is deliberately not, for the pattern
phase 3 tests.

## What it tests

### The finding, demonstrable on a laptop

The chapter mentions this in passing as "a detail":

> The view carries the native table's column defaults, **explicitly**, because an
> insert through a view fills omitted columns from the *view's* defaults and not
> from the table's - a detail that would otherwise turn every identity column
> into a null.

Phase 1 builds a table with an identity column and two defaults, two views over
it - one created the obvious way, one with the defaults carried across - and
inserts the same row through all three.

*Reasoning, and this is the directory's point.* **All three inserts succeed.** No
error, no warning, no difference in the affected-row count. The naive view's row
has nulls where the table's defaults should be, and nothing in the statement's
result says so. An assertion of the form "the insert through the view works"
passes on it, and an application that omitted the column is by definition not
looking at it.

The general form:

> **a wrapper that claims to be transparent has to be tested on what it omits**,
> not on what it is given. Everything passed in explicitly will match by
> construction.

That applies to any view over any table, in any project, with or without this
feature - which is why it goes first and why it is worth running before the rest
of the chapter has any code.

The identity column is the chapter's own worst case, because a null primary key
fails *later and somewhere else*. The script notes that `generated always` turns
the same mistake into an outright refusal, which is better: a loud failure beats
a null.

### Phase 2's statements have to be byte-identical

The claim is that the application writes one name for both cases, so *reasoning:*
the test must write the same statement twice with only the key changed, or it is
not testing the claim. Then the rows must differ in **where they live** and not
in what they contain:

| | |
|---|---|
| the owned row | in the native table, by the ordinary cluster write of chapter 14 |
| the foreign row | **not** in the native table - "one side per key" - and visible through the view |

A foreign key appearing in the native table puts foreign rows into storage meant
to be disjoint, which is one of the thirteen designs the chapter dropped for
being larger than the problem.

### Phase 3 must be one transaction, or it tests nothing

> insert a row, **read it back**, modify it, **read it again** - inside **one**
> transaction

*Reasoning.* The read-back is the entire reason the local copy exists. A test
that commits between statements passes without the copy existing at all, because
the owner has the row by then. One transaction, four statements, and the
assertion is that statements two and four see what one and three wrote.

### Phase 4: this tree is accidentally the test for the server's half

> The flag is refused without the other two, **by the operator tool and by the
> server**, and the column check belongs to the server because the tool cannot
> see the table.

*Reasoning, and it is a nice accident.* Every script in `ex/p1/` writes
`yt_config` **directly**, bypassing the operator tool. So a direct insert of a
flag-only rule is exactly the input the server's half exists to refuse - and the
failure mode is quiet: the row is stored, the feature reads as on, and the
failure arrives later at the first foreign write.

Three inputs, all of which must be refused, and only the second can be judged by
the server alone: no companions at all; a column that does not exist; a column of
the wrong type, since the chapter says "drops **or retypes**".

### Phase 5's third assertion is the one a test forgets

A schema change that drops the timestamp column must turn the feature off. Three
observable parts, and *reasoning* says the third is the one that distinguishes
the specified behaviour from a broken table:

1. the foreign write is refused again
2. the refusal **names the reason** - back to `ex/p1/27-refusal/`, and it must be
   the configuration message rather than the generic one
3. **the owned write still works**, because nothing about it depended on that
   column

And the symmetrical check: a feature that turns itself off and does not turn
itself back on when the column returns is a different bug.

### Phase 6 asserts a refusal, not an absence

> the application gets the view and the function; the parent and the copies are
> granted to nobody. **That, and not a convention,** is what keeps writes off the
> copies.

*Reasoning.* "Nobody writes the copies" is satisfied by nobody trying, so the
test has to try and be refused. The phase also picks up the cheapest integrity
check in the whole design: the parent is "empty by construction - a constraint
that cannot hold, not inherited", so **a row in the parent is a contradiction**,
not a cleanup problem.

## How to run it

```powershell
$env:HOST="localhost"; ./one-name.sh
```

That runs phase 1 and prints the criteria for the rest. For the full run, when
the feature lands:

```sh
export NODES="host-a host-b host-c" TBL=orders OWNED=1 FOREIGN=7
export VIEW=... CFG_ON=... CFG_FLAG_ONLY=... SHADOW=...
./one-name.sh
```

## What to look for

**Phase 1's `label` column, row by row.** Row 2 is the trap. Note that all three
inserts reported success.

**In phase 2, the foreign key's absence from the native table.**

**In phase 3, that the second `select` returns a row at all.**

**In phase 4, an accepted flag-only write.** That is the finding, and it is
silent.

**In phase 6, `<no grants>` on every parent and copy.**

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**Phases 2 to 6 cannot run, because the feature does not exist.** They are
criteria awaiting a build, taken from the chapter's text.

**Phase 1 proves a PostgreSQL behaviour, not a product one.** It demonstrates
that the trap is real and that carrying defaults across avoids it. Whether *this*
feature's view carries them is a fact about code that does not exist.

**Phase 5 is described and not executed even in a full run**, because the
timestamp column's name is inside the encoded rule and the script will not guess
it. Supplying it would make the phase runnable; the script says so rather than
parsing a protocol buffer.

**It does not test the routing claim.** "The routing decision is made from the
node's shard map, cached in the backend, so it costs no extra call" is a
performance claim about an implementation, and the chapter says plainly that
nothing in it is measured.

**It does not test "a null in that column counts as expired."** That belongs with
the window and the drop, which is `ex/p1/27-pull-then-update/`'s and the
concurrency directory's territory.

**It cannot check that the view's defaults match the table's over time.** A
schema change that alters a table default and not the view's recreates phase 1's
trap on a built feature, and catching that needs a comparison of the two
catalogues as a standing check - which is the useful thing to steal from this
directory and is not in it.

## Source

Chapter 1.27, *Infinite DML: writing rows this node does not hold* - §One name
the application writes; §The copies: one parent, children that come and go;
§What is being added, and what is deliberately not; §Thirteen revisions of not
doing it, for the alternatives phase 2's native-table check guards against;
§Where the argument fails. Chapter 1.14 for the ordinary cluster write an owned
row takes. Chapter 1.16 for the lesson the chapter quotes at itself in phase 4.
`ex/p1/27-refusal/` is where phase 5's refusal message is specified. The evidence
tags for every claim the chapter makes are in `p1/27_status.md`.
