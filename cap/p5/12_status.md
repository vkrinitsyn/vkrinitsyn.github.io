---
published: false
---

# 5.12 LABAC in the interface - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`. "In the tree" = in
`f1f521f`, not compiled into 0.4.1.

| Claim | Status |
|---|---|
| 0.4.1 decides by group and cluster per route; nothing by row or field | **shipped** - `config.rs` `expect`; the handlers' guards; **tested** - S3 (8 tests) |
| `signon` built without `labac`; with `--sso` roles become a group, levels unread | **shipped** - `Cargo.toml` line 29 (`oauth`, `cloudflare-email`, `jwt-aws-lc`); `sso.rs` `group_of` |
| Two callers: LABAC (`--sso`, `signon`'s level on kind and id) and Role (5 writer, 1 reader) | **in the tree** - `access.rs` `Caller`, `rights`; `api.rs` doc (Role `may_write` = Oper of the cluster) |
| Resource kinds `table`, `function`, `config`, `nocode`; ids `<db>.<schema>.<name>` / `config.<module>`; to be checked against the cluster's resources | **in the tree** - `access.rs` `KIND_*` and their doc ("check before applying"); `model.rs` `Base::resource_id` |
| Default action levels 1-5; overridable; function forms select and insert; no soft delete without its column | **in the tree** - `model.rs` `FormDoc::action_level` and its unit test; `access.rs` `rights` |
| LABAC gets actions its level reaches; Role writer all, reader select | **in the tree** - `rights` |
| One scale with ch11's approval actions (1-6) | **design** - `TODO.md` [flows] (approval scale), `arch.md` §4.2 (`access` levels); the identity of the two scales is **derived** (Part 3 owns the scale) |
| Row rule: predicate `"<col>" = ANY($n)` or `FALSE`, appended to every runner statement; Role no row rule | **in the tree** - `access.rs` `row_filter` and module doc; `runner.rs` module doc |
| D2: `yui` applies the predicate; group 3 would compare with the proxy row by row | **design** - `nocode.md` §6.4 D2, `arch.md` §8; `tests/SUITES.md` group 3 note; suite **not built** |
| Field `level` and `below` (read only default); `hidden`, `readonly` for all | **in the tree** - `rights`; `model.rs` `Below`, field options |
| Encrypted `reveal` by level; decrypted on the server | **in the tree** - `cells.rs` module doc |
| D8: field levels in the form, checked by `yui`; `signon` has no column rule | **design** - `nocode.md` §5 R4, §6.4 D8; `arch.md` §8 |
| The page draws from the rights; every write re-checked (action, refused fields, cluster settings, row filter); a refused field refuses the whole write | **in the tree** - `access.rs` `refused_fields`; `runner.rs` module doc |
| Who edits a form: LABAC `update` on `nocode` at the path; Role may write | **in the tree** - `may_edit_form` |
| The four steps before a level reaches a screen | **in the tree** - `tasks.md` (N1.0 the `labac` feature, N2.6, N2.7), `api.rs` doc ("wired later (task N2.7)"); `tests/SUITES.md` S7c, S17 |
| Form routes build only the Role caller today | **in the tree** - `api.rs` module doc |
| Unit tests of `access.rs` have no recorded run | **open** - not in any read run |

## Notes for the editor

- Scope: the outline draws on `signon`'s LABAC (`labac::APPROVAL_ACTIONS`,
  `Why`, subject versions, `GET /labac/token`) and `ytproxy`. Dropped as
  their internals: sections 3 (the decision at the connection - `ytproxy`),
  6 (a hidden parent denies - `signon`), 8 (asking for less than you hold),
  9 (subject versions and stale tokens), 10 (a key not built), 11 (`Why` as
  explanation) except as `yui` would use them. Kept: 1 (two access systems,
  now as group vs level), 2 (what the interface knows - in ch09), 4, 5, 7,
  12, 13, rewritten around `src/nocode/access.rs`, which the outline predates
  ("vue-plan.md contains no LABAC item" - the code now has the module).
- Outline correction: the part outline said this chapter had "no interface to
  describe"; there is now an access module in the tree, not compiled.
- Open items: the `labac` feature, the LABAC caller (N2.7), S7c and S17 all
  pending; whether the resource kinds match the cluster's.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/12-a-group-per-route/` - the five groups' reach | **Verified** example; **tested** - lab run, `target/suites/s3.log` (8 passed), with S12 `b1`, S14 `e1`, S16 `a1` |
| `ex/p5/12-the-rights-of-a-caller/` - a document's rights for two Role callers | **Illustrative** example; **in the tree** - `src/nocode/access.rs` and its unit tests at `f1f521f`, not compiled, no run read |
| Figure 5.12.1 `img/p5-12-role-matrix.svg` | **tested** - S2, S3, S8, S12, S14, S16 as each row names; the rows regroup chapter 09's table |
| Figure 5.12.2 `img/p5-12-hide-and-decide.svg` | **in the tree** - `access.rs`, `runner.rs`; the warn box **shipped** (`Cargo.toml` features) and **in the tree** (`tasks.md`) |
| signon up to 1.2 has no column-level rule; 1.3.0 has one | **in the tree** - `signon/src/labac_data.rs`; `release-notes/1.3.0.md` ("Not published yet") |
| yui 0.5.0: a column the person may not read is hidden and never read (page, sort, single row), a key naming it refused; read-not-update read only; actions follow the columns; insert per column, a request naming another refused whole | **in the tree** - `ytcluster_ui/src/nocode/access.rs` `with_columns`, `TreeColumns`, `refused_insert`; `src/nocode/runner.rs` `read_list`, `key_where`; `release-notes/0.5.0.md` §Column level |
| A form-document level stands beside it; the stricter decides | **in the tree** - `with_columns` adds to the form's `hidden`/`readonly`, never removes a form's own |
| 309 unit tests passed 2026-12-09; S17p's column case passed once 2026-12-08 | **in the tree** - `cargo test` in `ytcluster_ui`, 309 passed (session run); `tests/SUITES.md` S17p PASS 2026-12-08 19:27 CST (2 passed) |
| Limit: a column inserted and not updated shows read only on a new row | **in the tree** - `TreeColumns.readonly` comment in `access.rs` (one read-only flag in the form schema) |

Open (steps 3 and 4):

- `/c/c/{cid}` of a deleted cluster answers 400 "no such cluster" (S3
  `c1`), not 404; consistent with the suite notes' low finding that an
  unknown job or diff answers 500. Not a claim of this chapter; noted.
