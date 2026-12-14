---
layout: default
title: "Solving CAP - the plan"
permalink: /cap/plan/
---

# Solving CAP - the book plan

Working document. Not part of the book. Status: step 1 of 4 (plan and annotation).

- **Step 1 (this document + `README.md`)** - plan and annotation.
- **Step 2** - the prose, ~500 KB per part, chapter by chapter.
- **Step 3** - examples, each one runnable or marked as illustrative.
- **Step 4** - illustrations, SVG, light and dark.

---

## 1. What the book is

**Title:** Solving CAP
**Subtitle:** Consistency, availability and partition tolerance as per-table configuration - and what it costs
**Author:** Vladimir Krinitsyn
**Seed:** [`cap.md`](../cap.md) - the article this book grows out of, ~15 KB, whose argument becomes Part 1's spine.

The book is an account of one working system - YT Cluster, vanilla PostgreSQL
plus an extension and a server process - and of the four years of engineering
that turned a 2021 roadmap into a shipped product. It is not a textbook on
distributed systems and not a product brochure. Its claim is narrow and
defensible:

> The CAP theorem is a theorem and nothing here breaks it. What is wrong is the
> habit of resolving it **once, for a whole cluster, at design time**. Move the
> choice to the table, let it be rewritten while the table is being written to,
> and the trade-off becomes a data-classification problem instead of a
> procurement one. Then measure what each choice costs, and publish both numbers.

Everything else in five parts follows from that sentence: the cluster core
(Part 1), the schema discipline without which a multi-writer cluster cannot be
changed (Part 2), the security model that becomes necessary once application
logic lives in the database (Part 3), the platform that grows around the core
once the database can hold that logic (Part 4), and the operator's surface
(Part 5).

### Why this book can be written at all

Most distributed-database writing is either academic (correct, unfalsifiable in
practice) or vendor-produced (specific, unverifiable). This one has an unusual
asset: a public test estate and a habit of publishing defects.

| Evidence | What it is | Where |
|---|---|---|
| Jepsen, 51 findings | 24 severe, 21 warning, 6 low; every one fixed and retested; none critical from the first run | `yt-cluster-lite/tests/jepsen/findings.md`, public |
| 100 live checks, 11 scenario tests | setup, flat replication, AZ placement, tiering, sharding, write-AZ restriction, reshape, reconciliation, alerting, quiescent healing, partition predicates, live PG18 migration | `yt-cluster-lite/tests/topology/`, *Where Rows Live* |
| 231 unit tests (173 + 58) | and the honest note that **none of them caught the nine topology defects** | *Where Rows Live*, Part 10 |
| Three replication-cost tests | stage-by-stage microsecond accounting, with the four fixes each run produced | `yt-cluster-lite/tests/cluster-test1/2/3.md` |
| RMC | resilience and membership under change, three linked clusters | `yt-cluster-lite/tests/rmc/results.md` |
| Nightly end-to-end | public badge and `results.yaml` | `yt-cluster-lite/tests/nightly/` |

A book that cites its own bug list is worth more than one that does not, and
the house style of *Where Rows Live* - defect first, mechanism second - is the
style this book inherits.

### Audience

Primary: senior backend engineers, platform engineers, DBAs and architects who
run PostgreSQL on their own hardware and have been told their only route to
scale is a rewrite or a cloud contract. Secondary: anyone evaluating
CockroachDB, YugabyteDB, Citus, Patroni or Spanner who wants the cost model
rather than the pitch. Assumed: fluent SQL, comfortable with PostgreSQL
operations, a working idea of replication and two-phase commit. Not assumed:
Rust, consensus theory, or any prior exposure to this product.

---

## 2. Editorial rules

These are binding on every chapter. They exist because the material makes it
very easy to write something untrue.

**R1 - Names.** The product is **YT Cluster**. It was renamed from **YaXAHA**
("Yet Another XA HA": XA for X/Open's distributed two-phase commit, HA for high
availability) in **October 2026**; the package `yaxaha` became `yt-cluster`, the
tool `yxctl` became `ytctl`, and the public repository `DBinvent/yaxaha` became
[`DBinvent/yt-cluster-lite`](https://github.com/DBinvent/yt-cluster-lite/tree/main/tests). The
rename is explained once, in Part 1, and the old name is never used afterwards
except in that paragraph. Components: `ytserv` (the Rust daemon on every node),
`ytpgc` (the PostgreSQL extension, C), `ytctl` (install and operate, console UI),
`ytproxy`, `yui`/`ytcluster_ui` (web UI), `sge` (Schema Guard Enterprise),
`rppd` (server functions), `etcds` (the KV, stream and queue server), `signon`
(identity), `yt-lite` (the open-source leaf node).

**R2 - Status, on every claim.** The source material mixes shipped behaviour
with design documents that say, in their own first lines, "design only, nothing
implemented yet", and with sections headed "Not built", "Gaps" and "Open". The
book carries one of four tags wherever the distinction could mislead:

- **Shipped** - in a release, running in the nightly.
- **Tested** - shipped *and* covered by a named public check.
- **Design** - specified, decided, not yet built. Said so in the sentence, not in a footnote.
- **Not built** - considered and deferred, with the reason.

A chapter may describe a design. A chapter may never let a reader finish it
believing a design is a feature.

The tags are carried **in the sentence** wherever the distinction could mislead
a reader, and collected per chapter in `pN/NN_status.md`. That file is not book
content: it is how the book was built, not something the book says, so it sits
beside the chapter, carries `published: false`, and is linked from nowhere. A
reader meets the evidence in the prose or not at all.

**R3 - Numbers carry their conditions.** No throughput, latency or ratio appears
without: the baseline it is measured against, node count, concurrency, the
network RTT, the per-table configuration, the rig's capacity index, and the test
document it comes from.

The capacity index is part of the conditions because the lab is old hardware and
an absolute throughput figure read without it says more about the year the CPU
shipped than about the design. Every throughput figure is therefore printed
twice: raw, and **in tps per TFLOP of one node**, where the capacity index is
`sockets x cores x GHz x DP FLOPs per cycle` - the same quantity
`bench/tps_calc.py` computes and records as `peak_tflops`, whose own rule is
"report `normalize` beside raw TPS". The rig is an Intel Core i5-4670, 4 cores
at 3.40 GHz with AVX2 and two FMA units: 217.6 GFLOPS, `peak_tflops = 0.2176`.
It is a 2013 desktop part because it is the machine this work began on about a
decade ago, and the baseline deliberately does not move: there will always be
newer hardware, and a reference that follows it measures the hardware rather
than the design. The unit is TFLOP rather than GFLOP because that is
the one the project's own calibration file and its fitted constant
`A = 13,389 tps/TFLOP` are written in, so a figure in this book and a figure in
the benchmark output can be set side by side without converting anything.

Four limits go with the column wherever it appears, and Part 1 chapter 01 states
them in full: it is a capacity index and not a claim that the workload is
floating-point bound; it does not normalise away the 0.75 ms network round trip
or the WAL fsync, neither of which gets faster with the CPU; the denominator is
one node, so a three-node row and a single-node row divided by it are both
per-box figures and the node count travels with each; and for the three-node
cluster rounds the denominator rests on the stated assumption that node1 is the
box the single-node anchors were measured on, because those reports record OS,
glibc, PostgreSQL version, NIC and RTT but not the CPU. That assumption is
flagged at every use and is one `tps_calc.py cpu` run from being settled.

The index aligns the processor alone. The test environment's network is not
aligned by it and is not itself a good configuration - 1 Gb/s, 0.75 ms RTT, four
to eight times a healthy gigabit LAN - so a normalised figure travels between
machine classes and not between networks. Where a figure is network-bound,
claim 16's round-trip accounting is cited beside it rather than the capacity
index alone.

The headline pair is the standing example of why this rule exists:

| Configuration | Result | Conditions |
|---|---|---|
| `nodes=0, wal=half, sc=0` (strong on write, eventual on read) | **2.577 ms / 388.0 tps = 1.7x faster, 171%** | leader pinned **local** to the write origin, write-only, c=1, 3 nodes, RTT 0.75 ms |
| same, 80/20 read/write mix | **1509.3 tps vs 932.7 = 1.6x, 162%** | as above |
| `nodes=half, wal=half, sc=0` (synchronous cross-node 2PC) | **18.257 ms / 54.8 tps = 4.1x slower, 24%** | as above |
| baseline | **4.410 ms / 226.8 tps** | PostgreSQL built-in sync replication, `synchronous_standby_names = FIRST 2`, `synchronous_commit = on`, both standbys flushing to disk |

All four lines come from `cluster-test3.md`, 2026-09-14. The first two are the
numbers on the website; the third is the number that makes them honest. **The
book never prints the first without the third.** Earlier runs with the leader
*remote* (`cluster-test1.md`) put eventual at 50% and `half` at 18% of the same
baseline - the difference is the checkin round trip, 2500 µs remote against
120-270 µs local, and that difference is a chapter (Part 1, ch. 8), not an
embarrassment.

Also binding: `wal=half` was measured **inert** in that run (`push_wal_save`
fired zero times; the `wal` field of `CfgTabl` unwired, "not fixed - noted").
Where the book quotes a configuration, it says which fields were actually in
effect.

**R4 - Disclosure boundary.** The repositories under `M:\vk-home\git` are not
uniformly public, and this book will be published on a public site.

| Source | Treatment |
|---|---|
| `yt-cluster-lite/tests/**` (PolyForm Noncommercial), `sge` (MIT), `rppd`, `etcd`, `marg`, `shim`, `diff-doc-rs`, `yt-cluster-lite` (MIT) | public; quote freely with attribution |
| `yt-cluster/**`, `signon`, `ytcluster_ui` design docs | **internal**; use for understanding, describe shipped behaviour, do not reproduce decision logs, owner names, dated internal deliberations or TODO lists verbatim |
| `yt-cluster/secrets.md` §Findings, `yt-cluster-lite/tests/security/trivy-*.md`, any `problems.md` | **mechanisms only.** The security chapters explain how protection works. They do not publish an unpatched weakness, a scanner finding, or an attack path. Jepsen findings are an exception: already public, already fixed, and published by the project itself. |
| `signon/priv.key` and any key, certificate or credential in the tree | never read into the book, never quoted, never referenced by content |

One item needs the author's confirmation before Part 3 is written: whether the
LABAC and secrets chapters may name internal module and column identifiers
(`labac_groups`, `*_secret`, module letters) or should stay at the level of
mechanism. The plan assumes **mechanism plus public identifiers only**.

**R5 - Voice.** Engineer to engineer. Declarative sentences. No superlatives, no
"blazing", no "simply". A defect is described as a defect, in the words of what
it looked like from outside before it was explained. Competitors are described
from their own public documentation or not at all; no benchmark against a
competitor appears unless it was run here and is reproducible.

**R6 - Typography.** Plain ASCII hyphen with spaces (` - `) for a parenthetical
break, matching the site and the repository docs; no em dashes. Backticks for
every identifier, path, SQL keyword in running prose, config key and command.
Tables for anything with more than three parallel facts.

**R7 - One source of truth per fact.** The configuration reference is
`combined-config.md`; the error codes are `docs.dbinvent.com/errors?p=yt`; the
test inventory is `yt-cluster-lite/tests/README.md`. Chapters cite, they do not
restate - except in Appendix B, which is the restatement.

**R8 - Two editions, one book.** The book exists in English (`cap/`) and in
Russian (`cap/ru/`), and neither is a byproduct of the other. Both are written,
not translated: the Russian edition uses Russian technical register throughout
and is allowed to phrase an argument the way it is actually argued in Russian,
so the two texts are equivalent in content and claim rather than aligned
sentence by sentence. The constraints that follow:

- **Chapter file names are shared.** `ru/p1/01-the-theorem-and-the-trap.md` is
  the counterpart of `p1/01-the-theorem-and-the-trap.md`. The trees stay
  diffable, and `build.sh --check` reports a chapter that exists in one
  language only. Slugs stay in English even in the Russian tree, and the reader
  does see them, in the URL: `/cap/ru/1/01-the-theorem-and-the-trap/`. That is
  accepted deliberately - a Cyrillic slug does not survive every renderer, link
  shortener and editor intact, and the two trees stay diffable only while the
  file names match.
- **Identifiers are never translated.** Config fields (`nodes`, `half`,
  `at_least`, `sc`, `wal`), component names (`ytserv`, `ytpgc`, `ytctl`, `sge`),
  SQL, paths, PostgreSQL terms of art (`primary`, `standby`, WAL), product and
  company names, and the titles of cited papers all stay as they are. A Russian
  gloss may follow on first use; the identifier itself does not change.
- **Numbers and conditions are identical.** Same measurements, same baselines,
  same conditions, same status tags. Russian decimal comma (`2,577 мс`), English
  decimal point (`2.577 ms`); the value never differs. If a number is corrected
  in one edition it is corrected in the other in the same commit.
- **Figures are shared, captions are not.** One SVG in `cap/img/` serves both
  editions, so figure text is kept out of the drawing where possible and put in
  the caption. Where a label must sit inside the drawing, the figure gets a
  `-ru` variant rather than bilingual labels.
- **Tables of contents use generated anchors** (`#p1c01`), not heading slugs,
  because a Cyrillic heading does not slugify the same way in every renderer.
- **Status tags are translated as a fixed set, once:** shipped / tested /
  design / not built becomes работает / проверено / проект / не построено. No
  synonyms.
- **Topology vocabulary is a fixed set too:** zone / AZ becomes зона (the field
  stays `az`), **tier becomes ярус**, shard becomes шард, and уровень is
  reserved for the separate `<az>.level` field, which is a different thing from
  `tier` in the same configuration module. «Тир» never appears: it is not a
  Russian word for a tier - it is a shooting range - and its prepositional case
  is «тире», the dash. Where the integer field itself is named it stays `tier`
  in code voice, glossed «ярус (`tier`)» on first use, per the identifier rule
  above.
- **The copula is «это», never «есть» or «суть».** Russian has no present-tense
  copula, so «X есть Y» and the plural «X суть Y» are calques - they read as a
  translation from English or as deliberate archaism, and this book is written
  in Russian, not translated into it. The forms: **«X - это Y»** for a
  definition, **«X - не Y»** for its negation, and a bare dash where «это»
  would double up («Каждое из этого - правило», «причина которого - запрос», and
  after они / обе / оба). The verb stays only where it is doing real work:
  existence («там, где есть наблюдатель»), possession («у каждого узла есть
  часы»), the emphatic identification «и есть» («вот это и есть ловушка»), and
  the fixed «то есть», «как есть», «есть ли». 284 of these were corrected in
  one pass on 2026-11-28, and four more by eye the same day - a heading, an
  appositive («что есть самый дорогой момент» - split into two sentences), the
  identification «это место есть база данных» (the emphatic «и есть»), and «Что
  есть сегодня», where «есть» also reads as the infinitive *to eat* («То, что
  есть сегодня»).

  `--check` flags only the two forms that are never right, «не есть» and
  copular «суть». Bare «есть» cannot be decided mechanically, so it is audited
  instead: **`python build.py --est --ru`** sorts every occurrence into the
  uses that are certainly Russian - a following preposition or punctuation (a
  copula precedes neither), a following numeral, a clause-initial position,
  «у/в/на X есть», «и есть», «то есть», «есть ли», «есть что», «как он есть»,
  «то, что есть» - and prints the remainder, with context, under **TO JUDGE**.
  Those get read by eye. Clause-initial counts «потому что / так как /
  поскольку» as openers too: with no subject between the opener and «есть» the
  word can only be existential. The audit stands at 131 occurrences, 0 to
  judge, through chapter 13; run it after writing a Russian chapter and clear
  it back to 0.

- **A sentence is written once.** The book is also read as one page
  (`book.md`), so a line repeated in two places reads as padding there even
  when each page looks fine alone. Two kinds to watch. **Restatement**: a
  figure caption or an Examples entry must describe its own object, not
  re-deliver the body's claim - only the **Sources** list repeats a
  measurement, because it cites. The evidence table restates every claim by
  design, and that is why it is no longer in the chapter: moved to
  `pN/NN_status.md`, it stops competing with the prose and `cap/dupes.py`
  stops having to see past it. **Formula**: the same
  rhetorical frame reused for different content - «это и есть X» / "this is
  the X", "the single most useful …", "the asymmetry X rests on". Deliberate
  parallelism inside one sentence is not this and is kept.

  `cap/dupes.py` finds both: it reports every word sequence of N or
  more that appears twice in one chapter, with the `##` section each end sits
  in, so a body-to-caption echo is visible beside a body-to-Status one.
  `python dupes.py 11 "p1/0[1-9]*.md" "ru/p1/0[1-9]*.md"` is the pass that
  was run on 2026-11-28: it cleared the Part 1 captions and left 16 + 9
  restatements standing in the evidence tables, which have since moved out of
  the chapters, so the pass now reads prose only. The emphatic «это и есть» went from 16 uses to
  4, and the English opener "This/That is the X" from 7 in chapter 09 to 3.

---

## 3. Shape and size

Five parts. Each part aims at **~500 K of prose** - that is roughly 80,000
words, 300+ printed pages, per part. This is a **soft target**: it describes the
intended shape of a part, not a floor and not a gate. A part that comes in under
it needs no exception, no ruling and no remedial plan. A chapter is the right
length when its sources carry it.
Chapters are the unit of work: **~30-35 K each, ~5,000 words**, which puts
14-18 chapters in most parts. Part 1 runs longer - **30 chapters**, because it
carries the book's argument and its definitions of C, A and P as well as the
cluster's mechanism, and its ten argument chapters are shorter at ~20-25 K (see
§4) - so the book is **100 chapters** in all.

