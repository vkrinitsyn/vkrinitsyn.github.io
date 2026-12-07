# 11-the-signoff-table - the row a sign-off would leave, as declared

**Class: Illustrative** - read from `src/nocode/yt_nc.yaml` at `f1f521f`
(`yui` 0.4.1, MIT), the `schema_guard` declaration of the no-code tables.
Nothing writes these tables in 0.4.1; no output is shown.
**Requires:** to make the tables: `schema_guard` (or `sge`) against a
cluster database, with `$SCHEMA` set. Nothing yet writes rows to them.

**Chapter:** 5.11, *BPMN for approvals and processes*
**Supports:** the section *The record a sign-off leaves* - a sign-off as a
row of the cluster, with the account, the action, the reason, the time and
a hash of what was signed.

## What it shows

`yt_nc_signoff`, its columns as the declaration describes them:

| column | type | description, as declared |
|---|---|---|
| `id` | `uuid` | unique identifier for the signoff |
| `run_id` | `uuid` | the run this signoff relates to |
| `step_id` | `text` | the step this signoff relates to |
| `account` | `uuid` | the account that made this signoff |
| `action` | `text` | the signoff action: approval, veto, override, recommendation or comment |
| `reason` | `text` | the reason for this signoff action |
| `at` | `timestamptz` | when this signoff was made |
| `hash` | `text` | SHA-256 hex hash of what was signed |

Its neighbours in the same file: `yt_nc_run`, a flow's instance, and
`yt_nc_step`, each step's attempt with its state, result, error and times.
The table's own description: "An approval, veto, override, recommendation
or comment on a step."

## What to look for

- **Five of the six actions.** The declared actions are approval, veto,
  override, recommendation and comment; view, the scale's first level,
  leaves no row.
- **The hash.** A sign-off names what it signed by its SHA-256, so the row
  can be held to the exact content approved.
- **A row of the cluster.** Declared in the cluster's database, so it would
  replicate like any table - the plan's point, with no run behind it.

## What it cannot show

- **A row.** No sign-off exists to show.
- **What is hashed.** The declaration says "what was signed"; no code in
  the tree computes it.

## Source

`src/nocode/yt_nc.yaml` (`yt_nc_signoff`, `yt_nc_run`, `yt_nc_step`) -
`yui`, MIT, at `f1f521f`.
