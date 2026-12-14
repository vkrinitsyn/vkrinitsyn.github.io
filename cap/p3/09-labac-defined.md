---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "09"
order: 309
title: "LABAC defined"
permalink: /cap/3/09-labac-defined/
---

# 09. LABAC defined

> Chapters 06 to 08 end at a signed-in person. This chapter says what that
> person may reach, in the model the rest of the part enforces: LABAC, leveled
> attribute-based access control, as `signon` defines it. An attribute says
> which rows - a department, a project, a label. A level says how far up - a
> number the person holds and a row carries, compared rather than listed. The
> chapter takes the model apart: the tables it lives in, the subject it decides
> on, the two scales it keeps apart, the evaluator that turns entries into one
> number, the entry that covers every resource of a kind, the same numbers read
> as decisions, and the policy server that may answer for it. The model ships in
> `signon` 1.1.0 behind a feature that is off by default, and its decisions have
> tests of their own in the crate, which no run read for this book executed; a
> public test environment, run by hand, drives it from an identity provider to
> the rows. Where a row is actually filtered is chapters 11 to 14,
> with their own status. Nothing in it is measured. The model adds levels to
> attribute-based control rather than replacing it, and a policy server a site
> already runs may answer for it. The reader should finish able to say, for a
> person and a row, which half of the model admits the row, which half refuses
> it, and why a level is one comparison where an attribute is a list.

## LABAC ships in signon behind a feature; everything outside signon is dated separately

The status comes first, because this chapter describes a model, and a model is
the part of an access-control system easiest to mistake for its enforcement.

- **Shipped.** `signon` 1.1.0, dated 2026-11-22, carries LABAC behind a feature
  that is off by default: the mapping rules, the subject and its version,
  resources with access-control entries, the evaluator, actions as levels, named
  levels, the entry for every resource of a kind, the approval scale, the token
  page that also mints a token for a lower level, and, behind a further feature,
  the answer of an OPA policy server. The release notes record 197 tests passing
  with every feature.
- **Tests in the crate, not in a run read.** The evaluator, the two scales,
  named levels, the level asked, the entry on every resource and the OPA
  answer each have a test of their own in the crate. The nightly's run of the
  crate's unit tests builds its default features, so none of these is
  compiled there, and no other run of them was read; some also need a scratch
  PostgreSQL and return early without one. The claims they cover stay
  **shipped**. What is **tested** is the other end: the policies Schema Guard
  generates from a level, whose tests the same nightly run executed.
- **Shipped in 1.2.0.** `signon` 1.2.0 is published on crates.io (2026-11-29).
  It adds the table of groups that encrypt columns and a second named level for
  encryption. In this book's terms both are **shipped**.
- **Elsewhere, dated elsewhere.** The model decides; it filters nothing. A row
  is filtered by `ytproxy`'s rewrite or by row-level security policies that
  Schema Guard installs, and a table says which of its columns carries a level
  in its schema. Those halves are chapters 11 to 14, each with its own release
  and its own evidence.

A public test environment in `yt-cluster-lite/tests` drives the whole path, from
groups at an identity provider through `signon`'s rules to the rows a person
reads through `ytproxy`. It is run by hand and no run of it is recorded, so
what its checks show is **asserted**. Section 13 uses its fixture to make the
model concrete; chapter 19 owns the claim that the path is verified.

## Seven tables are the whole model

The model is easiest to read from its schema, because the schema has no room for
prose. `signon`'s migration applies the LABAC tables after the account tables of
chapter 06, and only in a build with the feature. Each table's own description
says what a row is.

| table | a row is |
|---|---|
| the mapping rules | a rule, applied in order at each sign-in and each SCIM change: a claim from an identity provider, matched by name, prefix, regular expression or id, gives an ABAC group, a label with its level, a ceiling, a PostgreSQL role and a named level |
| per-person levels | a level set for one person by name; it stands over what the rules give |
| subjects | what LABAC knows of an account - its groups, labels, roles, ceiling and levels - and a version any change of access moves |
| resources | a resource: its kind, its id, its parent, its labels and a private flag |
| access-control entries | an ABAC group - or every subject, or one person in the group - has a level on a resource, with an optional label condition and a flag that shares it down to the resource's children |
| the action map | the level an action needs on a resource of a kind, where the kind sets its own |
| groups that encrypt columns | a group whose members `ytproxy` encrypts and decrypts columns for, each column named with the store secret that keys it, never a key |