The target is counted in **characters, not bytes**. Cyrillic takes two bytes per
character in UTF-8, so a Russian chapter of exactly the same length reports
roughly 1.8x the byte count of its English counterpart; measured in bytes, the
Russian edition would appear to hit 500 KB with 55% of the content. `build.sh`
prints both numbers for each part, and the character count is the one the target
refers to. `partN.md` is only an index, so the per-part figure is the sum of
the part's chapter files, which is what `build.sh` prints for each part. As a
calibration: Part 1 chapter 01 is 25.6 K characters in English
and 27.1 K in Russian - the ~6% expansion is normal for the language pair and
is the expected ratio for a faithful chapter.

### File layout

```
cap/
  README.md            front page: annotation, how to read it, part index   (step 1)
  PLAN.md              this document                                         (step 1)
  SIZE.md              what Parts 2 to 5 come to, measured                   (step 1)
  VERIFY.md            the queue of evidence tags that are not settled       (step 2)
  part1.md .. part5.md generated index: a list of links to the part's chapters (step 2)
  book.md              generated: the whole book joined, for conversion       (step 2)
  p1/ .. p5/           the chapters, one file each: NN-slug.md               (step 2)
  ex/                  example code and fixtures, by chapter                 (step 3)
  img/                 figures, SVG, one file each - shared by both editions (step 4)
  app/                 appendices: glossary, config reference, bibliography
  build.sh             entry point, documents the CLI, calls build.py
  build.py             pN/*.md -> partN.md and book.md
  ru/                  the Russian edition, mirroring the above (R8)
    README.md          front page in Russian
    part1.md .. part5.md, book.md            generated
    p1/ .. p5/         the chapters, same file names as the English tree
```

`ex/`, `img/`, `app/`, `build.sh` and `build.py` are not duplicated: code,
figures and the build serve both editions. Only prose has a `ru/` counterpart.

`build.sh` builds both editions by default; `--en` or `--ru` restricts it, and
part numbers can be given alongside (`./build.sh --ru 1 4`). It is a wrapper -
the work is in `build.py` beside it, which is why a full build of both editions
takes about ten seconds rather than minutes.

Writing happens in `pN/NN-slug.md`, and everything else is **generated**:

- `partN.md` - the part's **index**: the part's title, one line of links, and a
  table of its chapters with each chapter's **production state** - written or
  stub, examples **written / tested / total**, figures drawn of referenced, a
  sources section, a counterpart in the other edition. The Examples column
  carries three numbers rather than two because a directory exists as soon as
  somebody writes it, and whether it has been *run* is a separate fact that
  only the directory can report, through the class on the first line of its
  README: **Verified** or **Reproduced** counts as tested, **Simulated** and
  **Illustrative** do not. An example written against a lab nobody has is
  honest work and is not evidence, and two numbers read as though the step
  were finished. Every column is derived from the
  files, so none of it can go stale and none of it is hand-set; the column that
  used to carry a `status:` tag from the front matter said `mixed` on 29 of part
  1's 30 chapters and informed nobody. Links only - no prose is copied into it,
  not even the part annotation, which stays on the part page at `/cap/N/` where
  it was written. Markdown is read a chapter at a time, so the markdown
  deliverable is a list of chapters and nothing else.
- `pN/NN_status.md` - the chapter's **evidence table**, the R2 tag on every
  claim. Not book content and not generated: it is written with the chapter and
  moved out of it, carries `published: false`, and **nothing in the chapter
  links to it**. The chapter glob is `[0-9][0-9]-*.md`, which the underscore
  name does not match, so the build ignores these files; `--check` requires one
  per chapter and refuses a chapter that has grown a `## Status` section back.
- `pN/NN_outline.md` - the chapter's **step 1**, written the same way and for
  the same reason: `published: false`, beside the chapter, **linked from
  nowhere**, invisible to the chapter glob. It carries the sections the named
  sources actually support, one line each on what the section settles and which
  file carries it, what no source provides, the fragments of the chapter's own
  contract that no source read supports, and the Russian titles for the
  mirrored chapter. The stub carries the titles and the size projection; this
  carries the reasoning under them, so a gap is decided before writing rather
  than discovered halfway through. **Step 2 consumes it**, as the `## Figures`
  block is consumed by step 4.
- `pN/00_outline.md` - the **part's** step 1: the projected total against the §3
  target, the chapters whose sources cannot fill them, the sections two chapters
  both claim, and what in the author's verbatim outline no chapter carries.
  `SIZE.md` is the four of these read together.
