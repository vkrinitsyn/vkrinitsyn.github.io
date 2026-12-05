# 09-effective-level - entries to one number, two scales, and a row's two checks

**Class: Simulated** - `model.py` in this directory is a self-contained Python
program with no database, no identity provider and no `signon`. It was run on
the authoring machine on 2026-12-04, and the output shown is its real output
from that run. It models the mechanism as the chapter defines it; it does not
exercise the crate, so it is evidence about the argument, not about the
crate's code. Its resources, groups, people and the level name `clearance`
are its own.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.09, *LABAC defined*
**Supports:** the sections *An attribute says which rows; a level says how
far up* - the two halves ANDed on a row; *The action scale is cumulative; the
ceiling caps it and no named level*; *Named levels: the security access
level, and any other name a table declares* - the highest rule, a per-person
row over it, and 0 for nothing; *A level asked for is never above your own*;
*The evaluator takes the highest matching entry, then caps it*; and *An entry
on `*` crosses every department, and the level still holds*.

## What it shows

1. **The evaluator.** One tree of units: an `org` with `north`, `south` and a
   private `payroll` under it. Five entries: staff at 1 on `org`, shared down;
   admins at 6 on `org`, not shared; any subject at 5 on `north` through the
   unit's own label; staff at 2 on `payroll` through the literal label
   `unit=payroll`; auditors at 1 on `*`. Each answer carries its reason: the
   entry, the resource, the label, and whether a label or the ceiling cut it.
   The private unit takes no shared entry, the unshared one stops at its own
   resource, and a unit that does not exist is 0.
2. **The action scale.** A level of 3 selects, inserts and updates, and does
   not soft delete or delete; an action with no level anywhere is refused
   until the kind sets one; a ceiling of 4 keeps an administrator's 6 from DDL.
3. **Two scales, one ceiling.** Matched rules give a named level of 5 - the
   highest, with a negative value and a word giving nothing - and a ceiling
   of 1. On `org`, the ceiling cuts the action level to 1 and leaves the named
   level at 5. A per-person row of 2 stands over the rules; removed, the
   rules' 5 is back; no rule and no row is 0.
4. **A level asked.** With 4 of its own, a person may ask for 2 and not 5; a
   name the person holds none of counts as 0, so asking for 1 of it is
   refused and 0 is taken.
5. **The entry on `*`.** The auditors may select on every unit and not
   update; an entry on one unit is no entry on all; an entry on `*` whose
   condition reads the unit's own label gives nothing for every unit; a
   ceiling of 0 takes it away; a resource named `*` is refused.
6. **A row's two checks.** Four rows, each with a unit and a level, one of
   them empty. For each person: the attribute half, a list of ids built from
   the units there are, or no list at all for the auditor with `*`; and the
   level half, one comparison - the person's level at least 1 and the row's,
   empty read as 0, at most it. Both must pass. The person with no level
   reaches no row, though the list admits all four.

## The run

```
$ python model.py
1. the evaluator: one number per subject and resource, with its why
   ana north    3  entry 3 on north through unit=north (label caps 5 to 3)
   ana south    1  entry 1 on org
   ana payroll  0  no entry matches: 0 denies
   dee payroll  2  entry 4 on payroll through unit=payroll
   ben org      4  entry 2 on org, ceiling 4 cuts 6
   ben north    0  no entry matches: 0 denies
   cy  payroll  1  entry 5 on *
   ana nowhere  0  no entry matches: 0 denies
2. the action scale is cumulative; the kind may set its own
   ana north select      yes  select needs 1, has 3
   ana north update      yes  update needs 3, has 3
   ana north soft_delete no   soft_delete needs 4, has 3
   ana north delete      no   delete needs 5, has 3
   ana north fly         no   fly: no level anywhere, refused
   ana north fly, the kind sets 1: yes
   ben org ddl under ceiling 4: no
3. named levels: another scale, no ceiling
   rules give {'clearance': 5, 'review': 3}, ceiling 1
   on org: action level 1, named clearance 5: the ceiling cut one, not the other
   a per-person row clearance 2: {'clearance': 2, 'review': 3}
   the row removed:        {'clearance': 5, 'review': 3}
   no rule, no row: clearance 0
4. a level asked is never above your own
   ask {'clearance': 2}: token top {'clearance': 2}
   ask {'clearance': 5}: refused: clearance=5 is above your own (4)
   ask {'review': 1}: refused: review=1 is above your own (0)
   ask {'review': 0}: token top {'review': 0}
5. every unit of a kind: the '*' entry
   cy any unit select: True, update: False
   ana any unit select (entry on one unit): False
   '*' entry reading the unit's own label: False
   cy with ceiling 0: False
   a resource named '*': refused (no resource is '*', nor has it as parent)
6. a row: which units (a list) AND how far up (one comparison)
   (who, row, its unit and level; then unit check; level check)
   ana 1 north   1  reads in 3 ids: True; 2 >= 1 and 1 <= 2: True
   ana 2 north   3  no    in 3 ids: True; 2 >= 1 and 3 <= 2: False
   ana 3 south   2  reads in 3 ids: True; 2 >= 1 and 2 <= 2: True
   ana 4 payroll -  no    in 3 ids: False; 2 >= 1 and 0 <= 2: True
   cy  1 north   1  reads every unit: True; 3 >= 1 and 1 <= 3: True
   cy  2 north   3  reads every unit: True; 3 >= 1 and 3 <= 3: True
   cy  3 south   2  reads every unit: True; 3 >= 1 and 2 <= 3: True
   cy  4 payroll -  reads every unit: True; 3 >= 1 and 0 <= 3: True
   dee 1 north   1  no    in 4 ids: True; 0 >= 1 and 1 <= 0: False
   dee 2 north   3  no    in 4 ids: True; 0 >= 1 and 3 <= 0: False
   dee 3 south   2  no    in 4 ids: True; 0 >= 1 and 2 <= 0: False
   dee 4 payroll -  no    in 4 ids: True; 0 >= 1 and 0 <= 0: False
```

The program draws nothing at random; it prints the same on every run.

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **The why.** Every number in section 1 says which entry gave it, on which
  resource, through which label, and what cut it - the reason the chapter's
  evaluator carries.
- **The ceiling cuts one scale.** Section 3's two numbers come from the same
  matched rules: the action level is cut to 1, the named level stays 5.
- **A list against a comparison.** In section 6 the list's length changes
  with the person; the comparison is the same text for everyone, and the
  auditor with `*` has no list at all.

## What it cannot show

- **The crate.** The tree, the entries, the people and the level name are the
  model's own. The crate's tests of the same rules are
  `ex/p3/09-the-crates-labac-tests/`, not in any run read; the policies built
  from a level are `ex/p3/09-levels-in-the-policies/`.
- **Every case.** It has no case of a person's own entry, a label condition
  shared down from a parent, the approval scale or a policy server.
- **Enforcement.** Section 6 decides a row in Python. Where a row is filtered
  is chapters 11 to 14.

## Source

The mechanism is the chapter's, read from `signon`'s LABAC source, which is
internal and is not reproduced.
