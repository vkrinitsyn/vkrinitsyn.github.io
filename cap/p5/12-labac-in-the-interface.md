---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "12"
order: 512
title: "LABAC in the interface"
permalink: /cap/5/12-labac-in-the-interface/
---

# 12. LABAC in the interface

> LABAC - leveled attribute-based access control - gives each person a number
> per resource and each action a number to reach; Part 3 is its subject. An
> interface over it has one rule: it may hide what a person cannot do, and it
> may never be the thing that decides. This chapter shows what `yui` 0.4.1
> decided, which is a group per route and no level at all, and then the level
> checks 0.4.2 ships for the no-code forms: an action by level, a row by a
> predicate, a field hidden or read only below a level, every write checked
> again on the server - and, as an option, a person's rows sent through the
> proxy that rewrites them. Last, it shows the column level of `signon`'s own
> tree, which 0.5.0 reads and which is not yet released. The reader should
> finish able to say where in `yui` each kind of decision is made, what the
> browser is told, and what has to happen before a level reaches a screen.

## What `yui` decides today: a group, per route

`yui` 0.4.1 has no levels, and outside the no-code forms 0.4.2 has none
either. Its access is the five groups of chapter 09 -
Root, Admin, Oper, User, Guest, the middle three with a list of clusters - and
every route asks for the least group it needs, on the cluster it names. That
decides which cluster a person may read and which operations they may run;
it decides nothing about rows or fields, because the shipped pages show
clusters and nodes, not an application's data. **Shipped**; **tested** by S3.

*Example: `ex/p5/12-a-group-per-route/`.*

<figure>
<img src="/cap/img/p5-12-role-matrix.svg" alt="a matrix of six kinds of operation against the five groups Root, Admin, Oper, User and Guest, each cell yes or empty, with the suite that checks each row">
<figcaption><b>Figure 5.12.1.</b>
What `yui` 0.4.1 decides, as a matrix of operations against groups on a
cluster the group lists, each row with the suite that checks it.
</figcaption>
</figure>

`signon`, as built into `yui` 0.4.1, does not include its LABAC part: the
dependency's features are its OAuth providers and mail, not `labac`. So with
`--sso` a person's `signon` roles become a `yui` group by the file's rules,
and their levels are not read. **Shipped**; `Cargo.toml`.

0.4.2 adds it: `labac` is among the dependency's features, and with `--sso`
the form routes build the LABAC caller from the signed-in person's subject
and the access list. Everything that follows is the no-code access module,
`src/nocode/access.rs`: in 0.4.1 in the tree and not compiled, in 0.4.2
**shipped**, and **tested** by S17s - three people signed in through
`signon`'s sessions, each seeing the rows of their department, a field
hidden below level 4, the actions their level reaches - and by S17p, through
the proxy.

## Two kinds of caller

A form's access module knows two callers:

| caller | when | its level on a form's resource |
|---|---|---|
| LABAC | `yui` started with `--sso` | `signon`'s answer for this person on the resource's kind and id: a `table`, `function` or `config` resource named `<db>.<schema>.<name>` or `config.<module>` |
| Role | `yui`'s own sign-in | 5 for a person who may write the cluster (Oper or above), 1 for one who may only read |

The resource kinds are meant to be the ones the cluster's own LABAC
resources use, so a form over a table is governed by the same entry as the
table itself. The source flags that as a thing to check before the module is
applied. **Shipped** in 0.4.2.

## An action is a level to reach

A form offers up to five actions, each with a level the caller must reach:

| action | default level |
|---|---|
| select | 1 |
| insert | 2 |
| update | 3 |
| soft delete | 4 |
| delete | 5 |

A form document can set any of them in its `access` block. A form over a
function offers only select and insert - insert being the call. A form
without a soft-delete column offers no soft delete. A LABAC caller gets the
actions its level reaches; a Role caller who may write gets all of them, and
one who may only read gets select. **In the tree**: `rights`,
`FormDoc::action_level`.

The numbers are one scale with chapter 11's: a level is one number per
person per resource, compared with the number each action requires, and the
approval actions of a flow step use the same 1 to 6.

## A row is a predicate the server adds

A form whose document names a `rows` rule - a column, such as `region` - has
its rows filtered for a LABAC caller by `signon`'s predicate for that action,
of the form `"region" = ANY($n)` with the person's values as one array
parameter, or `FALSE` when they reach none. The predicate is appended to the
`WHERE` of every statement the form's runner builds - the page, the single
row, the save, the delete - so a row the person does not reach is neither
listed nor changed. A Role caller has no row rule. **Shipped** in 0.4.2,
**tested** by S17s: `row_filter`, `src/nocode/runner.rs`.