- `book.md` - the whole book **joined** into one document: generated contents,
  then every chapter in order with its nav trailer stripped. This form exists
  for conversion - `pandoc` to the single HTML file and the PDF that §7
  publishes at `apt.dbinvent.com/paks/`, plus the browser's find-in-page and
  printing - and nobody reads it as markdown. It is the only place the prose is
  stored a second time, and one copy is the entire cost of having a printable
  book. It is an **artifact rather than a deliverable** (§7): the markdown this
  repository ships is per chapter. There is no per-part equivalent and no
  folder for it: the book's own index is the front page at `/cap/`, and a
  part's index is `partN.md`.

Each chapter and part page also carries a generated **navigation trailer** -
previous, up, next - fenced between `<!-- nav -->` markers at the foot of the
file. The markers are the whole point: those links are right on a page of its
own and meaningless inside a joined document, so the part build writes them and
the book build strips them out again. `--check` reports a trailer that has
gone stale instead of rewriting it silently, so a stale trailer is visible in a
review rather than in a diff.

The author's original bullet outlines are preserved verbatim in §4 below, one
bullet mapped to one or more chapters, so nothing in them is lost.

### Chapter template

```markdown
---
layout: default
title: "<chapter title>"
part: <n>
chapter: <nn>
---

# <nn>. <Chapter title>

> One paragraph: what this chapter establishes, and what the reader can do
> afterwards that they could not before.

## <H2 sections, 4-8 of them>

## Examples            <- step 3; stays in the chapter, as book content
## Figures             <- step 4; a planning block only, consumed when the
                          figures are placed inline (see section 6)
## Sources             <- repo paths, test ids, release notes, external refs
```

The production steps are the writer's bookkeeping and never appear in the
published text. No `*Step N - ...*` line, no "not yet placed", no "planned, not
written" survives into a finished chapter: a step's state lives in `_status.md`
and in `build.py --check`, which derive it from the files. Where such a line
carried something real - that the examples are illustrative, say, or that
nothing in `ex/` is invented - the sentence stays and the framing goes.

and beside it, not part of the book and linked from nowhere:

```markdown
pN/NN_status.md        <- the R2 tag on every claim the chapter makes
```

Every chapter in §4 exists as a file from the start, whether or not it has been
written. A chapter that step 2 has not reached carries its one-line thesis from
§4 as the lede and the planned source list - nothing else - and the part index
reads `stub` in its Text column, because a stub runs under 2 K characters and a
written chapter over 15 K. That makes the plan and the tree the same object: a
chapter cannot be in the book without a file, and a file cannot drift from the
plan without the difference being visible in one `ls`. The reading layout greys
a planned chapter in the contents and leaves it reachable, the way mdBook shows
a draft chapter, so the skeleton is honest to a reader rather than hidden from
them.

**The verification queue.** A tag that is not settled evidence - **design**,
**not built**, "built but not in a release", **asserted** (the author's
position) or **derived** (my inference) - is a claim waiting on one answer from
the author. Those are collected in `cap/VERIFY.md`, which carries
`published: false` and is not part of the book: entries are extracted from the
written chapters' `pN/NN_status.md` tables and grouped by the kind of answer
needed - does the code exist, is this your position said correctly, is this
inference right. Those tables remain the source of truth; the file is the
queue. It stood
at 77 entries through chapter 14 (2026-11-28): 18 about the code, 39 positions,
20 inferences. When an answer lands, the Status row **and** the prose it
summarises are corrected in both editions, and only then is the entry struck.

### Effort, stated plainly

At ~5,000 words a chapter and 100 chapters, the prose alone is some 480,000
words. This is a multi-session build: one to three chapters per session, 40-50
sessions for step 2, and steps 3 and 4 pass over the whole book again. The plan
is therefore ordered so that **Part 1 is independently publishable** - it is the
book the `cap.md` article promises, and it can go out while Parts 2-5 are
written.

### Where the source material is

Part 1's sources were almost all in `yt-cluster/`. Part 4's are spread across
sibling repositories beside it, and two of them also have an abridged copy on
this site, which is **not** the source:

| the plan says | it means | not |
|---|---|---|
| `rppd/README.md` | `../../rppd/README.md`, 20.6 K, with the `CH`, `SECRET`, DataFusion, `test(level)`, cadence, circuit-breaker and traffic-shaper sections | `../rppd/README.md` on this site, 4.2 K, an older cut with none of them |
| `etcd/*.md` | `../../etcd/`: `agent.md` (49 K), `queue.md`, `queue-p2p-route.md`, `bridge.md`, `clickhouse.md` | `../etcd/README.md` on this site, 610 bytes |
| `diff-doc-rs/**` | `../../diff-doc-rs/`, including `tests/` | - |
| `sge`, `schema_guard` | `../../sge/` and `../../schema_guard/` | - |
| `sge/rollout.md` | `../../sge/rollout.md`, the change request for the rollout chapters - **design, nothing built yet** | chapter 13's current prose, which is the *today* half of it |
| `p4old/NN-slug.md` | the author's Russian article series, **in this repository** at `cap/p4old/`, with its figures as files in `cap/p4old/img/` | the `use2-ru (N).md` exports beside them, where each 3 K article is a 600 K file because its figures are inline base64 |
| everything else | `../../yt-cluster/` as in Part 1 | - |

`etcd-skv/` holds a second copy of `queue.md` and `queue-p2p-route.md`; `etcd/`
is the one to cite. Checked 2026-11-30: every source this section's table names
exists.

`p4old/` is the one source that lives in the book's own repository, because it
has no other home: it is a Google Docs series, not a repository's
documentation. The exports are kept unchanged and the extracted prose beside
them is what chapters cite. The articles predate the current `sge`, so a claim
read there is checked against `../../sge/` before it reaches a chapter.

### Source volume per part, and what it implies

| Part | Source material | Ratio to 500 KB | Consequence |
|---|---|---|---|
| 1 | ~650 KB (topology, where-rows-live, arch, config, az/shard, resilience, health, alerts, infinite-dml, three cost tests, Jepsen, RMC) | abundant | documentary: the job is selection and ordering, not invention |
| 2 | ~145 KB (sge, sge_worker, migration, tpl2, rdbm) plus 16 example directories | thin on prose, rich on examples | tutorial-led: the examples carry the volume |
| 3 | ~220 KB (secrets, signon, DESIGN, labac schema, approval) minus what R4 withholds | thin | needs standards background (OAuth2, SAML, DPoP, argon2, RLS) and a written threat model; most of the LABAC enforcement story is **Design** |
| 4 | ~375 KB (rppd, etcd + queue + bridge + clickhouse, sqlite, yt-lite, mongo, s3, llm, df) | sufficient | documentary with worked integrations |
| 5 | ~95 KB (ytcluster_ui, nocode, vue-plan) | thinnest | most original writing; leans on dashboard and operator-interface practice, and on honest roadmap status |

Parts 3-5 are not padded to length. Where the system has less to say, the
chapter brings in the standard, the pattern and the worked example - and says
which parts are not built.

---

## 4. The parts

Each part below gives: the author's original bullets verbatim, the chapter list
with a one-line thesis, the sources, and the planned example and figure counts.

---

### Part 1 - Solving CAP: a practical guide

**Annotation.** See `README.md` §Part 1.

**Author's outline, verbatim:**
```
- basics - no single entrypoint but RAFT
- writing vs reading on real usage
- eventual consistency vs strong for different cases and practical use
- speedup: node 0 and cluster WAL
- dynamic virtual boundaries / partition
- real partitions: az and sharding
- divergency and self healing
- hierarchical cluster orchestration - the key to limitless
- data flow sources and destinations
```

**The argument of Part 1, added by the author 2026-11-28, verbatim:**
```
The main idea for this part: DB for a real use is not the same as DB for
academics (CAP restriction) so analysis as a whole is correct, but the real
usage profile of 80 read 20 write AND sharded writes already looks
pre-partitioned. Pre-sharded - is a definition of most common write profile by
business entities i.e. split by user or other major bl natural boundaries.
Transactions is not about money and relation schema is not a suggestion. Either
solve a business nature, and avoiding it giving a business issues. As example:
the eventual consistency is absolutely fine unless it's not affect writing and
constraints.
The solution is - do not overcomplicate by application hardcode to business
logic of the algorithm which can be done closed to DB, at same time - to not
compromise DB code.
```

**The three letters as the author defines them, 2026-11-28, verbatim.** This is
the second addition, written after chapters 01 and 02 were drafted. It is the
definition of C, A and P the book works from; where the textbook definitions
and these disagree, the book states the disagreement and uses these.
```
Consistency in CAP - from a user prospective, or observer: eventual on reading
is usually acceptable unless not allowing to discard others changes. The timing
and clocks is a bad catch. On same TX won not by clocks, but by first committed,
and we just need this two sources (nodes) to be in same boundaries, no need to
have all cluster nodes for all TX to participate in 2PC. Usually it's opposite -
very few tables required a more than 2 nodes in 2PC for HA prospective. And some
few other tables - usually like a dictionary would require a half+ nodes, but
very rare to update.

example: if Alice and Bob sharing same counter and deducting from that. so they
would not know if other deducted first or second unless they are connected with
a different communication channel and coordinate their action. So, it's fine for
them to observe a lag and try do deduct but system will reject a constraint fact
(if meet) and show a message, not a relay on a shown balance. This is not
limited to money and 2 parties.

Availability in CAP - its a SLA and a overall network timeout + retry. Again
from user prospective single extra wait is better than error with retry button.
Data must not lost and must be available occasional auto-retry is ok. Existing
systems with a possible data lost on master switch is not acceptable and must
not tolerate.

Partition in CAP - yea, good covered - usually already split by bl. and trick is
- pretty formalizable to be sharded. do not mix PG build-in partition, and an az
shading. Cluster shading is also for redundancy like RAID5, not only for size
resiliency. And this P include explained view to C & A above allow toward
"unlimited" in including flat horizontal grow with boundaries and vertical with
aggregations.
```

Together these two additions are the spine of the part, and the first chapter
list had neither. Twenty chapters documented the mechanism without first making
the case the mechanism exists to serve, which is why the part read as a
reference manual with a theorem bolted to the front. It is now **argument
first, machinery second**: ten chapters are added ahead of the mechanism, and
every mechanism chapter earns its place by serving one of the nineteen claims
below. A chapter that cannot be traced to a claim does not belong in Part 1.