Six of the seven are in 1.1.0. The seventh is 1.2.0's and chapter 13's, and is
**shipped** in that release.

Two things are missing from the list on purpose. There is no table of rows and
no table of row levels: a row's level is a column of the row's own table, and
which column is the schema's to say, chapter 12's. And there is no table of
permissions per person per row. Everything a person may reach is derived, at the
moment of the question, from these seven. **Shipped**.

## An attribute says which rows; a level says how far up

LABAC is two kinds of access, ANDed.

- **The attribute half.** An entry gives an ABAC group a level on a resource - a
  department, a project, a schema - and the statement's action needs a level. A
  row is reached when the resource it belongs to is one the person's groups
  reach for that action. This is the part a reader who knows ABAC will
  recognise: attributes of the person, attributes of the resource, and a rule
  over both.
- **The level half.** A person holds a named level, a number. A row of a table
  that declares that level carries one. The row is reached when its level is the
  same as or lower than the person's, whatever its department.

The design states the purpose of the second half: a person cleared for a level
reaches every row at or below it without being listed for those rows, and the
access is decided by comparing a number, not by enumerating the groups or
departments that hold them. Both halves apply to every statement that touches a
table declaring both, in the proxy's rewrite and in the database's policies
alike, and either half may refuse. A table may also declare a level alone, with
no department at all.

The vocabulary is older than this system. Readers of multilevel security will
see in the level half the read rule of Bell-LaPadula, a subject reads at or
below its own level; NIST SP 800-162 is the usual reference for ABAC itself.
Neither is cited by any `signon` source, and this book did not read them for
this chapter; they are named as background, and the resemblance is the book's,
**derived**. LABAC is not presented anywhere as an implementation of either.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-levels-in-the-policies/`.*

<figure>
<img src="/cap/img/p3-09-which-and-how-far.svg" alt="the same rows drawn three times, by department across and by level up - the attribute half marking a whole department's column, the level half marking every row at or below the person's level, and the two ANDed into what the person reads">
<figcaption><b>Figure 3.09.1.</b>
One person in sales at level 2: the attribute half admits the whole sales
column, the level half every row at level 2 or below in any department, and
the person reads only where both admit the row.
</figcaption>
</figure>

## The subject is what LABAC knows of a person

Every decision in the model is made on a subject, never on an account. The
subject is what the mapping rules made of a person at the last sign-in, stored
as one row per account.

- **Groups.** The ABAC groups the rules gave: a department, a team, the
  reviewers.
- **Labels.** Key and value pairs such as a department, each carrying a level of
  its own.
- **PostgreSQL roles**, in the order of the rules that gave them. Which one a
  session runs as is chapter 11's.
- **Named levels.** The person's level of each name, and beside them what the
  rules alone gave, so that a per-person level can be removed and the rules'
  answer restored.
- **A ceiling**, optional.
- **A version**, moved by every change of access and by nothing else.

The detail most readers miss is the label's level. An entry may carry a label
condition, and when an entry is matched through a label, the label caps it: an
entry that gives 5, matched through a label the person holds at level 3, gives
3. A label at level 0 caps nothing. So the same department label can make one
person a reader of a department's resources and another an editor of them,
without a second group.

How the rules produce the subject, and how its version travels in a token, are
chapter 10's. A program's subject is built from its service account row, as
chapter 07 said, with version 1 always. **Shipped**, the label cap included;
the crate's test of the cap was not in any run read.

*Example: `ex/p3/09-the-crates-labac-tests/`.*

## The action scale is cumulative; the ceiling caps it and no named level

An action is a number on one scale, lowest first.

| level | action |
|---|---|
| 1 | select |
| 2 | insert |
| 3 | update |
| 4 | soft delete - an UPDATE that sets the table's soft-delete column |
| 5 | delete |
| 6 | DDL |

A level does its action and every action below it: an entry of 3 lets its group
select, insert and update, and not delete. The action map may give a kind of
resource its own levels for an action, and an action with no level anywhere is
refused rather than defaulted.

The ceiling is a cap on this scale. A rule may give one, the lowest ceiling
among a person's matched rules is the subject's, and whatever level the entries
give on a resource is cut down to it. A person who is an administrator of a
schema by an entry and has a ceiling of 4 from a rule is, on that schema, a
level 4.

The ceiling caps no named level. The rules' own description says so - it caps
what the entries give, never a named level, which is another scale - and a
test in the crate states it: a rule that gives a ceiling of 1 leaves a named
level of 5 at 5. So
the model keeps two scales, and only one of them has a ceiling.

- **The action scale** is what a person may do to a resource, and comes from
  entries.
- **A named level** is how high a row the person may see, and comes from rules
  and from a per-person row.

A person can be allowed to update a department and see only its lower rows, or
to see every row of a department and change none of them, and the two settings
never interfere. **Shipped**, the scale and the ceiling with tests in the crate
that no run read executed.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-the-crates-labac-tests/`.*

