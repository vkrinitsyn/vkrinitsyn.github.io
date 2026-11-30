# 29-table-rule - a stored zero and an unset field are the same bytes, so the source line is the only channel the distinction has

**Class: Illustrative** - `table-rule.sh` needs a cluster. **It was not run for
this book**, because the authoring machine has no cluster and no container
runtime. Its run instructions are intact. **No output is shown in this
directory**, and the reasoning below is marked as reasoning wherever it is not
something the chapter states outright.
**Requires:** `NODES`, `TBL`, `RULE_SQL` - the chapter describes the per-table
call exactly and **names no function** - and `FIELD`, a numeric rule field whose
cluster default is non-zero, since a field defaulting to zero cannot show the
trap. `CFG_ZERO`, `SET_DEF_SQL` and `ALL_RULES_SQL` each unlock one phase.
**Phase 4 changes a cluster default**, which affects every table that never set
that field.

**Chapter:** 1.29, *Operating it with SQL, and proving it*
**Supports:** §The answer surface, and the three questions it answers well - the
second question; §One table, a letter per kind of row, for module A and for the
two modules that are not leader-restricted.

## What it tests

### The finding is inside the chapter's own example

> a timeout of thirty seconds, from the cluster default, **with zero stored**

*Reasoning.* Thirty is in force. Zero is in the row. Both are true at once, and
an operator reading the stored row sees a zero and concludes "no timeout" - the
opposite of the truth.

Chapter 16 says why in general - "a field that is not set in the row is not
'off'" - and the encoding says why specifically: the row is a base64 protocol
buffer, and **in that encoding a scalar zero and an absent field are the same
bytes.** So:

> **the format cannot express "I deliberately set this to zero."**

Three consequences, each a phase:

| | |
|---|---|
| the stored row is not readable as configuration | a zero means "inherited", always, whatever the operator meant |
| the source line is **not a convenience** | it is the only channel through which "this came from a fallback" can be stated, because the bytes cannot carry it |
| a field whose meaningful value **includes zero** cannot be set per table | and whether any such field exists is the one question to ask before trusting a per-table override |

Phase 2's sharpest reading needs `CFG_ZERO`. And if the operator tool **refuses**
to produce one, *reasoning:* that refusal is the finding - it means the gap is
known and guarded at the one place that can guard it, which is the same shape as
chapter 27's flag being refused without its two companions. The script says to
record the refusal's wording.

### The second finding: "no row rewritten anywhere" is cheap to check and expensive to get wrong

> Change `def_sql_timeout_sec` in the catalogue and every table that never set
> `timeout_sec` changes with it, **with no row rewritten anywhere**.

*Reasoning.* Phase 4 digests every `A`-module value, changes the default, confirms
the resolved rules moved, and digests again. **The digests must be identical.**

A build that quietly materialised the new default into four hundred rows would
pass every test about the effective value and fail only this one - and the cost is
not cosmetic: it turns a one-row change into a four-hundred-row replication event,
on a leader-only module, with a per-table rule that travels with its own database.
That is a configuration change capable of taking a cluster down.

### Two ladders, and a test that uses one list will misread the other

*Reasoning.* Chapter 16 gives **four** layers for a table's settings - the table's
own row, the database's override, the catalogue default, the compiled-in default.
`ex/p1/29-effective-value/` has the **five**-layer ladder for cluster knobs. The
ladder experiment belongs there; what is specific here is that **each layer must
be named distinguishably**. A source line saying only "default" cannot separate
the catalogue default from the compiled-in one, and those are operationally
different: one is editable, the other needs a release.

### The strongest cheap assertion is on a table with no rule of its own

*Reasoning.* On such a table **every** field came from a fallback, so every field
should carry a source line - which makes the check a count: fields in the resolved
rule equal source lines, exactly. A field without one is a field whose provenance
the surface cannot state.

### Phase 5 is the question the surface was built for, and one table cannot answer it