**The nineteen claims, as bullets:**
```
 1 real use is not academic use: 80/20 reads, and writes that barely overlap -
   an industry-proven account, not an academically distilled one
 2 pre-sharded is the normal write profile; business entities are the boundary
 3 transactions are not about money
 4 the relational schema is not a suggestion
 5 solve the business nature, or it comes back as a business problem
 6 eventual consistency is fine until it reaches writes and constraints
 7 do not hardcode the algorithm into the application
 8 and do not compromise the database to get it
 9 eventual on read is acceptable until it lets a writer discard another's
   committed change
10 clocks are the wrong arbiter; the winner of a conflict is the first commit
11 agreement is needed only inside the transaction's own boundary - two nodes
   usually, half the cluster only for the rare dictionary
12 a displayed value is an observation, not a promise; the constraint at commit
   is the promise, and a refusal with a message is a correct outcome
13 availability is a service level - a timeout and a retry; one extra wait beats
   an error with a button on it, and losing an acknowledged write on failover is
   disqualifying rather than tunable
14 shards are redundancy as well as capacity, nearer to RAID 5 than to a size
   workaround - and the three letters read this way are what make unbounded
   growth coherent
15 production transactions end on a user's screen; what does not is analytical
   and tolerates delay absolutely, so there is no third case to design for
16 the cost of a cluster write is set by the number of sequential round trips
   it makes, not by the speed of the wire: half of a round trip is the wire and
   half is the local async stack, so removing the whole wire and removing one
   round trip are worth about the same - and only the second is possible
17 first commit wins is only half the mechanism: the loser must be properly
   told - in the same interaction, carrying the new state and the decision now
   open - and a refusal whose premise changed must reach the user rather than
   be retried on their behalf
18 the service level belongs to the class of request, not to the database: an
   hour-long analytical or maintenance transaction and a millisecond
   user-facing write share storage under different contracts, which holds only
   where the long transaction cannot take the user-facing path's resources
19 two-phase commit is required when one user-visible decision spans data on
   more than one node and a constraint must hold across them - and not
   otherwise
```

Claims 1 and 2 decide how much of the CAP trade-off a real schema is exposed to
at all. Claims 9 to 12 are the part's definition of consistency and the reason
the quorum is small: if the arbiter is commit order rather than a clock, and the
promise is the constraint rather than the displayed value, then a transaction
needs agreement only with the nodes that could actually conflict with it. Claim
13 replaces CAP's availability with the one an operator is held to. Claim 6 is
the decision rule the configuration story reduces to, and claims 7, 8 and 14 are
the walls the design is built between. Claim 16 is the cost model underneath all
of them: it is why a configuration field and not a hardware budget is the thing
this book asks the reader to choose, and it is stated with its arithmetic in
chapter 01 so that every later cost in the part can be read against it.

Claims 17, 18 and 19 are what the part looks like once the user on the screen is
admitted into it, and each turns a position into something implementable.
Claim 17 completes claim 12: a constraint that refuses correctly and tells nobody
has moved the failure rather than prevented it, and the routing rule it carries -
retry a duplicate, escalate a changed premise - is the boundary of claim 13's
automatic retry. Claim 18 is the reason an SLA can exist at all on a database
that also runs reports: the service level is per class, and the mechanisms that
make that more than a reporting convention are stabilised-data reads (ch. 28)
and a reshape that never stops writers (ch. 22). Claim 19 is the one-sentence
decision rule the whole configuration story collapses to, and the measured price
of getting it wrong is the seven-fold spread in chapter 03's table.

**Block I - the frame: what the real problem is, and what the letters mean.**

| # | Chapter | Thesis | Claim | Main sources |
|---|---|---|---|---|
| 01 | The theorem, and the trap | CAP stated precisely (Gilbert and Lynch), PACELC, and why "pick two" is a design-time habit rather than a consequence | - | `cap.md` §1, site *What goes wrong today*, literature |
| 02 | The workload is already partitioned | the production profile is 80% read, and the writes in the other 20% barely overlap: a real schema arrives pre-sharded, so the trade-off CAP describes binds a minority of statements rather than all of them | 1 | `cluster-test3.md` 80/20 table, `cap.md` §1, `shard.md` |
| 03 | Consistency, from the observer's side | eventual on read is acceptable until it lets one writer discard another's committed change. The arbiter is the first commit, never a clock; the promise is the constraint, never the number on the screen; and agreement is needed only among the nodes inside the transaction's own boundary - Alice, Bob, one counter, and a refusal with a message as the correct outcome. Then the half that production adds: the loser must be *properly told*, with the duplicate-versus-changed-premise routing rule, the after-the-fact case where the row is blocked rather than guessed, and the one-sentence rule for where two-phase commit is due and where it is not | 9, 10, 11, 12, 17, 19 | author's definition above; `cap.md` §3.3, `combined-config.md`, Jepsen 29, 37, 41, 1, 40; Herlihy and Wing; Kleppmann |
| 04 | Availability is a service level, not a letter | an overall timeout with a retry, measured against an SLA rather than against a formal predicate: one extra wait beats an error with a button on it, an occasional automatic retry is acceptable, and a system that can lose an acknowledged write when a master changes is disqualified rather than tuned. Plus the two populations: hour-long analytical and maintenance transactions on the same database as a millisecond user-facing path, why that is two contracts rather than a violation, and the two mechanisms without which it would only be a reporting convention | 13, 18 | author's definition above; `resilience.md`, `health.md`, `cluster-test3.md` finding 3, PostgreSQL failover literature |
| 05 | Partition: the boundary the business already drew | the split that exists was drawn by the business - user, tenant, account, order - and it is formalisable: how to find it in a schema, which tables sit inside it, which three kinds refuse to split, why PostgreSQL's own partitioning is a different thing from AZ sharding, and why a shard set is redundancy as much as capacity | 2, 14 | `shard.md`, *Where Rows Live* Part 02, `az.md`, `combined-config.md`, PostgreSQL partitioning docs |

**Block II - what a real database must not give up.**

| # | Chapter | Thesis | Claim | Main sources |
|---|---|---|---|---|
| 06 | Transactions are not about money | what a transaction actually buys: one atomic decision across several rows, isolation from a concurrent writer, and a durable point of no return. "We are not a bank" is a category error - the bank is the easy case | 3 | literature, `cap.md` §3, Jepsen 26, 22, 25 |
| 07 | The schema is not a suggestion | uniqueness, foreign keys, checks and exclusion constraints are business rules in executable form. Moving them into the application does not remove the rule, it removes the enforcement - and keeps the rule | 4 | PostgreSQL reference, `sge` material, Jepsen 29, 37 |
| 08 | Where eventual consistency stops being fine | the rule, stated once: eventual is correct until a read becomes an input to a write, or a constraint has to hold across more than one machine. Both sides of the line, and the tables that sit on each | 6 | `cap.md` §3.3, `combined-config.md`, `cluster-test3.md` |
| 09 | The bill for avoiding it | what the business sees when the invariant leaves the database: the double booking, the oversell, the second account with the same e-mail, the write that was acknowledged and is gone. Each failure matched to the setting that refuses it | 5 | Jepsen findings, `alerts.md`, `cluster-test1.md` |

**Block III - where the algorithm belongs.**

| # | Chapter | Thesis | Claim | Main sources |
|---|---|---|---|---|
| 10 | Not in the application | the shard router, the dual write, the saga, the outbox, the reconciliation job: business logic rewritten as infrastructure, once per service and differently each time. What each costs in code, in correctness and in the next engineer's week - against the same rule declared once, beside the data | 7 | `cap.md` §5, `infinite-dml.md`, `arch1_22.md` |
| 11 | A node is a PostgreSQL you already have | and not a fork, not a proxy, not a copy: `ytpgc` plus `ytserv` on a vanilla engine, what the extension boundary refuses to touch, why a fork is a decade-long liability, and `--purge` back to plain PostgreSQL. **Three author corrections, 2026-11-28.** (a) *The trigger's position is the design:* a row trigger sees the change while the transaction is still open, so the node validates it, takes its place in the order and starts the network work - on several nodes at once - before `COMMIT`, which leaves agreement as the only thing the commit does. WAL-driven replication cannot be arranged that way, because the log entry is ordered by the commit and the peers' transactions can only start after it. Chapters 11 and 14 state it; **24 must not describe the data as moving at commit time**. (b) *`yt.node = local`* is the position in between: the cluster side paused, extension installed, triggers still firing, daemon and peers not called; cluster locks fall back to PostgreSQL's advisory locks and `yt_nextval` to the local twin. The session form `SET yt.node = 'local'` is documented; the node-wide pause is the author's statement. Nothing is queued while paused. (c) *The way out is not "tested in parts"* - `migration.md` still says so at its own way-back section and is stale; the real caveat is that leaving a **sharded** cluster means merging the parts back onto one server first, and that is the hard step. The historical cluster-of-one note is dropped from the book altogether | 8, basics | `migration.md`, `yt/README.md`, `yt-cluster-lite/ytpgc/README.md`, pillars 1-3, 29 |

**Block IV - the cluster, mechanism by mechanism.**