<figure>
<img src="/cap/img/p3-09-two-scales.svg" alt="the action scale from select at 1 to DDL at 6, an entry of 6 cut to 4 by a ceiling, beside a named level that the same ceiling leaves alone, with the approval actions from view to override read on the same six numbers">
<figcaption><b>Figure 3.09.2.</b>
Two scales and one ceiling: the ceiling cuts what entries give on the action
scale - an administrator's 6 becomes 4 - and leaves a named level where the
rules put it. The approval actions read the same six numbers, cumulative and
capped the same way.
</figcaption>
</figure>

## Named levels: the security access level, and any other name a table declares

A named level has a name and a number. The name a table's declaration gets when
it names none is the security access level: a clearance. Any other name works
the same way: a review level, an audit level, whatever a table declares. A name
is letters, digits and underscores.

A person's level of a name comes from three places, in this order of precedence.

1. **A per-person row**, if there is one, stands over everything the rules give,
   lower or higher. Setting or removing it takes effect at once: the subject's
   version moves.
2. **The rules.** A rule gives a named level, as a number or as a capture of the
   claim it matched - a clearance claim of `L5` read by a pattern gives level 5.
   When several matched rules name the same level, the highest counts. A value
   that is not a number of 0 or more gives nothing, and the rule says so in the
   log.
3. **Nothing.** No rule and no row is level 0.

Level 0 is a denial, and the consequence is the one a deployment must plan for:
a person with no level of a name reaches no row of a table that declares that
level. A row whose level is empty counts as 0, so it is reached by anyone with a
level of 1 or more. A table that declares a level therefore shuts out everyone
who was never given one, and a row nobody labelled is the lowest row.

The name is reusable, and the encryption level of chapter 13 is the proof: a
second named level, set by the same rules and the same per-person rows, read by
`ytproxy` to decide who may decrypt. It is **shipped** in 1.2.0.
Named levels themselves are **shipped** in 1.1.0; their tests in the crate were
not in any run read. A row's empty level read as 0, and the person's level of
at least 1, are **tested** in the policies Schema Guard generates.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-the-crates-labac-tests/`,
`ex/p3/09-levels-in-the-policies/`.*

## A level asked for is never above your own

A person need not work at their full level. `signon`'s token page mints a token
for a level asked, per name, and that level is the token's top. A session
through `ytproxy` may lower it again for its own statements. Neither may go
above the person's own level of that name: asking above it is refused, and a
name the person holds no level of counts as 0, so asking for any level of it
above 0 is refused too.

This is least privilege inside the model. An analyst cleared for level 4 who
runs a report meant for level 2 readers can run it at level 2, and see what
those readers see; nothing about the person's account changes to do it. Where
the level asked is carried - the token, the session, and why it never lives in
what a person's sessions share - is chapter 10's.

The rule is **shipped**. The crate has tests of it for the token page, for a
level above the person's own and for a name the person does not hold, and none
of them was in a run read.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-the-crates-labac-tests/`.*

## The evaluator takes the highest matching entry, then caps it

The decision is one function: a subject's level on one resource of one kind. It
reads in a fixed order.

1. **The candidates.** Entries on every resource of the kind, section 9's;
   entries on the resource itself; and entries on its parents, walking up, of
   which only those marked shared count. A private resource stops the walk: it
   takes its own entries and nothing shared down to it. The walk is bounded, so
   a loop in the parent data ends.
2. **Which entries match.** An entry matches when the subject is in its group,
   or the entry is for every subject. An entry for one person matches only that
   person, and only while the person is still in the entry's group. A label
   condition either names a key - the resource's label of that key must be one
   the subject holds - or a key and a value the subject must hold. A label entry
   shared down from a parent is judged by the child's label, not the parent's.