This is the plan's decision D2: `yui` applies the predicate itself, reading
the database directly, rather than sending the form's SQL through the proxy
that rewrites queries per person. 0.4.2 offers the other route as well:
when the `--sso` file has a `[labac]` section naming a `ytproxy`, a person's
form rows go through it, entered with a labac token `yui` signs for that
person, and the proxy's rewrite decides the rows - a write's department and
level checked as it adds them. S17p runs four people through it - an
operator, two managers of two departments, a boss of every one - and checks
that each sees exactly their department up to their level, that a write
into another department is refused, and that each person's screen shows
the same rows. **Shipped** in 0.4.2, **tested** by S17p; it is recorded as a
video on dbinvent.com/yui. The group-3 suite that would compare the two
routes for the same person, row by row, is not written. **Design**.

## A field is hidden or read only below a level

A field in a form document may carry a `level` and a `below`: a caller whose
level is under it sees the field hidden, or read only, as `below` says
(read only by default). `hidden: true` and `readonly: true` apply to everyone.
An encrypted cell has a `reveal` action: its plain value goes to the browser
only when the caller's level reaches it, and it is decrypted on `yui`'s
server, so the key never does. **Shipped** in 0.4.2 (a field hidden below a
level **tested** by S17s): `rights`, `src/nocode/cells.rs`.

Field levels live in the form document and are checked by `yui`'s server -
the plan's decision D8 - because `signon`'s LABAC up to 1.2 has no
column-level rule. 1.3.0 has one, and the next section is `yui`'s use of it.

## A column the database's tree hides

`signon` 1.3.0 gives a level per column on the database's own tree - Part 3,
chapter 09's section 14 - and `yui` 0.5.0 reads it for a form over a table
that tree governs. For a person signed in through `signon`:

- **A column the person may not read is hidden and never read.** It is left
  out of the page's columns, of the sort and of a single row's read, and a
  key that names it is refused, so the browser gets neither its value nor a
  way to find a row by it.
- **A column the person may read and not update is read only.**
- **The actions follow the columns.** A level on any column gives the read
  of the table's rows, update is offered while some column may be updated,
  a soft delete needs its column's update, and delete the table's own level.
- **An insert writes only what the person may insert.** A request that names
  another column is refused whole, as one naming a hidden field is.

A level set in the form document stands beside it, and the stricter of the
two decides. When the form's rows go through the proxy, the proxy checks the
same columns again on every statement (Part 3, chapter 11), so the form and
the proxy refuse the same column. The column level is built in 0.5.0, which
is not released, so it is not **shipped**. Its unit tests, among 309, passed
in a run on the machine this book was written on on 2026-12-09, and S17p's
case for it passed once on 2026-12-08: a manager reads the rows of their
department without the private column, the column they may only read comes
back read only, a write that names the private column is refused, and the
proxy, asked directly, refuses the column by name and narrows `*` without it.

## The browser hides; the server decides

The rights computed for a caller - the actions, the level, the hidden and
read-only fields - are what the page uses to draw: a button not offered, a
field greyed out or absent. None of it is trusted on the way back. Every
write is checked again on the server: the action allowed, no field written
that is hidden or read only to this caller, the table's cluster settings not
refusing it, and the row filter in the statement's `WHERE`. A request that
names a refused field is refused whole. **Shipped** in 0.4.2:
`refused_fields`,
`runner.rs` (its module doc: "never trusting what the browser sends").

*Example: `ex/p5/12-the-rights-of-a-caller/`.*

Who may edit a form document - save a draft, publish - is decided the same
way: a LABAC caller needs `update` on the resource kind `nocode` at the form's
path; a Role caller needs to be able to write the cluster.

That is the whole contract an interface over LABAC has to honour, and it is
the chapter title's claim in code: the screen is a projection of a decision
the server makes per request.

<figure>
<img src="/cap/img/p5-12-hide-and-decide.svg" alt="two callers feeding the server's rights for a form, the rights going to the browser for drawing, a write coming back and decided again in four checks on the server, with a warn box of what is not yet wired">
<figcaption><b>Figure 5.12.2.</b>
The access module in the tree: the two callers, the rights the server
computes and the browser draws with, and the four checks every write meets
on the way back. A warn box names what kept a level off the screen in 0.4.1;
0.4.2 did it.
</figcaption>
</figure>