| # | Chapter | Thesis | Bullet | Main sources |
|---|---|---|---|---|
| 12 | No single entry point: RAFT, terms, subterms | the coordinator arbitrates and assigns; it is not on the write path. **Author corrections, 2026-11-28.** (a) A subterm *is* a cluster transaction, and the (term, subterm) pair is its name across the cluster - so position, a term's log, the age measurement of ch13 and the apply order of ch14 are all expressed in subterms. (b) The counter is consulted once per write statement **or less often, when a lease block is in hand**. (c) Leadership moves three ways and only one is an election: a **planned** move while the current leader still serves (the cluster agrees on the successor, then the term advances - no interruption, no dropped connections: the author's statement, tagged asserted, not in any document read for this book); a **loss**, where the named Backup takes over without an election, a satisfied voter granting at once and the switch reaching each follower on its confirm rather than at the next tick, the external view moving at the same moment for one load (built 2026-11-21, unit-tested, failover topology and Jepsen runs the nightly's - *not* "unreleased", which was unsupported); and the **ordinary election** as the fallback only. The "an election still stalls writes" caveat narrows to that fallback. (d) A term ends not only with its leader: at most 131,070 subterms, then a new term opens with no election; a limit by elapsed time is the author's statement. (e) The apply key is `(term, subterm, version)` - the third number separates the statements inside one transaction; whether `version` still means that is an open question for the author. (f) The subterm is the unit of the **data version**, which with sequential consistency off is a per-term list (complete / missing / least / last) rather than a number: **ch12 names it, ch15 owns the observer's side of it, ch16 owns the field, ch23 owns the repair diff** - the author asked where it belongs and that is the answer | basics | `arch1_22.md` §3, `health.md`, `ytserv/recovery.md`, `ytserv/disdoc.md`, `yt-lite.md`, Jepsen term/vote findings (42, 13, 4, 44, 33, 46) |
| 13 | Roster, membership, rank | who is in the cluster, who may vote, who is spare; admission and retirement as rows. **Author corrections, 2026-11-28.** (a) "A minority cannot elect" holds only while the number to reach is a majority of the roster: `min_cluster_size` is the **cold-start** election's floor, so a five-node cluster whose floor is 2 has decided two of its nodes may bring it up. That field is not on the write path - it also refuses a pause, refuses a zone split and governs single-node mode. (b) **Two ways in**, and the second is not a variation of the first: a *cold start*, where every node already carries the full server list, dials the others and runs the first election from startup with no admission at all and with a term the next above the highest any participant holds (its own, the terms it holds data of, every term named in the last ping round - bought by the run that reissued term 9's subterms); and *runtime admission*, the J row, the leader's approval, the N row, the Spare catch-up, which is what the chapter describes. (c) The key, the approval that turns a key into eligibility and the signature on a joining node's traffic belong to the **security part (SKV)**, named here only as a boundary - and a cold start's members are never asked for them | basics | `health.md`, `combined-config.md`, `ytserv/membership.md`, `az.md` §min_cluster_size, Jepsen 46, 11, 24; `rmc/` |
| 14 | The write path, statement by statement | checkin, `set_data`, modify fan-out, prepare, complete - and where each microsecond goes. Carries claim 16 in full, which chapter 01 states in summary: the per-hop decomposition (0.76 ms wire / 0.70 ms async stack / 0.0022 ms protobuf), the hop counts 1 / 2 / 6 against 2.15 / 8.29 / 23.6 ms, the 34% transport share that tracks hop count and nothing else, and the per-statement scaling - 11 ms fixed plus 10.7 ms a statement. **What crosses the wire is the computed value, not the delta** (author, 2026-11-28): `SET amount = amount - 10` is evaluated once, on the node that holds the row, and the peers receive the result of that evaluation. Hence the deciding node must not be behind - chapter 09's severe finding - and apply order is load-bearing, which is what the ordered-apply fix closed. Chapter 08 states it where the rewrite is introduced; 15, 16, 19 and 23 must not contradict it. **Division settled 2026-11-28:** chapter 01 turned out to carry the per-hop decomposition table, the hop-count table, the 34%, the per-statement scaling and the network-purchase arithmetic in full, so under R2's one-sentence-once rule chapter 14 cites those rather than restating them, and owns instead what 01 does not have: the five stages and their participants, the per-stage table across `nodes=0` / local leader / remote leader, the per-transaction waits-against-work breakdown, the ordered-apply high-water mark and its both-paths subtlety, and the local unix-socket share (4 calls/tx at ~415 us, 96% inside libcurl). Claim 16 is carried in full across 01 and 14 together | writing vs reading, 16 | `cluster-test1.md` §Why, `cluster-test3.md` §Where the time goes |
| 15 | The read path, and what "eventual on read" costs | the 80/20 Ratio profile measured, read latency under each configuration, staleness bounds - and what an observer can and cannot conclude from a stale read. **Author corrections, 2026-11-28.** (a) The Russian edition calls the workload a *profile* and not a *mix*, and **2026-11-29** the author narrowed it further: the full term is «профиль нагрузки 80/20», not «профиль 80/20» alone. Fixed through every RU chapter that carries the figure. The one place the bare word stays is the ch15 heading's second half, «не профиль 80/20 по времени», which renders "an 80/20 time mix" - a profile in time rather than a profile of load, and the contrast is the heading's whole point. (b) The chapter now carries the scaling claim that follows from a local read plus a derived party: horizontal scaling that the author states is **linear**, with a ceiling of about **a hundred nodes in one cluster** (his figure, in no document read for this book, and this book measures only three nodes with Jepsen at five), the note that the single subterm counter does not set that ceiling because of chapter 18's lease and local leader, and the escape - a limit of a hundred need not be approached, because growth past one cluster is by sharding (ch21) and by clusters as neighbours (ch26). (c) The hard part of that is the **switch**: moving a live workload from one shard to another under multi-master, where there is no single writer to stop. The author's ruling is that it belongs in its own chapter, which is **ch22**, and ch15 only names it | writing vs reading | `cluster-test3.md` 80/20 table, site consistency model |
| 16 | Consistency as configuration | `nodes`, `half`, `at_least`, `sc`, `wal`, async: what each refuses, per table, and what `wal=half` did not do - with Chapter 03's finding that two nodes is the ordinary answer and half the cluster the rare one | eventual vs strong, 11 | `combined-config.md`, `cap.md` §3.3, `cluster-test3.md` finding 1, Jepsen 29, 37, 41 |
| 17 | Choosing a level per table | the procedure: ledger, session, catalogue, telemetry, residency-scoped, dictionary - worked end to end on one schema, applying Chapter 08's rule and Chapter 03's boundary | eventual vs strong, 11 | `cap.md` §3.3, §4; pillar 8 |
| 18 | Speedup: local leader, node 0, cluster WAL, HPC | three ways to pay for checkin (2500 / 650 / 120-270 µs) and the operator handover that chooses. The chapter claim 16 pays off: checkin is the largest avoidable cost in a cluster commit, and each of these removes or shortens the hop rather than speeding the wire - with the measured 23.6 → 18.257 ms as the remote-to-local leader case | speedup, 16 | `cluster-test2.md`, `cluster-test3.md`, `pre-checkin.md` |
| 19 | Virtual dynamic partitioning | transaction boundaries derived at runtime from the entity in the statement; the counting set is an intersection, the fan-out set a union; `party_size_for` | dynamic boundaries | *Where Rows Live* Part 02, `shard.md`, Jepsen 1, 40, 8 |
| 20 | Zones, tiers and the shape as data | AZ as a string, tier as an integer, `no_up`; enforcement at three points, not one | real partitions | `az.md`, *Where Rows Live* Part 02, `topology/README.md` |
| 21 | Sharding, and placement you can plan against | `AZ_NODE_UUID` and `RING_HASH` rendezvous hashing; why the hash is wire format and `DefaultHasher` is a bug; and why a shard set carries redundancy as well as placement | real partitions, 14 | `shard.md`, *Where Rows Live* Part 03 |
| 22 | Changing the shape under load | the reshape protocol: dual write, content-based gate, backfill by `COPY`, the flip - never two writers, never zero. **Author ruling, 2026-11-28:** this chapter owns the multi-master **shard switch** - moving a live workload from one shard to another when there is no single writer to stop and no moment when nobody writes. Chapter 15 names the problem and hands it here; the chapter has to deliver the switch itself, not only the backfill | dynamic boundaries | *Where Rows Live* Part 04, `topology/PLAN.md` |
| 23 | Divergence, and how a copy is repaired | frames, `xor32`/`sum64`, `ntile` splits, descent, majority vote, the skip rule, and the row that is blocked rather than guessed. **Author instruction, 2026-11-29:** name the `diff_data` crate in the self-healing material - added as §The same difference, as a tool, after the write-driven section. It is the out-of-band half: a published Rust library and command line, called as a library by `ytctl` and by `sge`, emitting the `INSERT` / `UPDATE` / `DELETE` that make a target's rows match a reference's, ordered parents-first with deletes last. **Data only** - the schema comparison is `sge`'s, and that division is the thing not to blur. The argument for naming it here is the section above it: a cluster whose repair is entirely broken presents as a cluster doing its job, so a second opinion that does not come from the same code is worth having, and its output is SQL a reader can look at before it is an action | divergency | *Where Rows Live* Part 05, `alerts.md`, Jepsen 29, 47, 28, 34, 38, `diff-data/README.md` |
| 24 | Two-phase commit, and when it earns its price | real 2PC, prepared transactions, the family of defects that live there - and why the ordinary case needs two participants rather than the whole cluster. Carries claim 19 in full, which chapter 03 states as a rule: the case the mechanism exists for is one decision landing in two boundaries at once, and the case it is wrongly applied to is writes to different entities | eventual vs strong, 11 | Jepsen 26, 22, 25, 20, 31; `cluster-test1.md` |
| 25 | Nine defects and 231 passing tests | what a mutable topology costs to verify, and why unit tests caught none of it | divergency | *Where Rows Live* Parts 05-06, 10 |
| 26 | Hierarchy: the key to limitless | subclusters, nesting, cross-cluster links; analytics up, dictionaries down; regions as neighbours with their own quorum - flat growth inside boundaries, vertical growth by aggregation, and the sense in which "limitless" is a claim rather than a slogan | hierarchical, 14 | `topology.md`, `topology-long.md`, `rmc/results.md`, pillars 5, 21 |
| 27 | Infinite DML: writing rows this node does not hold | views, `INSTEAD OF` triggers, `yt_pullshard()`, copy tables on the fly | hierarchical | `infinite-dml.md` |
| 28 | Data flow: sources and destinations | commit as an event; server functions, ClickHouse sidecar, etcd KV surface, S3, DataFusion MPP against the declared topology | data flow | *Where Rows Live* Parts 07-08, `clickhouse-cluster.md`, `s3.md`, `df-todo.md` |
| 29 | Operating it with SQL, and proving it | `yt_config`, `yt_info`, jobs as rows, `ytctl`; then the whole test estate, and what it does not cover | - | `yt-cluster-lite/tests/README.md`, `combined-config.md` §`yt_info`, pillars 22, 25, 26 |
| 30 | Conclusions, and the parts that follow | what the part settled and at what price; every number in one table with its conditions; what is shipped separated from what is designed; and the handover - what each of Parts 2 to 5 builds on this vocabulary. Written last, after 05-29 | all nineteen | the chapters of Part 1 only; a conclusion that introduces evidence is not a conclusion |

30 chapters. The ten argument chapters (02-11) run ~20-25 K characters each -
they argue rather than document, and padding an argument shows; the eighteen
mechanism chapters stay at ~30-35 K, and chapter 30 closes at ~15-20 K because
it restates rather than establishes. That puts Part 1 at **~840 K characters**,
well over the 500 K target. Examples: ~78. Figures: ~37.

Chapters 02 to 11 are the only chapters in the book that may lead with a
position rather than a measurement. R2 still applies to every number inside
them, and R1 still applies to every mechanism they claim exists: the argument is
allowed, the evidence for it is not optional. Chapters 03 and 04 carry one extra
obligation, because they define terms against the literature: where the author's
definition of a letter differs from Gilbert and Lynch's, the chapter says which
it is using and why, rather than letting the two senses share a word.
---

### Part 2 - SGE: schema in a cluster

**Author's outline, verbatim:**
```
- industry standard and best usage
- immutable versioning vs repeatable
- app dependencies, backward compatibles, security and no downtime deployments
- non versioning schema control
- table templates and custom sql in schema
- schema dump, compare and migration
- build-in dictionary vs ETL
- mixing declarative and imperative way, and best practices
- control rppd functions schema version requirements
- schema rollout by nodes - true HA cluster
- hybrid approach - same schema for different DB: Postgres, MySQL and SQLite
```

**Author's note, 2026-11-30 - the rollout chapters are open.** Chapter 13,
*Rolling across the cluster*, is being changed, and **two further chapters are
reserved** for the questions that pass turned up:

- restricting a rollout to the cluster;
- checking that nodes and versions are compatible;
- what to do when they are not.

Those two are being specified in a separate session and are not written from
here. The part therefore runs to **19 chapters**, two of them unnumbered until
that session names them, and 13's own contract is provisional. `p2/00_outline.md`
counts them at a stated assumption rather than leaving them out of the total.

Their source is **`../../sge/rollout.md`**, *Change request: a schema rollout
across nodes*, which the book had not been citing: it dates itself 2026-12-01,
settles all three questions in a table of the owner's own answers, and states
plainly that **nothing is built yet**. Everything taken from it is tagged
**design**, never shipped - including the compatibility rules themselves, the
trial on a follower paused to spare, the refusal below quorum, and the forced
all-at-once roll with writes to the changed tables paused. What `rollout.md`
describes as *today* is the part that is shipped, and chapter 13 as written
today describes only that. `p2/00_rollout.md` collects it with what the article
series and the worker's own code add.