3. **The highest wins**, after each entry's label cap.
4. **0 denies.**
5. **The ceiling** cuts what is left.

The answer carries its reason: which entry gave the level, on which resource,
through which label, and whether the ceiling cut it. An action is then allowed
when the level is above 0 and at least the action's. Two further answers are
built on the same function: the ids of a kind a subject may act on, and a SQL
condition over those ids for `ytproxy`. Section 10 has why the first of those
matters, and chapter 18 has the reason as an audit record.

The crate's test of the evaluator walks one small tree: an entry capped by the
person's label, a private table that a shared parent entry does not reach, a
literal label condition, an entry that is not shared and so stops at its own
resource, the ceiling, a loop of parents, and a resource that does not exist.
**Shipped**; that test was not in any run read.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-the-crates-labac-tests/`.*

<figure>
<img src="/cap/img/p3-09-evaluator.svg" alt="the evaluator's five steps - the candidates, which match, the highest after each label cap, 0 denies, the ceiling - ending in one number and its reason, with two worked cases and the three answers built on the number">
<figcaption><b>Figure 3.09.3.</b>
The evaluator reads in a fixed order and ends in one number and its reason:
an entry of 5 matched through a label held at 3 gives 3, an administrator's 6
under a ceiling of 4 gives 4. Whether an action is allowed, the ids a subject
may act on and the SQL condition over them are all built on that number.
</figcaption>
</figure>

## An entry on `*` crosses every department, and the level still holds

An entry whose resource is `*` is for every resource of its kind. It gives its
group, or its one person, the entry's level on each of them, including private
resources and including ids the resources table has never listed. No resource
may have the id `*`; writing one is refused, and so is a parent of `*`.

One kind of entry gives nothing there: an entry whose label condition reads the
resource's own label is an answer about one resource at a time, and when the
question is about every resource of a kind, there is no resource to read. A
literal label condition still works.

The point is what enforcement does with it. When a subject has the action on
every resource of a kind, `ytproxy`'s rewrite and the row-level policies leave
the department condition out for that action and compare the levels only. The
documentation's own example is a reviewer of every department, below the top
secret rows: one entry on `*` at level 1 lets the reviewers select in every
department, and the security access level still keeps them out of the rows above
their clearance. The attribute half steps aside and the level half stays.

The entry on `*` is **shipped** in 1.1.0. The crate's test of it - the private
resource reached, an entry on one resource that is no entry on all, the
ceiling capping it, and the label condition that gives nothing - was not in
any run read. How the condition is dropped is chapters 11 and 12's.

*Examples: `ex/p3/09-effective-level/`, `ex/p3/09-the-crates-labac-tests/`.*

## What a level buys over plain ABAC: one comparison instead of a list of ids

The payoff is in the shape of the condition each half adds to a statement.

- **The attribute half is a list.** The ids of a kind a subject may act on are
  worked out by walking the resources `signon` holds and asking the evaluator
  about each. The condition is a row's resource column against that list. An
  entry on an id the resources table does not hold reaches nothing, because the
  list is built from the resources there are. The list grows with every
  department a person may reach, and it must be recomputed when an entry, a
  resource or the subject changes.
- **The level half is a comparison.** The condition is that the person's level
  is at least 1 and the row's level, an empty one read as 0, is at most the
  person's. There is no list. It needs no row to be registered anywhere, covers
  rows nobody has seen yet, and reads the same for a person at any level.

The generated policies show both side by side, in Schema Guard's tests: a table
with a department and a level gets, for each action, the department condition
and the level comparison joined by AND; a table of a level alone gets the
comparison and no department condition at all. When the level lives in another
table, the comparison sits inside the existence check of the join that reaches
it. That is chapter 12's detail. The policies' text is **tested**: the
nightly's run of Schema Guard's unit tests executed those tests.

What this buys over plain ABAC is not expressive power. An ABAC policy can
compare an ordered attribute, and a clearance is one. What the level half fixes
is where the order lives: in one number per person and one column per row,
compared the same way by every enforcement point, instead of in the list of
groups a policy author has to keep. The argument is about shape. Nothing in the
sources times it, which section 14 says again.

*Examples: `ex/p3/09-levels-in-the-policies/`, `ex/p3/09-effective-level/`.*

<figure>
<img src="/cap/img/p3-09-list-or-comparison.svg" alt="the two conditions a table with a department and a level gets - the row's department in a list of ids the evaluator works out, unless the subject acts on every department, AND the person's level at least 1 with the row's level at most it - and the entry on the star stepping the first aside while the second stays">
<figcaption><b>Figure 3.09.4.</b>
The attribute half is a list, as long as a person's reach and recomputed when
it changes; the level half is one comparison, the same text at every level.
An entry on `*` makes the first true without its list, and the second still
holds.
</figcaption>
</figure>

## The same six numbers read as what people decide

The model has a second scale on the same numbers, for decisions people make
rather than statements a database runs.

| level | action |
|---|---|
| 1 | view |
| 2 | comment |
| 3 | recommend |
| 4 | approve |
| 5 | veto |
| 6 | override |

The rule is the action scale's: a level gives its action and every one below. To
approve is not yet to veto; a veto blocks an approval and ends the voting, and
an override lifts a veto. A kind may set its own levels for these actions
through the action map, as for the statement scale, and the ceiling caps them as
it caps any action. There is no action that takes an approval back. No name is
on both scales, so one entry can be read either way without ambiguity.

The evaluator answers whether a subject may approve a resource as it answers
whether it may update one. What an approval is of, and what a veto does, is the
caller's. The scale is **shipped** in 1.1.0, with a test in the crate that no
run read executed; the flows that would consume it are chapter 16's subject,
and this chapter claims no consumer of it.

*Example: `ex/p3/09-the-crates-labac-tests/`.*

## OPA answers a named level when clearance lives elsewhere

Some organisations keep clearance in a system of their own. For them the model
takes an answer from an OPA policy server, behind a feature of its own that is
off by default.

- **Levels on resources.** For the kinds it is configured for - all of them when
  none are named - the server is asked with the subject, the kind and the kind's
  resources, and answers a level per resource it names. Its level replaces
  `signon`'s for that resource, higher or lower. A resource it does not name
  keeps `signon`'s level, and the subject's ceiling caps whatever it gives.
- **Named levels.** Configured for named levels, the server answers a person's
  level of those names, and its answer replaces the person's own: a name it
  leaves out is 0.
- **Asked once.** An answer is kept per subject version and kind, and per state
  of the kind's resources, for a time the configuration sets, because the
  policy's data can change without the subject's version moving.
- **No answer grants nothing.** An error, a timeout, an answer with no result or
  one that is not a map grants nothing of that kind and gives no named level.
  The source puts it in one line: no level is given on a guess.

The per-kind answer is in the 1.1.0 release notes and is **shipped**. The
crate's test of it - raised and lowered, asked once per version, the ceiling
over it, a kind it is not set for, and a failure granting nothing - is behind
the policy server's feature too, and was not in any run read. The named-level
answer is in the crate's source and documentation; the release notes do not
name the release that first carries it, so the book tags it **shipped** in the
crate, with no test aimed at it.

*Example: `ex/p3/09-the-crates-labac-tests/`.*

## Six people, four tables: the model as a fixture

The public test environment for this path makes the model concrete. An
open-source identity provider, FerrisKey, holds a tree of groups, and a token
names a group by its path. `signon`'s rules read the paths.

| group path | gives |
|---|---|
| a department | an ABAC group for that department, and the PostgreSQL role the staff work as |
| the reviewers | the reviewers' ABAC group, and the role |
| a clearance of n | the security access level n |
| a review level of n | a second named level, the review level, n |

The entries: the sales and engineering departments have level 4 on their own
department - select, insert, update and soft delete - the HR department 5 on its
own, delete too, and the reviewers 1, select, on `*`.

| person | at the provider | so |
|---|---|---|
| alice | sales, clearance 2, review 1 | sales, security level 2, review 1 |
| bob | engineering, clearance 4, review 2 | engineering, security level 4, review 2 |
| carol | reviewers, clearance 3, review 3 | reads every department, security level 3, review 3 |
| dave | sales and HR, clearance 1 | sales and HR, security level 1, no review level |
| erin | no group | signs in at the provider; no rule maps her, so no token |
| frank | sales | sales, no level |

The test schema has the four shapes a table's declaration can take: a department
and a level of its own; a department and a level each reached through the row's
project, with a review level of the row's own; a department alone; and a level
alone.

Each person shows one clause of this chapter. Carol is section 9: every
department, and still not above level 3. Frank is section 6: a department and no
level, so no row of a table that declares one. Erin is the model refusing to
make a subject at all. Dave is section 5's cumulative scale: delete in HR, soft
delete and below in sales. The checks run every person against every table in
both of `ytproxy`'s modes. The environment is public and run by hand, not in the
nightly, and no run of it is recorded: the fixture is **shipped** in its
committed files, and what each person gets and what the checks show are
**asserted**, read from its README and scripts. What it verifies is chapter
19's, and its path through `ytproxy` is chapter 11's.

*Example: `ex/p3/09-the-fixture/`.*

## A level down to the column: the database's own tree

Every kind so far is one a site chooses - a department, a project, a table a
statement touches. `signon` 1.3.0 adds four kinds the database defines itself:
`pg.database`, `pg.schema`, `pg.table` and `pg.column`. Each id is the dotted
path in lower case - `postgres`, `postgres.public`, `postgres.public.docs`,
`postgres.public.docs.note` - and each parent is the path one step shorter,
unless the resources table names another. An entry on them is an entry like any
other: a group or one person, a level on the action scale, a label condition, a
flag that shares it down. Four rules make the tree a column model rather than
one more kind.

- **Off until an entry reaches the table.** A table is governed when an entry is
  on it, on one of its columns, on every table or every column, or shared down
  from its schema or its database. A table with none keeps the node's grants, as
  it did before the tree existed.
- **A column's level stands over its table's.** A table's level covers each of
  its columns: a column is a part of its table, not a child that needs a shared
  entry. An entry on the column itself, or on every column, may raise it. A
  private column takes only the entries that name it, so an entry on every
  column does not reach it, and whoever has none of its own does not see it.
- **Reaching a column means reaching its row.** To write a column a person has
  to find the row, so any level on a column gives the read of its table's whole
  rows - still only the rows the attribute half and the levels admit. A schema
  or a database asks no level here: connecting stays open, and a schema is
  reached through its tables.
- **A private table stops it.** A table marked private takes its own entries
  alone: a level on one of its columns does not open its rows, and nothing
  shared down from its schema reaches its columns.

Two entries show the shape. Staff hold update on `postgres.public.docs.note`,
so they read the documents of their departments and change one field of them;
`postgres.public.docs.sal` is private with an entry for hr alone, so no one
else's statement may name it. Which statement that is, and what a `SELECT *`
returns, is chapter 11's.

The tree is built in `signon` 1.3.0, and 1.3.0 is not released, so by this
book's tags it is not yet **shipped**. The crate's tests of the tree - which
tables are governed, a column over its table, the read a column gives, a
private table and a private column, the entry on every column, a name with a
dot in it - passed with every feature in a run on the machine this book was
written on, 211 tests on 2026-12-09; the nightly does not build the feature.
A name with a dot in it is not a name of the tree: its ids would read as
another table's.

## Where the argument fails

**Nothing is measured.** The case for the level half is the shape of the
condition it adds. No source times or sizes the comparison against a list of
ids, so the chapter argues shape and not cost.

**The comparison with ABAC is the book's.** No `signon` source compares LABAC
with ABAC as anyone else defines it, or cites a standard for either half.
Section 3 named NIST SP 800-162 and Bell-LaPadula as background, unread here,
and section 10's argument is **derived**.

**A level is one dimension.** Multilevel security usually pairs a level with
categories, need to know. Here the categories are the attribute half, and the
two halves compose only by AND; the model has no lattice of its own beyond a
number per name.

**The numbering is stated, not argued.** No source says why the statement scale
has six steps, why DDL sits on the same scale as a select, or what an
organisation does with its existing levels when its clearance scheme changes.
The constants are written in every place the model is documented and justified
in none.

**Cumulative by design.** A level gives every action below it, on both scales. A
grant that allows a higher action and not a lower one cannot be written. Chapter
13 takes this up for encryption.

**No public promise.** The project's thirty published pillars name a secret
store and secret management, and none of them mentions LABAC or levels, so the
model is a subsystem without a public sentence attached to it yet.

**The column tree is not released.** `signon` 1.3.0, which carries it, is not
published, and the enforcement in `ytproxy` 0.4 is not either: section 14 is a
model in code and tests, not in a release.

**The check is not in the nightly.** The nightly builds `signon` with its
default features, so the crate's LABAC tests are not compiled there, and no
other run of them was read. The public environment that drives the model end
to end is run by hand, with no recorded run. The one run read that touches the
model is Schema Guard's, of the policies it generates from a level.

## What follows

Chapter 10 takes the mapping rules that make a subject, the version every change
moves, and the token that carries the account, the version and the levels asked.
Chapter 11 takes the three places this model can be enforced, and what
`ytproxy`'s rewrite and row-level security each cost, and the check of each
column a statement names, in both modes. Chapter 12 is how a table
declares a level - which column, through which joins - and the modes Schema
Guard deploys under. Chapter 13 is the encryption level and the groups that
encrypt columns. Chapter 14 is what the proxy may rewrite on the way in and open
on the way out. Chapter 16 takes the approval scale into a flow, and chapter 18
reads the evaluator's reason as an audit record.

## Examples

One is **verified**: Schema Guard's own unit tests of the policies it builds
from a level, as the nightly's run of them logged them, trimmed where marked.
One is **simulated**: a program run on the machine this book was written on,
and its real output. Two are **illustrative**: the crate's LABAC tests and the
public fixture, described with no output, because no run of either was read.
`ex/README.md` defines the classes.

- `ex/p3/09-levels-in-the-policies/` - the policies generated for a table with
  a department and a level, one that reaches both through a join, and one of a
  level alone: the department condition against a list, the level a single
  comparison with an empty level read as 0, the two joined by AND, the join's
  level inside an existence check, and no department condition where none is
  declared. It marks that these tests build the policies' text and that what
  `signon` answers inside them is not in the run.
- `ex/p3/09-effective-level/` - a model with its own names: an evaluator that
  turns entries into one number and prints which entry gave it, through which
  label and whether the ceiling cut it; the action scale; a ceiling that cuts
  the action level and leaves a named level alone; a per-person row over the
  rules; a level asked; the entry on `*`; and rows checked by a list and a
  comparison together. It marks that it models the chapter and does not run
  the crate.
- `ex/p3/09-the-crates-labac-tests/` - `signon`'s LABAC tests, what each
  checks and what each needs: the evaluator's tree, the actions, named levels,
  the level asked and the token page, the entry on `*`, the approval scale and
  the policy server. It marks that the nightly builds the crate without the
  feature they sit behind, which is why the claims they cover stay
  **shipped**.
- `ex/p3/09-the-fixture/` - the public environment's rules, entries and four
  tables, and the six people with what each reaches by the chapter's rules. It
  marks that no run of it is recorded, so what its checks show is
  **asserted**.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests` (PolyForm
  Noncommercial), its README: the fixture's group tree, rules and entries, the
  six people, the four shapes of a table's declaration, and what the checks
  show. Run by hand, not in the nightly.
