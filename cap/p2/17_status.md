---
published: false
---

# 2.17 Verified, and not built - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

Opened by the figures pass of 2026-12-02, which re-verified the chapter's claims
about tests and continuous integration against `yt-cluster-lite/tests`, `sge` and
`yt-cluster` as they stand. The table below is that pass's own scope: the test
and CI claims, the five figures, and the claims the figures draw. *The rest of
the chapter's per-claim tags are still to be written.* Rows marked CORRECTION
replace a reading the chapter was written on; rows marked ANSWERED close a line
the chapter's *To verify before publication* trailer used to carry.

| Claim | Status |
|---|---|
| The evidence comes from four estates, gated four different ways | **shipped** - `yt-cluster-lite/tests/nightly/nightly.sh` with `nightly/results.yaml` and `nightly/coverage.md` for the first three, `sge/.github/workflows/` for the fourth. Figure 2.17.2 draws exactly these |
| The five topology suites at 308, 368, 473, 408 and 347 checks; `lxc` at 99; `migrate` at 145 | **shipped** - `results.yaml`, run `20261130-040041`, read again by this pass and unchanged. These are the column widths of Figure 2.17.2 |
| `migrate` is exempt from the coverage measurement by name | **shipped**, and `deps` with it - `COV_EXEMPT="migrate deps $JEPSEN_PARTS pgbench-m2m"`, `nightly.sh:240`. `lxc` is not in the list, so it is counted; the figure's badges follow the line, not the prose |
| `coverage.yml` sets no `--fail-under-lines` and says so in its own comment | **shipped** - `sge/.github/workflows/coverage.yml` lines 7 and 8: no gate yet, to be set once it has measured its figure. It measures; nothing is gated on what it measures |
| sge's own end-to-end gate - `e2e.yml` and `e2e/run.sh`, the built `sge`, `sge-sqlite` and `sge-mysql` on real databases in Docker, every example as step E1, a three-node cluster, `sge diff`, and a gate at 85% of the lines | **shipped** in `sge` 2.6.0 and passed on the release push, run `46928947673`. **Updated for 2.6.0**: the chapter now says the estate is gated by it; the figure keeps the box dashed and its label reads in 2.6.0, runs in CI |
| The sixteen example directories are run by `e2e.yml` as step E1 | **tested** - `e2e/run.sh` step E1, run `46928947673`; the other six workflows - apt, audit, coverage, sbom, scout, trivy - invoke neither `test.sh` nor `test-all.sh`. **Updated for 2.6.0** |
| `38_sge_worker.sh` carries 155 labelled assertions | CORRECTION. 155 is the count of *distinct* labels; the file has 157 `ok` and `check` call sites, because `W27c` and `W27e` each appear twice. **derived** here, counted over every call site in `yt-cluster-lite/tests/topology/38_sge_worker.sh`. Figure 2.17.3's footer is this sentence |
| The twenty-seven per-group label counts Figure 2.17.3 draws | **derived** - 2, 4, 7, 8, 3, 4, 2, 7, 4, 4, 11, 4, 3, 7, 3, 4, 2, 9, 7, 4, 3, 3, 10, 4, 11, 13, 12, counted here from the same file. They sum to 155 and match the figure plan's list entry for entry |
| W10 is the only group that argues rather than guards | **shipped** as the file's own header, `38_sge_worker.sh` line 29: the nemeses during one roll with writes going on, and the four assertions at the end. The ten spines of Figure 2.17.3 are the chapter's own grouping, **asserted** |
| `86_schema_block.sh`: five numbered header assertions, ten checks in a run - seven `ok` and three `check` - and 10/10 PASS in the suite's plan | **shipped**, recounted by this pass: header lines 28 to 33, and seven `ok` plus three `check` call sites exactly. **derived** addition for Figure 2.17.4: its part is `PART_3`, which is the nightly's `topology-3` and holds sixteen scripts, so its published figure is 473 |
| `32_schema_change.sh` is held out of the nightly group run on the owner's call of 2026-10-12 | **shipped**, and ANSWERED: the hold stands word for word at `run_a.sh` lines 145 to 147, with the TCP spare's `S7`/`S8` on `n7` named as the condition and a hand-run instruction. Not back in the nightly as of 2026-12-02. Its nine numbered assertions are `S1` to `S9` and its call sites number 24, both recounted |
| `topology-2` holds `38_sge_worker.sh` and one other script | **shipped** - `run_a.sh`'s `PART_2` is exactly `38_sge_worker.sh 39_s3_blob.sh`, so the 368 is one number over two scripts and the roll's share is undrawable. Figure 2.17.4's box C draws that |
| The oracle's three names, the four outcomes, and `UNK` classed before `ERR` | **shipped** - `migrate/verify.py` docstring lines 9 to 12 for lost, phantom and foreign; `migrate/writer.sh` lines 11 to 22 for the outcomes and lines 44 to 51 for the order, with the reason written in the file |
| The arrangement Figure 2.17.5 draws, cell by cell | **derived** from `ex/p2/17-writer-oracle/fixtures`, read for the figure: writer 1 has an `UNK` at seq 11 that landed; writer 2 was told `OK` throughout and is missing seq 7; writer 3 holds its `ERR` row at seq 5 and correctly lacks its `NOC` row at seq 9; writer 4 holds a seq 99; a fifth origin holds two rows with no writer at all. `verify.py` exits 4. The green band is `50_compare.sh`'s order - the cross-node digests first, the judge last |
| Eight tests over the verdict and a ninth over the command line | **shipped**, recounted - `sge/src/dbm_rollout_test.rs` carries eight tests beside one helper, `en()`, and `diff_compares_two_snapshot_files` is in `sge/src/main.rs` |
| The cluster has begun to read the diff file | ANSWERED, and the answer is no. Nothing in `yt-cluster` names `sge diff`, `sge::dbm_rollout::diff` or a snapshot diff, and `sge/rollout.md`'s closing line still lists publishing 2.6.0, which the cluster would build on, among its open items |
| `sge` 2.6.0 has published | **external** - crates.io, `schema_guard` 2.6.0, published 2026-12-02; the `Publish sge` workflow, run `46928949685`. **Updated for 2.6.0** |
| Five figures, at the same five positions in both editions | `cap/img/p2-17-proposition-estates.svg`, `p2-17-four-estates.svg`, `p2-17-one-argues.svg`, `p2-17-five-and-ten.svg`, `p2-17-oracle-three-failures.svg`; each carries the house palette and its dark-mode override, each under 12 K, and none draws a claim the sources do not hold. RENUMBERED against the figure plan, which numbered its entries in a different order: the house rule is to number in order of appearance, so the propositions figure opens the chapter as 2.17.1 and the header-against-run figure is 2.17.4 |
| `schema_guard`'s own end-to-end work | not this chapter's. It makes no test or CI claim about `schema_guard` beyond the schema-level blocks that parse and are acted on by nothing. For the record, checked by this pass: `schema_guard/tests/e2e_evolve.rs` is committed with `postgres_made_changed_in_place_then_nothing_to_do`, `ci.yml` installs `postgresql` in both matrix cells and in the coverage job, and `e2e.yml` builds `--features slog,sqlite,mysql` against a MySQL 8.4 service. That belongs to chapter 2.16; nothing here needed correcting for it |