**Author's note, 2026-11-30 - the article series is source material.** Seven
Russian articles of the author's own, exported from Google Docs, are in
`p4old/`: parallel backend development, pre- and post-scripts and versioning,
code in the database, pet project to production, microservices and monitoring,
migrating off Flyway and Liquibase, and ETL. They are **design position and
worked practice, not measurement** - a screenshot in an article is not a
benchmark - and they name the product by its older name, Rumba[rdbm], which the
book maps forward to YT Cluster and `sge`. `p4old/README.md` says which chapters
each article feeds. The ETL article covers the `sge/examples/{etl` source §4
listed and the repository does not have.

| # | Chapter | Thesis | Main sources |
|---|---|---|---|
| 01 | The industry standard, and what is kept | Flyway and Liquibase: the model that works, the JVM that does not have to come with it | `sge/README.md`, dbinvent.com/rdbm comparison |
| 02 | Versioned, immutable, repeatable | the script types, their execution order, and history by checksum per environment | `sge/README.md` §§Usage, Schema files |
| 03 | Non-versioned schema control | the declarative YAML schema: one file, no changeset chain, no version required | `sge/README.md`, `schema_guard_tokio` |
| 04 | What the generator will not do | no `DROP`; absent means unchanged; the primary-key bug that proved the rule | `sge_worker.md`, *Where Rows Live* Part 09 |
| 05 | Mixing declarative and imperative | the practices that keep a hybrid schema reviewable | `sge/README.md` §sql-and-yaml, examples |
| 06 | Table templates and custom SQL in a schema | templates, and the escape hatch that keeps `psql` features reachable | `tpl2.md`, `sge/README.md` |
| 07 | Dictionaries and built-in ETL | CSV with the schema, and when ETL belongs in migration at all | `sge/examples/{etl,s1etl,s2etl,s3etl}` |
| 08 | Dump, compare, reverse engineer | YAML snapshots, cross-environment comparison, and the catalog limits that bound it | `sge/README.md` §§snapshot, Checks |
| 09 | Where scripts come from | git, zip or HTTP archive, signed package; the commit recorded; credentials by `*_secret` reference, never in the row | `sge_worker.md` §3, `sge/README.md` §§Git, zip |
| 10 | Dry run, plan, approval | the double check, and the CI that runs it | `sge/README.md` §GitHub Actions, `sge_worker.md` §§4, 12 |
| 11 | Backward compatibility: the rule that matters | expand and contract, what breaks, and writes to a table while it is changing | `sge_worker.md` §6 |
| 12 | Why schema is the hard part of high availability | **Contract corrected 2026-12-01, against the sources.** It read "a multi-writer cluster whose nodes disagree about what a column means has no consistency to defend", and that overstates the shipped system. The S0 schema gate compares columns and the primary key before any checksum and holds a drifted table out of comparison and repair, on a three-valued verdict in which `Unknown` explicitly does not block - a gate failing closed would stop recon cluster-wide on every leader restart. It does not refuse writes: `32_schema_change.sh` rolls a change under writes and its per-node counters assert that no row ends up blocked, and `86_schema_block.sh` asserts that an undrifted table beside the drifted one is not held. So what a disagreeing cluster loses is the machinery that would notice divergence, not its data path. The chapter settles the narrower claim - **the consistency check stops** - and says in one sentence that the stronger form is the author's position rather than a description of what is built. The window in which nodes disagree cannot be removed, only shortened, and no source states its length. | `sge_worker.md` §§0, 6; `topology-todo.md` §1.4; topology `32_schema_change.sh`, `86_schema_block.sh` |
| 13 | Rolling across the cluster | `sg_history` as the operator interface: a request row, one child row per node, the leader expands, the scheduler executes | `sge_worker.md` §5 |
| 14 | Checking state, and recovering a halted roll | plan, snapshot and dump compared across every node | `sge_worker.md` §§7, 8 |
| 15 | Server functions and schema version requirements | how `rppd` functions declare what schema they need, and what refuses a mismatch | `rppd/README.md` §What a function requires, `sge_worker.md` |
| 16 | One schema, several engines | PostgreSQL, MySQL, SQLite from one declaration, and the honest limits of that | `sqlite.md`, `yt-lite.md` |
| 17 | Verified, and not built | the migration test against live PostgreSQL 18; the per-node execution loop and the secret store that are **not** wired yet | `yt-cluster-lite/tests/migrate/`, `sge_worker.md` §10 |

17 chapters. Examples: ~85 (the 16 example directories plus CI workflows). Figures: ~12.

---

### Part 3 - Security: LABAC, leveled attribute-based access control

**Author's outline, verbatim:**
```
- Master key vs node key
- SecretKV atop of etcd KV
- SSO integration for AA
- mapping roles to ABAC
- RLS vs LABAC
- defining security levels - sg extension
- column based encryption
- filtering input and output
- key rotations
- BPM: flow with approval steps
- notifications
```

Status warning for the whole part: a substantial share of the LABAC enforcement
story is **Design** as of 2026-11-21 and the chapters say so in their first
paragraph, chapter by chapter. R4 applies throughout.

| # | Chapter | Thesis | Main sources |
|---|---|---|---|
| 01 | A threat model for a multi-writer cluster | who the adversary is when every node accepts writes and every node holds the key material | written; `secrets.md` §The rule |
| 02 | The chain of protection | roots, master key, node key, application key - what wraps what, and what a compromise of each costs | `secrets.md` §§Roots, YT Cluster; pillar 23 |
| 03 | Master key against node key | why there are two, how a node gets one, and what a retired node loses | `secrets.md`, pillar 23 |
| 04 | Admission, mutual TLS and the cluster's own CA | an operator approves a node before it joins; certificates from the cluster's CA | pillar 23, `health.md` |
| 05 | SecretKV on the etcd KV | secrets kept encrypted in the cluster, readable only on approved nodes - no separate vault | `secrets.md` §etcds, pillar 14 |
| 06 | Identity: `signon` | accounts, argon2, sessions, what the tables keep, and what the design deliberately avoids | `signon/README.md`, `signon/DESIGN.md` §§1-4 |
| 07 | Authentication for machines | service accounts: OAuth2 client credentials, API key, PostgreSQL password | `signon/README.md` §Service accounts, `arch1_22.md` |
| 08 | SSO: OAuth2, SAML and the broker | the flows, and the security invariants every handler upholds | `signon/README.md` §SSO, `DESIGN.md` §§4-5 |
| 09 | LABAC defined | levels and attributes; why a level, and what it buys over plain ABAC | `signon/README.md` §LABAC, `schema_labac.yaml` |
| 10 | Mapping roles to attributes | roles to key ranges, subject id and version in the token | `signon/README.md` §permissions, `arch1_22.md` |
| 11 | RLS against LABAC | three places enforcement can live - Rust, SQL with optional RLS, or an SQL rewrite in `ytproxy` - and the trade each makes | `secrets.md` §Review: rls as a role switch; `arch1_22.md` |
| 12 | Declaring levels in the schema | security level as a schema artifact, carried by Schema Guard | `sge`, `schema_labac.yaml`, Part 2 |
| 13 | Column encryption | groups that encrypt columns; transparent column encryption as a subproject | `signon/README.md` §`labac_groups`, `secrets.md` §Subproject |
| 14 | Filtering input and output | what `ytproxy` may rewrite on the way in and redact on the way out | `secrets.md` §Review: encryption in ytproxy |
| 15 | Key rotation, revocation, recovery | rotation online, revocation with a retired node, and the recovery key the operator keeps | `secrets.md`, pillar 23 |
| 16 | Approvals as a flow | BPMN over approval steps; a request, a reviewer, an audit record | `etcd/approval.md`, `ytcluster_ui` |
| 17 | Notifications | channels, templates, limits, and who watches the watcher | `alerts.md`, `signon/README.md` §Notifications |
| 18 | Audit, and being audit-ready | the audit record; and source open to review under either license | pillar 24, `yt-cluster-lite/tests/labac/README.md` |
| 19 | Verified | the `labac` end-to-end check: sign in at an identity provider, read through `ytproxy`; plus supply chain - SBOM, scanning in CI | `yt-cluster-lite/tests/labac/`, `sge/SECURITY.md`, `yt-cluster-lite/SBOM.md` |

19 chapters. Examples: ~45. Figures: ~16.

---

### Part 4 - Microservices and beyond

**Author's outline, verbatim:**
```
- Serverless functions: embedding Python
- KeyVault etcd as cache and message queue
- messaging for notification vs storing message
- message bridge: Kafka, JMS etc
- Embedded configuration: SQLite
- Hybrid clusters with MySQL
- data placement: Mongo vs Clickhouse vs S3
- llm for glue them
```