- `schema_guard/src/security.rs` (MIT) and its policy tests: the department
  condition and the level comparison in the generated policies, a level alone, a
  level through a join.

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: LABAC behind a
feature, actions as levels, named levels, the entry for every resource of a
kind, the approval scale, the token for a lower level, OPA's levels for a kind;
197 tests with every feature) and `signon/release-notes/1.2.0.md` (published
on crates.io 2026-11-29, though the note still says "Not published yet": the
groups that encrypt columns and the encryption level).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
architecture and on LABAC; the crate's LABAC schema, for every table's
description; the crate's LABAC source, for the subject, the label cap, the two
scales and the ceiling, named levels, the level asked, the evaluator and its
reason, the entry for every resource, the list of ids and OPA; the crate's LABAC
tests; `yt-cluster/arch1_22.md` on the signon feature and on levels,
for the purpose of the level half; the nightly's `deps` log of the run
`20261204-050027`, for which of these tests a run executed.

Public, read for one negative: `yt/pillars.md`, which does not mention LABAC.

External, named as background and not read here: NIST SP 800-162 (ABAC) and the
Bell-LaPadula model.

<!-- nav -->
*[&larr; 3.08 SSO: OAuth2, SAML and the broker](08-sso-oauth2-saml-and-the-broker.md) &middot; [up: Part 3](00-part.md) &middot; [3.10 Mapping roles to attributes &rarr;](10-mapping-roles-to-attributes.md)*
<!-- /nav -->
