---
published: false
---

# 5.11 BPMN for approvals and processes - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| No executor, approval step, BPMN import/export, editor, run view or inbox in `yui` 0.4.1 | **not built** - `tests/SUITES.md` "Not built in yui yet" (Flows, Approvals); no such code in `src/` or `web/src/` |
| The repository holds a plan, a sample, table declarations | **in the tree** - `nocode.md`, `TODO.md` [flows], `src/nocode/flow.rs`, `src/nocode/yt_nc.yaml` |
| The gate needs etcd auth adopted in the cluster; the executor is planned for `rppd` | **design** - `nocode.md` §1, §6.1, §6.2 (P4, P5); `tasks.md` "Waiting" |
| The sample flow's content | **in the tree** - `flow.rs` doc comment (quoted abbreviated) |
| What each part of a step answers (table) | **derived** - the book's reading of the sample's fields against `TODO.md` [flows] |
| Six actions, levels 1-6; approve only approves; disapproval is a veto; a veto voids and ends; an override reopens from zero; 0 denies; hierarchical; level as an account attribute | **design** - `TODO.md` [flows] (owner's notes, summarised) |
| The interface may not add an action | **derived** - the book's rule |
| One gate per step, count from the step, groups as `signon` entries at approve, deadline by `rppd` cron, self-approval refused added to the gate | **design** - `nocode.md` §5 R5, §6.2 P6, §6.5 |
| Queue entries signed: who, groups, flow and step, times, replay id, payload hash; unsigned refused | **design** - `TODO.md` [flows] |
| BPMN subset mapping table; refused by name; form-js to a form document | **design** - `nocode.md` §4.3, §6.2 P8 |
| No BPMN engine; a large service; the subset suffices | **design** - `nocode.md` §3 "Complexity", §4.3 |
| Editor undecided (D9); the modeler's licence unread; pages: editor, run view, inbox; notification with a signed link | **design** - `nocode.md` §6.4 D9, §7 Q2; `TODO.md` [flows]; P7 |
| `yt_nc_signoff` columns: id, run, step, account, action, reason, at, hash | **in the tree** - `yt_nc.yaml` |
| OpenFlow-compatibility pending the spec's licence | **design** - `nocode.md` §7 Q1 |

## Notes for the editor

- Scope: the outline leans on `etcd/agent.md`, `etcd/approval.md`,
  `signon/README.md` and a demo in `dbinvent-infogr` - other repositories.
  Dropped as their internals: section 2's key layout (`/approval/{queue}`,
  `{need, alias}`), section 4's demo caption check, section 11 (provider
  groups become levels in three tables - `signon`), section 12 (the demo's
  recording). Kept from `yui`'s side: the plan, the sample, the tables, the
  scale as `yui`'s TODO records it. The chapter is short because `yui` has no
  approval code; this is the evidence, not a gap to fill.
- Section 10's "the state key is not the record" (the etcd gate deletes its
  record on success) is `etcd` behaviour; left to ch13 at most, and there only
  as `yui`'s plan states it.
- Owner of the approval scale for the part: this chapter (per the part
  outline's overlap note); ch12 refers to it.
- Open items: D9; Q1 and Q2 licence readings; P4 and P5 in other
  repositories.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/11-a-step-that-counts/` - `model.py`, the step's rules played out, run 2026-12-06 | **Simulated** example - evidence about the design's coherence; the rules stay **design**. Two choices are the model's: veto and override taken only from the step's groups; a missed deadline reported, not escalated |
| `ex/p5/11-the-signoff-table/` - `yt_nc_signoff` as declared | **Illustrative** example; **in the tree** - `src/nocode/yt_nc.yaml` at `f1f521f` |
| Figure 5.11.1 `img/p5-11-approval-step.svg` | **design** throughout; the step's numbers from `src/nocode/flow.rs` (in the tree, a sample) |

Open (steps 3 and 4):

- The declared `action` values are approval, veto, override,
  recommendation and comment (`yt_nc.yaml`); the chapter's sign-off section
  says "each approval or veto". Consistent; no correction.
- The plan does not say whether a veto must come from the step's groups;
  the model assumes it does and says so.