## Before a level reached a screen

What stood, in 0.4.1, between the module and a person seeing a
level-filtered form:

1. `signon`'s `labac` feature added to `yui`'s dependency;
2. the no-code module compiled and mounted (chapter 08);
3. the LABAC caller wired: the form routes today build only the Role caller,
   and the step that reads the signed-in person's LABAC subject and the
   cluster's access list is listed as by hand and not done;
4. the suites: S7c for access by role and by level, and the group-3 suite
   against the proxy.

0.4.2 did the first three, and of the fourth wrote S17s and S17p in place
of the group-3 suite; S7c is still a plan. **Shipped**.

## Where the argument fails

**A level only on the forms.** `yui` decides everything outside the no-code
forms by group and cluster; nothing else it shows depends on a level.

**Field rules are `yui`'s, not `signon`'s.** A level on a field lives in a form
document, so another client of the same table - the proxy, a script - does
not see that rule. A column level in `signon` 1.3.0 is seen by both, and it is
not released.

**A column inserted and not updated shows read only.** A column a person may
insert and not update is drawn read only on a new row too, though the
server writes it; the form has one read-only flag for both.

**A row rule needs a column.** A form with no `rows` rule shows a LABAC caller
every row their action level reaches; a table whose rows differ by more than
one column's value needs more than this module offers.

**Tested by one run each.** S17s and S17p ran once, on 2026-12-08; S7c and
the group-3 suite are plans; the module's unit tests run in no workflow.

## What follows

Chapter 13 is the record of what was done under these rules. Part 3 is LABAC
itself: the levels, the subjects and the proxy's enforcement.

## Examples

One is **verified**: suite S3, with the group checks of three other
suites, as the lab run logged them. One is **illustrative**: the access
module's unit-test fixtures, read with no output, as they stood in 0.4.1,
when the module was not compiled; the level checks that run are S17s's and
S17p's. `ex/README.md` defines the
classes.

- `ex/p5/12-a-group-per-route/` - how a user gets a group, and what each of
  the five groups reached and was refused in the run, with the empty list
  that means every cluster. It marks that nothing tested is about rows or
  fields and that no level is read.
- `ex/p5/12-the-rights-of-a-caller/` - the tests' form document with a
  field hidden below level 4 and one read only, the rights the two Role
  callers get, a write refused for naming the read-only field, and the
  form of the row predicate. It marks that no LABAC caller is built by any
  test or route.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `Cargo.toml` - the `signon` dependency and its features.
- `src/ytc/config.rs` - `UserClusterGroup`, `expect`, `may_read`.
- `src/nocode/access.rs` - the module doc, `KIND_*`, `FORM_ACTIONS`,
  `Caller`, `Rights`, `kind_of`, `rights`, `row_filter`, `may_edit_form`,
  `refused_fields`; `src/nocode/model.rs` - `FormDoc::action_level`, `Base`
  (`resource_id`), the field options (`level`, `below`, `hidden`,
  `readonly`); `src/nocode/runner.rs` - the module doc;
  `src/nocode/cells.rs` - the encrypted cell and `reveal`;
  `src/nocode/api.rs` - the module doc (the Role caller; the LABAC caller
  "wired later" in 0.4.1), the `[labac]` proxy client in 0.4.2;
  `src/nocode/access.rs` `with_columns`, `TreeColumns`, `refused_insert` and
  `src/nocode/runner.rs` `key_where` (0.5.0, not released);
  `release-notes/0.5.0.md`.
- `nocode.md` §5 R4, §6.4 D2 and D8; `arch.md` §4.6, §8; `tasks.md` (N1.0,
  N2.6, N2.7).
- `tests/SUITES.md` - S3, S7c, S17, S17s, S17p and the group-3 note;
  `tests/labac_screens_test.rs` (S17s), `tests/labac_proxy_test.rs` (S17p),
  its case `a2_a_column_level_hides_a_column_and_gives_its_rows_read`.

Earlier parts this one refers to: Part 3 for LABAC itself.

External: none.

<!-- nav -->
*[&larr; 5.11 BPMN for approvals and processes](11-bpmn-for-approvals-and-processes.md) &middot; [up: Part 5](00-part.md) &middot; [5.13 Audit in the interface &rarr;](13-audit-in-the-interface.md)*
<!-- /nav -->