| # | Chapter | Thesis | Main sources |
|---|---|---|---|
| 01 | The glue moved into the database | **Contract corrected 2026-11-30, against the sources.** It read "why a cluster that already has consensus, a queue and a runtime does not need six more services beside it", and the premise is false: the cluster's consensus is about *tables*, and the key-value and queue surface does not use it. `etcd/agent.md` is explicit - "replication is a broadcast, not consensus", last write wins, no revisions, memory only with `data_dir` and `wal_dir` accepted and ignored, no messages surviving a dispatcher restart, delivery at least once, and without an embedder's leader nothing fencing two leaders across a split. rppd elects nothing either: whichever node updates itself as master first is master. So the chapter to write is the narrower and more useful one - **the stack collapses, the contracts do not travel with it**. It names what a conventional stack runs beside PostgreSQL and what of it moves inside, and then publishes each subsystem's contract the way Part 1 published each setting's price, so no reader carries Part 1's per-table guarantees into a queue that cannot keep them. It is the chapter the rest of Part 4 is read against | pillars 10-13, 27, 30; `etcd/agent.md` §§What it is, Supported API, Known gaps; `rppd/README.md` §§Top features, Overall architecture |
| 02 | Server functions: Python next to the data | `rppd`: triggers on insert, update, delete; kwargs; what a function requires of the schema | `rppd/README.md` |
| 03 | The bindings: `DB`, `CH`, `SECRET`, DataFusion | what a function can reach, and what it must not | `rppd/README.md` §§ClickHouse, Secrets, DataFusion |
| 04 | Testing a function, and `test(level)` | the discipline that makes server-side code maintainable | `rppd/README.md` §Test a function |
| 05 | Cadence, circuit breaker, traffic shaper | a pipeline that keeps failing, and the adaptive limits around it | `resilience.md`, `rppd/README.md` |
| 06 | etcd API v3 as the cluster's key-value store | a standard interface instead of a bespoke one; what is supported and what will not be | `etcd/README.md` |
| 07 | Queues with order and delivery guarantee | queue, consumer, producer, ordered delivery, consumer-affinity routing, acknowledgement | `etcd/queue.md`, `etcd/queue-p2p-route.md` |
| 08 | Key to queue to Python, with no SQL on the way | the latency argument, measured | pillar 13, `etcd/queue.md` |
| 09 | Notification or stored message? | two different contracts, and the cost of confusing them | `etcd/queue.md`, `alerts.md` |
| 10 | The bridge: AMQP 1.0/JMS, MQTT 5, Kafka, HTTP, CloudEvents | one prefix, five wires; TLS and logins; what delivery means on each | `etcd/bridge.md` |
| 11 | ClickHouse: queues, and the shadow cluster | `JSONEachRow` over HTTP, a bounded queue that drops rather than grows, `cluster.xml` in `yt_config` | `etcd/clickhouse.md`, `clickhouse-cluster.md` |
| 12 | MPP: DataFusion against a declared topology | planning against placement; stabilised data only, and the stability window in the plan header | `df-todo.md`, *Where Rows Live* Part 07 |
| 13 | Embedded configuration: SQLite and Turso | the engine choice, and what a library-embedded node can and cannot do | `sqlite.md` |
| 14 | The lite node as a leaf AZ | `yt-lite` open source: one database under a cluster above it; the proto split and the limits | `yt-lite.md`, `yt-cluster-lite/**` |
| 15 | Hybrid clusters: PostgreSQL, MySQL, SQLite | one topology, several engines; what has to be given up at each boundary | `yt-lite.md`, `sqlite.md`, Part 2 ch. 15 |
| 16 | Commuting patches: the row change that blocks nobody | **Added 2026-11-29 on the author's instruction**, inserted *before* the document chapter because it is the theory that chapter and chapter 1.16's merge path both stand on: a row change that is transactional and blocks nobody, which is a different idea from a lock held for a shorter time. The mechanism is a published library, so the theory can be stated against something a reader runs. Its law is the chapter in one line: `Base + patch_A + patch_B` = `Base + patch_B + patch_A` **whenever the patches are disjoint**, and the later one is refused when they are not. To deliver: why three-way compare-apply rather than last-writer-wins or a lock; what disjoint means on a map and on a list, with list indices as the hard case - a delete at an index below another patch's update is the shape that does not commute; the vocabulary beyond insert/update/delete, where **swap** and **clone** exist to shrink a patch rather than to add expressiveness; what happens to a refused patch and why refusing is the design; and the two uses already in the cluster - the schema gate comparing a node's live schema with the leader's before any data is compared, and two writers on one `jsonb` document. **Theory with a reference implementation, not an API tour.** 1.23's `diff_data` is the row-level cousin and a different problem: it reconciles two databases after the fact, where this keeps two writers from needing reconciliation at all | `diff-doc-rs/README.md`, `diff-doc-rs/tests`, `cap.md` §3.3 merge rule |
| 17 | Documents: MongoDB API, `jsonb`, and commuting patches | two writers on different paths of one document, both landing, neither waiting; same-path refused - the surface built on chapter 16's theory | `mongo-document.md`, `diff-doc-rs`, pillar 28 |
| 18 | Data placement: PostgreSQL, ClickHouse, Mongo, S3 | a decision method, with the watermark and lifecycle rules | `s3.md`, `s3_dm.md`, `osi_watermark.md`, `bson.md` |
| 19 | Service discovery: DNS | what the cluster expects of the network | `dns.md`, `yt/dns.md` |
| 20 | LLM as glue | `yt_llm()`: plain language to PostgreSQL SQL, ClickHouse SQL or a DataFusion script, chosen by where the data lives; the catalog goes to the model, never a row | `llm/agent.md`, `llm/llm2.md`, `yt/llm.md`, `yt-cluster-lite/tests/llm/report.md` |
| 21 | Measured model quality, and the guardrail | what the test suite actually got right, and the refusals that are still **Design** | `yt-cluster-lite/tests/llm/results.md`, `arch1_22.md` |

21 chapters, the last of them added 2026-11-29. Examples: ~70 (this part is the most code-dense). Figures: ~20.

---

### Part 5 - YUI: the cluster's face

**Author's outline, verbatim:**
```
- dashboard
- cluster config using yui - sub cell editor
- Nocode (in progress - see nocode.md doc)
- basic configuration requirements
- signon integration
- JWT vs DPOP
- BPMn for approvals and processes
- labac
- audit
```

**Author's note, 2026-11-30 - this part is not settled.** Part 5 **will be
changed substantially once the no-code work finishes**, so the fourteen rows
below are the current reading and not a contract. Nothing in the book should
lean on Part 5's chapter list, and the part's size verdict in
`p5/00_outline.md` - it is the furthest of the four from the §3 target - is
provisional for the same reason: the subject is still being built, and the
chapters that exist to describe it cannot be settled ahead of it. Step 2 does
not start here until the no-code work is done.

| # | Chapter | Thesis | Main sources |
|---|---|---|---|
| 01 | Why a cluster needs a face, and why SQL stays the API | every operation is a row; the UI is a view over that, never a second control plane | pillar 22, `ytcluster_ui/README.md` |
| 02 | `ytctl`: the console installer and operator | dependency and version checks, every command shown, `--batch` for unattended | pillar 25, `ytcluster_ui/README.md` §ytctl TUI |
| 03 | The web UI, built in | the Vue application shipped inside the binary; running it as a service | `ytcluster_ui/README.md` |
| 04 | The dashboard | what an operator must see in five seconds: rank, health, terms, lag, blocked rows, alerts | `health.md`, `alerts.md`, `ytcluster_ui/TODO.txt` |
| 05 | Configuration as rows, edited safely | the sub-cell editor: a typed view over one cell of `yt_config` | `nocode.md` §5.1 |
| 06 | Basic configuration requirements | the minimum an operator must set, and the defaults that should never be changed casually | `combined-config.md`, `ytcluster_ui/README.md` |
| 07 | No-code forms and flows: choosing a base | the candidates, the four measures, the preferred base, and SQLPage evaluated | `nocode.md` §§2-4, 8 |
| 08 | The no-code plan | phases, milestones, and the decisions still open - **Design** | `nocode.md` §6 |
| 09 | Sign-in through `signon` | `--sso`, and what the UI is allowed to know | `ytcluster_ui/README.md` §Sign-in, `sso.sample.toml` |
| 10 | JWT against DPoP | bearer tokens and proof of possession: the threat each answers, and which one an operator console needs | standards (RFC 7519, RFC 9449), `arch1_22.md` |
| 11 | BPMN for approvals and processes | modelling an approval as a process, not a button | `etcd/approval.md`, Part 3 ch. 16 |
| 12 | LABAC in the interface | what a user may see, and why the UI must not be the thing that decides | Part 3, `signon/README.md` |
| 13 | Audit in the interface | the record, and reading it back | Part 3 ch. 18 |
| 14 | Status and roadmap | done, in progress, not started - the Vue plan, honestly | `ytcluster_ui/README.md` §§done, TODO; `vue-plan.md` |

14 chapters, longer than average to reach the part's volume. Examples: ~35.
Figures: ~18 (this part is the most visual).

---

### Appendices

| # | Appendix | Content |
|---|---|---|
| A | Glossary | every term the book coins or borrows: subterm, party, frame, skip rule, counting set, fan-out set, subcluster, leaf AZ, Ratio profile, HPC, SSC |
| B | Configuration reference | `yt_config` by module, every key the book mentions, with its default and its source in `combined-config.md` |
| C | The test estate | every public check, what it asserts, how to run it, and what is out of scope |
| D | The numbers | every measurement in the book in one table, with full conditions and its test document |
| E | Jepsen, all 51 | the public findings list by severity, with the fix tag for each |
| F | Bibliography | Brewer, Gilbert and Lynch, Abadi's PACELC, Raft, Spanner, Calvin, the PostgreSQL documentation, the etcd API, DataFusion, and the project's own articles |

---

## 5. Step 3 - examples

**Rule.** Every example declares a class on its first line, and the class says
one thing only: **where its output came from.**

1. **Verified** - lifted from a repository test or example directory that runs
   in CI, with its path cited. Preferred everywhere.
2. **Reproduced** - written for the book and actually run against the three-node
   Docker cluster (`dbinvent/yt`, `compose.yml` from the Docker guide), with the
   output pasted as it came back.
3. **Simulated** - a self-contained program with no database. It runs as
   printed, and any output shown is that program's real output - but it models a
   mechanism rather than exercising the product, so it is evidence about an
   argument and never about the code. *Added 2026-11-29, when the examples were
   built: the authoring machine has no cluster, no container runtime and no local
   PostgreSQL, and calling a simulation "reproduced" would overstate it.*
4. **Illustrative** - not run for the book, so no output is shown at all.

What an example *needs* in order to run is a separate line, `Requires:`, because
it is a different question from where the output came from. An example can be
perfectly runnable on a plain PostgreSQL and still be **Illustrative**, which is
the honest statement that nobody has run it yet.

No example is invented and presented as output. Where a log line is quoted it
is a real log line, trimmed, with the trim marked.

`--check` enforces the layout mechanically: every `ex/pN/CC-slug/` a chapter
references must exist and must carry a `README.md`, and every directory under
`ex/` must be referenced by a chapter. The tally of unbuilt references is
printed as "example reference(s) pending (step 3)", once per edition, beside the
figure tally. `ex/README.md` holds the contract the per-example READMEs follow.

**The example estate, by part:**

| Part | Primary vehicles |
|---|---|
| 1 | three-node `docker compose` up and write-from-every-node; `yt_config` rows per consistency level; `yt_info` plans; forced leader handover; zone and tier declaration; a reshape watched from both sides; a divergence created, voted on and repaired; `pgbench` with `bench/stream.sql` |
| 2 | all 16 `sge/examples` walked through; a declarative YAML schema and its generated plan; a dry run and the approval workflow; an expand/contract migration rolled node by node through `sg_history`; a halted roll recovered; a cross-node snapshot comparison |
| 3 | `signon` sign-in and an OAuth2 client-credentials grant; a secret written and read on an approved node and refused on another; a LABAC policy and the three enforcement sites; a column encrypted and the view a lower level sees; a key rotation; the `labac` end-to-end fixture |
| 4 | a Python server function from trigger to `DB` binding; a queue with producer, consumer and ack; the bridge to Kafka, MQTT and an HTTP endpoint; a ClickHouse sink; a DataFusion query; `yt_llm()` on the test question set; a lite node joining as a leaf |
| 5 | `ytctl` install transcript; the dashboard against a six-node lab; a `yt_config` cell edited through the sub-cell editor; an SSO sign-in; an approval routed through BPMN |

Example files live in `cap/ex/pN/NN-*/`, one directory per example, each with a
`README.md` saying how it was run and on what.

**Where an example is pointed at.** The `## Examples` section describes each one
in full, in the chapter's own voice, and that is where a reader who wants the
detail goes. But a reader going through the prose has to learn that an example
exists, so the section whose claim an example backs ends with a signpost:

```markdown
*Example: `ex/p1/05-find-boundary/`.*
*Examples: `ex/p1/05-find-boundary/`, `ex/p1/05-crossing-statements/`.*
```

`*Пример:*` and `*Примеры:*` in the Russian edition; the paths are identical,
because the examples are shared. It is a pointer and not a precis - a second
paraphrase beside the one in `## Examples` would only drift from it. The
signpost goes before the section's first figure where there is one, so that a
caption is never followed by another italic line that could be read as part of
it, and otherwise at the end of the section. An example that demonstrates a
whole chapter rather than one claim needs no signpost; the section at the end is
its right home.