The chapter's framing is an operator with four hundred tables asking which will
block on a write. *Reasoning:* that is a question about the whole set, and three
things only a full listing answers - how many tables have a rule of their own
(usually a handful, which means the cluster default decides nearly everything),
whether any resolved field lacks both a source line and a stored value, and how
many distinct source names appear across the set.

And the practical one: **a single table's rule read in isolation says nothing
about whether it is typical.** The chapter claims the per-table question is
answered well and claims no more than that.

### Phase 6: finding nothing here is not the same as the setting being off

*Reasoning.* An operator will look in the table's rule for things that live in
other modules. The letter table is the only place in the book that lists them, and
one line of it is the chapter's own warning:

> **Z and G are not leader-restricted.** The zone map and the shard groups - the
> rules chapters 20 and 21 enforce at three points each - can be written on any
> node, while the commit levels and the roster cannot.

So a question about *placement* is answered in `Z` and `G`, on a module any node
may write - and an operator asking why a table moved should know the write need
not have come from the leader. The chapter repeats this in its closing list
"because it is the one thing in this chapter an operator could be harmed by not
knowing."

## How to run it

```sh
export NODES="host-a host-b host-c" TBL=ruledemo
export RULE_SQL="..." FIELD=timeout_sec
export CFG_ZERO=... SET_DEF_SQL="..." ALL_RULES_SQL="..."
./table-rule.sh
# restore the cluster default afterwards if phase 4 ran
```

## What to look for

**In phase 1, source lines equal to fields** on a table with no rule.

**In phase 2, the resolved value against the stored zero.** That pair is the
finding.

**In phase 4, two identical digests.** Any change means rows were rewritten.

**In phase 3 or 5, how many distinct source names appear.** Two where four are
possible means layers are being collapsed.

## What it cannot settle

**Everything marked *Reasoning* is an inference from the chapter, not an
observation.**

**It cannot read the stored row.** Module `A` holds "the per-table rule of
chapters 16 to 21, **as an encoded value**", and the book shows those as
`CggSAhACGgIQAQ==`. The script prints the encoded value and cannot decode it, so
"zero stored" is read from the resolved call's source line rather than from the
bytes.

**The protobuf claim is an inference.** That a scalar zero and an absent field
share an encoding is a property of the format, not something the chapter states.
If the implementation uses explicit presence - the standard fix - the distinction
*is* carried, and phase 2 would show it. The chapter does not mention either way,
which is why phase 2 reports rather than asserts.

**Without `CFG_ZERO` the central phase is indirect.** Reading the surface's claim
is not the same as writing a zero and watching it vanish.

**Without `SET_DEF_SQL` the digest check does not run**, and it is the cheapest
high-value check here.

**It needs the call supplied from outside.** The chapter describes the per-table
call precisely and names no function.

**It does not test the rule's content against behaviour.** Whether a resolved
timeout of thirty seconds actually times out at thirty seconds is chapter 16's
and chapter 24's territory; this directory tests what the surface *says*.

**Several of this chapter's configuration decisions are planned, not built** - "a
catalogue database separate from the participants, per-database overrides,
discovery modes" - so the database-override layer may not exist to test. The
status table carries the split claim by claim.

## Source

Chapter 1.29, *Operating it with SQL, and proving it* - §The answer surface, and
the three questions it answers well; §One table, a letter per kind of row; §Where
the argument fails, for the planned-versus-built split. Chapter 1.16, *Consistency
as configuration*, for the four-layer resolution, "a field that is not set is not
off", and the no-row-rewritten claim phase 4 checks. Chapters 1.20 and 1.21 for
the Z and G rules phase 6 points at. `ex/p1/29-effective-value/` is the five-layer
ladder; `ex/p1/27-one-name/` phase 4 is the same refuse-where-the-truth-is-visible
pattern that phase 2's missing `CFG_ZERO` would demonstrate. The evidence tags for
every claim the chapter makes are in `p1/29_status.md`.
