# 11-three-places - one condition, enforced by an application, by a policy and by a rewrite

**Class: Simulated** - `model.py` in this directory is a self-contained Python
program with no database, no proxy and no `signon`. It was run on the
authoring machine on 2026-12-04, and the output shown is its real output from
that run. It models the three places as the chapter describes them; it does
not exercise Schema Guard, `ytproxy` or the YT extension, so it is evidence
about the argument, not about their code. Its tables, departments, people,
level name and the functions in its condition text are its own.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the sections *The decision is one Rust function; the three places
differ in who calls it* - one condition from one declaration, placed two ways;
*Place one: the application asks, and nothing in the database changes* - an
answer with its reason, and a call site that forgets to ask; *What the lsr
rewrite cannot see* - a view the statement names, covered or not, and the login
that does not come through the proxy; *What rls cannot do* - a tree refused
under the policies and taken by the rewrite; *A hidden parent denies in both
modes, and both return the same rows*; and *Choosing: the table* - its rows on a
view, a tree, a login another way and a refusal in a transaction.

## What it shows

1. **One declaration, one condition.** Each table declares where its
   department and its tier are. The condition is built once: the department
   among the subject's ids for the action, or the action held on every
   department; the row's tier, an empty one read as 0, no higher than the
   subject's; a path as an `EXISTS` over the joined table. As a policy it is
   attached to the table; as a rewrite it is ANDed with the statement's own
   `WHERE`.
2. **The application asks.** The evaluator answers one question with its
   reason. A call site that asks for every row filters them; one that forgets
   reads every row, and nothing refuses it.
3. **The same rows.** Ana, of the north at tier 2, reads the same crates and
   labels whether the database applies the policies or the proxy rewrites
   her statement. A label of a crate above her tier is hidden in both, though
   labels declare no tier. A reviewer with select on every department is
   asked no department, and the path is still read: the same label stays
   hidden from him.
4. **What each place cannot see.** A view over crates: the policies filter it,
   because they are on the table; the rewrite passes it untouched unless the
   view is covered by an entry of its own. A tree: the policies' mode does
   not deploy it, the rewrite takes it and follows its path once.
5. **A login another way.** Under the policies, a connection entered with
   nothing matches no id and reads no row. Under the rewrite mode there is no
   policy, so a login that does not come through the proxy reads what its
   grants allow.
6. **A refusal inside a transaction.** Under the policies it is the
   database's error and the session goes on; under the rewrite it is the
   proxy's own refusal and the session ends. The model states this rule; it
   has no transaction of its own.

## The run

```
$ python model.py
1. one declaration, one condition, written for both SQL-side places
   crates, select:
     (every('dept','select') OR crates.dept IN ids('dept','select'))
     AND coalesce(tier, 0) <= level('tier')
     as a policy:  ON crates FOR SELECT USING (<it>)
     as a rewrite: FROM crates WHERE (<it>) AND (<the client's WHERE>)
   labels, select:
     EXISTS (SELECT 1 FROM crates p WHERE p.id = labels.crate_id
             AND (every('dept','select') OR p.dept IN ids('dept','select')))
     as a policy:  ON labels FOR SELECT USING (<it>)
     as a rewrite: FROM labels WHERE (<it>) AND (<the client's WHERE>)
   labels: crates' own conditions inside the EXISTS - the database applies
   them to a policy that reads crates; the rewrite writes them in
2. place one: the application asks the evaluator
   ana, select crate 2 (north, tier 3)                    False - tier 3 above 2
   ana, select crate 1 (north, tier 1)                    True - department north
   a call site that asks, reading crates                  [1, 4]
   a call site that forgets to ask                        [1, 2, 3, 4]
3. ana's rows, in both SQL-side places
   crates: policies / rewrite                             [1, 4] / [1, 4]
   labels: policies / rewrite                             [10] / [10]
   label 11, of crate 2 above her tier, hidden in both    True
   rev (select on every department), crates               [1, 3, 4] / [1, 3, 4]
   rev (select on every department), labels               [10, 12] / [10, 12]
   rev: no department asked; label 11 still hidden        True
4. what each place cannot see
   a view over crates - policies                          [1, 4]
   a view over crates - rewrite, the view not covered     [1, 2, 3, 4]
   a view over crates - rewrite, the view covered         [1, 4]
   a tree (bins) - policies                               not deployed under this mode
   a tree (bins) - rewrite                                [20]
5. a login that does not come through the enforcing place
   policies: connected, nothing entered                   []
   rewrite mode: no policy, the login's grants decide     [1, 2, 3, 4]
6. a statement refused inside an open transaction, then one more
   policies: refused by the database; the next one        [1, 4]
   rewrite: refused by the proxy; the next one            no session
```

The program draws nothing at random; it prints the same on every run.

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **Agreement is built, not checked.** Sections 1 and 3: both SQL-side places
  read one condition from one declaration, so they cannot disagree on a row
  except where the place itself differs.
- **Each place's blind spot is the other's strength.** Section 4: the view the
  rewrite cannot see is filtered by a policy; the tree the policies cannot
  take is followed by the rewrite.
- **A property, not a defect.** Section 5 is where each place is: on the
  table, or in front of it.

## What it cannot show

- **The products.** The condition text, the names and the rows are the
  model's own. The policies' text Schema Guard writes is
  `ex/p3/11-the-policies-text/`, the proxy's rewrite
  `ex/p3/11-the-proxys-rewrite/`, both in a run read.
- **What it leaves out.** No session lock, no role per transaction, no
  levels asked, no insert or update checks, no soft delete, no refresh of
  the ids, no grants beyond "allowed".
- **A measurement.** Nothing here is timed; the chapter has no cost to give.

## Source

The mechanism is the chapter's, read from `schema_guard/README.md` section Row
access and `ytproxy/README.md` section Rewriting the SQL (MIT).