---

## 6. Step 4 - illustrations

~90 figures. **Hand-authored SVG**, one file per figure in `cap/img/`,
referenced from the chapter with `<img>`. Each SVG carries its own
`@media (prefers-color-scheme: dark)` block so a single file reads correctly on
a light and a dark page without the chapter knowing anything about it. No raster
except the two existing photographs/screens already in the repository
(`arch.jpg`, `sg1/sge.jpg`) and real UI screenshots in Part 5.

Constraints: no external fonts; system sans stack; colour used for meaning only
and never as the sole channel; every figure legible at 720 px wide; a one-line
caption and, where the figure carries an argument, a sentence in the body that
makes the same point in words.

**Figure families:**

| Family | Examples | Part |
|---|---|---|
| Topology | tiers and zones (the six-node lab), subcluster nesting, cross-cluster links, a leaf AZ | 1, 2 |
| Sequence | the write path with its stage timings, 2PC prepare and commit, checkin local against remote, reshape dual-write to flip | 1 |
| State | term and subterm progression, node states (local, peer, empty, unreachable), roster transitions | 1 |
| Data structure | the ring and rendezvous hashing, frames over a key range, `ntile` splits, the descent into a disagreeing frame | 1 |
| Decision | which consistency level for which table, where to place data (PostgreSQL / ClickHouse / Mongo / S3), which enforcement site for a policy | 1, 2, 3 |
| Measurement | the stage-cost bars from `cluster-test3.md`, the three checkin costs, the 80/20 mix, Jepsen findings by severity. **From the measured tables only** | 1 |
| Flow | key to queue to Python, the bridge's five wires, commit as an event and its two sinks, the LLM path from question to engine | 2 |
| Security | the key chain (root to master to node to application), the three enforcement sites, a LABAC level lattice, a rotation timeline | 3 |
| Pipeline | script types and execution order, `sg_history` request expanded into per-node children, expand/contract over time | 4 |
| Interface | dashboard wireframe, the sub-cell editor, an approval flow as BPMN | 5 |

**Where a figure goes, and what carries it.** A figure is placed in the section
whose argument it makes, at the end of that section, as:

```html
<figure>
<img src="/cap/img/p1-05-boundary-in-schema.svg" alt="<the brief's first clause>">
<figcaption><b>Figure 1.05.2.</b>
A foreign-key graph with the arrival counts marked, the parentless candidate
highlighted, and one attribution-only edge greyed out to show what the filter
removes.
</figcaption>
</figure>
```

`src` is root-relative, which resolves because the site has no `baseurl`.
`</figcaption>` sits on its own line so the caption can wrap to the file's
own width; HTML collapses the whitespace.
Figures are numbered `Figure P.CC.N` in the order they appear in the document,
not in the order the planning block listed them, and `Рис. P.CC.N` in Russian.
The SVG is shared between the editions; the caption and the `alt` are not - each
edition's own brief supplies both, so a Russian page gets Russian text around
the same drawing. A figure whose inside labels must be translated gets a `-ru`
twin, per section 2.

The `<img>` is deliberate rather than an inline `<svg>`: each file carries its
own `prefers-color-scheme` block, which an `<img>` honours against the reader's
system setting. The known limit is that a reader who overrides the system theme
with the page's own toggle gets figures that stay with the system.

`article figure`, `article figure img` and `article figcaption` in
`assets/css/book.css` carry the layout: full-column width, and a caption one
step down in size and in `--fg-soft`, with the bold label in `--fg`.

---

## 7. Build

```sh
cap/build.sh            # both editions: pN/*.md -> partN.md -> book.md
cap/build.sh --ru 1 4   # one edition, named parts
cap/build.sh --check    # front matter, status files, orphan figures, missing
                        # counterparts, stale nav trailers
```

`--check` enforces the editorial rules mechanically where it can: every chapter
has front matter and a `Sources` section; every `img/` file is referenced; every
reference to a number resolves to a row in Appendix D; no chapter tagged
`shipped` cites a source whose own heading says "not built".

### One form: markdown by chapter, in git

The author's decision, and it is a short list:

| Form | Where |
|---|---|
| **Markdown, one file per chapter** | this repository, and nowhere else |

No web book, no single-page HTML, no PDF, nothing joined. An earlier draft of
this plan had all four and named hosts for them; they are dropped. The book is
read where it is written.

That settles three things which were open:

1. **`book.md` and `partN.md` are indexes, not copies.** `book.md` is a list
   of the five parts. `partN.md` is a list of that part's chapters, with the
   production columns the build derives - written or stub, examples built of
   referenced, figures drawn of referenced, a sources section, a counterpart
   in the other edition. Neither holds a sentence of prose, not even a part
   annotation, which stays on its part page. So there is no second copy of
   anything to keep correct, and both are committed, because a reader arriving
   at the repository needs somewhere to start.
2. **Every link is a relative path to a `.md` file.**
   `20-zones-tiers-and-the-shape-as-data.md` between siblings, `00-part.md` up
   to a part page, `../PLAN.md` out of a part directory, `p1/01-…md` down from
   an index. It is the only link form that works in a git view and in an
   editor; a host-absolute permalink needs a host. `build.py` generates the
   nav trailers and both indexes this way, and the 206 hand-written absolute
   links in the chapters were converted on 2026-11-29.
3. **The reading layout is no longer part of the plan.** `_layouts/book.html`,
   `assets/css/book.css` and `assets/js/book.js` were written for the web
   book. They stay in the repository as site furniture, and nothing in the
   book depends on them.

The `permalink`, `layout` and `sidebar` lines in the chapters' front matter
stay where they are. They are inert now, and removing them would touch every
file for no reading benefit; `build.py` reads `kind`, `part`, `chapter`,
`title`, `short_title` and `order`, and the nav trailer and the indexes are
built from those.

---

## 8. Order of work

1. **Part 1** end to end - prose, examples, figures - and published. It is the
   book `cap.md` already promises, it has the most source material, and it is
   the part that has to be right.
2. **Part 2** next, on the author's instruction of 2026-12-01, which renumbered
   SGE from Part 4 to Part 2 and put it next in the writing order. It is the
   most self-contained of the four remaining parts, its examples already exist,
   and it is the part a reader evaluating the product reaches for second. Its
   dependency - Part 1's vocabulary - is satisfied.
3. **Part 4**, which the instruction of 2026-11-30 had put first among the four
   remaining parts, on the grounds that its source material is the most
   complete of them. The instruction of 2026-12-01 superseded that, and the
   schema argument is now written before what is built on top of it.
4. **Part 3**, once the disclosure boundary in R4 is confirmed and the LABAC
   design has moved further.
5. **Part 5** last: it changes fastest, and its screenshots should be of the
   shipped UI, not the one being designed.

Each part is finished before the next is started - steps 2, 3 and 4 complete
for that part, not step 2 across all five. The author's instruction, and it is
also the only order in which the figure and example work can reuse what the
prose settled.

Within a part: chapters in order, because each assumes its predecessors.
Appendices D (the numbers) and A (the glossary) grow with every chapter rather
than being written at the end.

---

## 9. Open questions for the author

1. **Disclosure boundary** (R4) - may Part 3 name internal identifiers and
   module letters, or stay at mechanism level? The plan assumes mechanism plus
   public identifiers.
2. **Competitor comparisons** - `cap.md` §5 carries a comparison table
   (Citus, Greenplum, CockroachDB, YugabyteDB, Spanner). Keep it, with every
   row sourced to public documentation, or drop it? R5 currently restricts it.
3. **The 2021 pitch** - `dbinvent.github.io/old_pitch.md` and the roadmap it
   set out would make a strong closing chapter for Part 1 ("what shipped since
   the first pitch") if it may be quoted.
4. **Licence** of the book text itself, and whether `cap/` should carry its own
   `LICENSE`.
5. **How the chapter files reach `docs.dbinvent.com`** (§7) - does that host
   build from this repository, or is the content copied into its own? The
   difference decides where `_layouts/book.html` and the two asset files live
   and who runs the build. The plan assumes the host builds from these files,
   because that is the arrangement in which the front matter stays the only
   index.
6. **Do `partN.md` and `book.md` stop being committed here, or stop being
   generated here?** §7 says they become artifacts. The narrow reading is that
   `build.py` writes them to an ignored directory; the wide one is that this
   repository stops containing a joined document in any form, including the
   part indexes, because the web book's sidebar is built from front matter and
   needs no index file. The plan assumes the narrow reading, since `--check`
   and the nav trailers currently resolve against `partN.md`.
7. **Does `apt.dbinvent.com/paks/` keep every build or only the current one?**
   A PDF is a snapshot, so a reader who cites page 240 of one is citing a
   particular build. Keeping dated copies costs disk and answers that; keeping
   one copy does not.

Answered:

- **Part files** - generated `partN.md` from `pN/*.md`, chapters as the unit of
  work. Decided before step 2 started. Revised 2026-11-28: `partN.md` holds a
  list of links to the part's chapters and no prose at all, and the only joined
  document is `book.md`, which exists for HTML and PDF conversion. Per-part
  joined files were built and then removed the same day - they stored the prose
  a third time to serve one link in the top bar.
- **Order of work** - Part 1 first, then 4, 2, 3, 5 (§8).
- **The evidence tables are not book content** - decided 2026-11-29. Every
  chapter's `## Status` table moved to `pN/NN_status.md` beside it, in both
  editions, 202 files; `published: false`, linked from no chapter, and outside
  the `[0-9][0-9]-*.md` chapter glob so the build ignores them. The R2 rule is
  unchanged: a tag that could mislead a reader is still carried in the
  sentence. The front-matter `status:` tag went with them, because the part
  index now derives production state from the files - written or stub,
  examples written / tested / total, figures drawn of referenced, a sources
  section, a counterpart in the other edition - and a derived column cannot go
  stale. The tag it replaced read `mixed` on 29 of part 1's 30 chapters, which
  is a column with one value. `--check` now requires a status file per chapter
  and refuses a chapter that grows a `## Status` section back or links to its
  own status file.
- **Distribution** - decided 2026-11-29, and narrowed the same day (§7).
  **Markdown by chapter in this repository is the only form the book takes.**
  The web book at `docs.dbinvent.com`, the single joined HTML file and the PDF
  at `apt.dbinvent.com/paks/` are all dropped, as EPUB already was. What
  follows from it: `book.md` is a list of the parts and `partN.md` a list of
  its chapters, neither carrying prose; every link in the book is a relative
  `.md` path, because there is no host for an absolute one; and the reading
  layout under `_layouts/` and `assets/` is no longer part of the plan.
- **Language** - both editions, English and Russian, written in step with each
  other. The rule is R8; the Russian edition lives in `cap/ru/`. Russian is a
  written edition, not a translation pass over a finished English book, which
  means a chapter is produced in both languages before the next chapter starts.
  Changing this to Russian-first, or to Russian-only, only changes the order
  within a chapter - the layout and the build already support either.
