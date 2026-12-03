---
published: false
---

# What Parts 2 to 5 come to

*Not book content.* Step 1 for Parts 2 to 5, measured rather than assumed. Each
of the 71 unwritten chapters was outlined on its own, from the sources
[the plan](PLAN.md) §4 names for it, read in the sibling repositories rather
than in the site's abridged copies; then each part was audited for duplication,
for coverage against the author's verbatim outline, and for size. The
per-chapter reasoning is in `pN/CC_outline.md` beside each chapter; what each
part comes to is in `pN/00_outline.md`.

The §3 figure is 500 K characters of prose per part, and it is a **soft
target**: not a floor, not a gate, and not something a part can fail. A part
that comes in under it needs no exception and no ruling. None of the four
projects above it, and the reason is arithmetic rather than effort.

**Part 2 has since been written.** Step 2 finished its seventeen English
chapters on 2026-12-01 at 440 K characters, against the 494 K projected here.
The projections below are kept as the step-1 record they are. They are not a
scorecard.

On 2026-12-02, with its 85 figures placed, its examples written and the `sge`
2.6.0 release folded in, Part 2's seventeen chapter files come to 535 K
characters in English and 564 K in Russian, a ratio of 1.054. These count whole
files - figures, example pointers and source lists included - so they do not
compare with the 440 K of prose above.

## The numbers

| part | chapters | projected | avg | vs the 500 K target | the part's own forecast |
|---|---:|---:|---:|---|---|
| 2 | 19 | 494 K | 26.0 K | -6 K | ~426 K |
| 3 | 19 | 508 K | 26.7 K | +8 K | 425-472 K |
| 4 | 21 | 578 K | 27.5 K | +78 K | 430-480 K |
| 5 | 14 | 349 K | 24.9 K | -151 K | **provisional** - see below |

Two rows have moved since this file was first written.

- **Part 2 gained seven articles.** The author's own Russian series, now source
  material in [`p4old/`](p4old/README.md), raised thirteen of the seventeen
  chapters from 409.5 K to 442 K - **worth +32.5 K, or 7.9%, which closes about
  a third of the 90 K gap and no more.** With the two chapters reserved for the
  rollout questions counted at the part's own post-article mean of 26 K it
  comes to 494 K across 19 chapters: 1.2% short on paper rather than 18%. But
  **15-20 K of that gain is contingent on sge 2.6.0 publishing** - five of
  chapter 09's sections, and material in 11, 14 and 17, rest on code that is
  built and tested but not released.
- **Part 5's verdict is parked.** It will be revised substantially once the
  no-code work finishes, so its 349 K measures a chapter list that is about to
  change. Nothing should be decided from it, and step 2 does not start there
  until that work is done.

Part 1 is the only calibration that exists: **673 K across 30 chapters, 22.4 K
realised** against a plan that said 30-35 K, a ratio of **0.70**. Applied to the
projections above, Parts 2 to 5 land near 1,310 K rather than 1,845 K.

Stated as a chapter count, which is the honest form: at this book's
demonstrated 22.4 K per chapter, 500 K would take about 23 chapters. The four
parts have 21, 19, 17 and 14, and that is what they are.

## Why these chapters are shorter than Part 1's

Of the 71 chapters, 25 report abundant sources and 44 sufficient, so the
material is there - but **almost every one reports that no measurement exists
for the thing the chapter is about.** Part 1 had `cluster-test1/2/3`'s
microsecond accounting, the Jepsen 51 findings and the 100 topology checks, and
its longest chapters are the ones that priced something. Only one chapter in
Part 4 can carry an R3 conditions table. A chapter that describes a contract
and cannot price it is a 22 K chapter, not a 32 K one, and that is the whole gap.

The pass also named **556 gaps** and **377 fragments of the plan's own contracts
that no source read supports**. Those are in the sidecars, chapter by chapter,
so they are decided before writing rather than discovered halfway through.

## The five routes, and what each is worth

The audits agree on these and disagree with padding. In order of how much they
are worth:

1. **Split what overflows, merge what does not fill.** 25 chapters have abundant
   sources and several carry two subjects at 24-27 K; 27 are named as unable to
   fill a chapter. Part 3's audit works it through: four merges and three splits
   leave the same 19 chapters, each on sources that can carry it.
2. **Add the chapters the author's own outline asks for and no row owns** - 61
   uncovered items across the four parts. Part 4 is missing the etcd store as a
   *cache*; Part 3 is missing `ytproxy`, which five chapters assume and no
   chapter introduces; Part 2 is missing security-and-privileges and no-downtime.
3. **Standards background, which §3 already licenses for Parts 3 to 5** and the
   audits name file by file: CRDTs, OT, RFC 6902 and diff3 for 4.16; etcd v3
   MVCC for 4.06; AMQP/JMS/MQTT/Kafka delivery semantics for 4.10; RFC 6749,
   7636, 9207 and the named attacks for Part 3's identity chapters; PostgreSQL
   lock levels, gh-ost and `pt-online-schema-change` for Part 2; RFC 7519 and
   9449 field by field for Part 5. Worth 4-6 K where it applies, and it is what
   lets a chapter argue its refusals instead of only describing them.
4. **Measurements, each a rig session rather than new code**, each turning a
   "no number exists" paragraph into a priced section. The audits name the
   specific runs: the `pipeline/` run with `took_ms`; `hier/87_load.sh` across
   the three engines; a diff/apply/intersection benchmark; a `clickhouse_queue`
   fill to see eviction; `peer_tls` on against off; one DPoP proof priced.
5. **De-duplication, which costs length and buys the book.** 90 section pairs
   across the four parts are the same material under near-identical titles -
   at-least-once delivery is narrated four times, memory-only six times, capture
   as a trigger into an outbox three times. Giving each one owner removes
   repetition the reader would have noticed.

Routes 1 to 4 add; route 5 subtracts. Together the audits expect Part 2 near
435 K of prose plus 95-120 K of step-3 examples, Part 3 past 500 K at 22
chapters, Part 4 near 470-520 K, and Part 5 at 380-430 K at best.

## What needs the author's ruling

- **Part 5: nothing to rule on yet.** Its audit recommends ten to twelve
  chapters at 30-33 K, and that may well be right - but the part is being
  reworked after the no-code work, so a recommendation now would rest on a
  chapter list that is about to change. Re-run its audit when that work
  lands. The one durable finding is the shape of the argument: a 400 K part
  that prices what it can is worth more than a 500 K part that describes
  screens that do not exist.
- **Part 2's volume still depends on step 3 actually running.** The articles
  moved the prose to within 6 K, but the plan says the examples carry that
  part's volume and all 16 `sge` example directories are single-database: the
  cluster examples do not exist yet. And 15-20 K of the article gain is waiting
  on sge 2.6.0 being published, so the part can lose it again without anyone
  writing a word.
- **Ruled, 2026-12-01: the 500 K is a soft target.** The author has said so
  repeatedly. It is not a floor, not a gate, and not something a part can
  fail; §3 now says so. Chapter counts do not have to rise to meet it, no
  part needs a declared exception, and a part that comes in under it is
  finished when its sources are spent.
- **The plan's own rows need correcting first.** The audits found source rows
  pointing at documents that do not carry their subject (Part 4 chapters 05, 06,
  13, 21; Part 2 chapters 07, 09, 13, 16, 17; Part 5 chapters 02, 03, 10 to 14),
  three chapter titles contradicted by the code, and two part annotations
  contradicted by chapters that have not been written yet. Those are listed in
  each `pN/00_outline.md`. Correcting a row before writing to it is what
  happened to 4.01 on 2026-11-30; this is the same move, 20 times.
