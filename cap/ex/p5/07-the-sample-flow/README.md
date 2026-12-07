# 07-the-sample-flow - an order approval as an OpenFlow document, and nothing to run it

**Class: Illustrative** - the document below is the whole content of
`src/nocode/flow.rs` at `f1f521f` (`yui` 0.4.1, MIT), a sample in the
file's comment and no code. Nothing executes it; no output exists to show.
**Requires:** nothing can run it today: no executor exists in `yui` or
elsewhere in YT.

**Chapter:** 5.07, *No-code forms and flows: choosing a base*
**Supports:** the section *Flows: OpenFlow as the format, the executor
`yui`'s own* - the step kinds, the approval step's controls, and the
statement that the sample is all there is.

## What it shows

The sample, as the file carries it (its `//!` markers removed; the
`...` are the file's own):

```yaml
summary: Order approval
description: ...
schema: {}                      # the inputs, a JSON Schema
value:
  modules:
    - id: check
      value: {type: rawscript, language: postgresql, content: "select ...", input_transforms: {}}
    - id: approve
      value: {type: identity}
      suspend: {required_events: 2, timeout: 86400, user_groups_required: {type: static, value: [finance]},
                self_approval_disabled: true, resume_form: {schema: {}}}
    - id: route
      value:
        type: branchone
        branches: [{expr: "flow_input.amount > 1000", modules: [...]}]
        default: [...]
  failure_module: {id: failure, value: {type: rawscript, language: python3, content: "..."}}
```

Read step by step:

| step | OpenFlow kind | what it would do | what YT would run it on (design) |
|---|---|---|---|
| `check` | `rawscript`, `postgresql` | a SQL check | SQL run as the caller's role |
| `approve` | `identity` with `suspend` | wait for two approval events from the group `finance` within 86,400 s, the requester's own not counted | the etcd server's approval gate |
| `route` | `branchone` | the first branch whose expression holds - an amount over 1000 - else the default | the executor |
| `failure` | `rawscript`, `python3` | run when a step fails | `rppd` |

The right-hand column is the plan's mapping, not code.

## What to look for

- **The approval is a step with numbers.** Two events, one group, a day, no
  self-approval: an approval written as data, which chapter 11 takes up.
- **Four kinds in one document.** A script in two languages, a suspend and
  a branch - each a module kind that an executor has to implement.

## What it cannot show

- **A run.** There is no executor, no run view and no inbox; the tables a
  run would be kept in are declared in `src/nocode/yt_nc.yaml` and deployed
  by a module that is not compiled.
- **BPMN.** The translation to and from BPMN is design only; nothing of it
  is in the tree.

## Source

`src/nocode/flow.rs` and `src/nocode/yt_nc.yaml` (`yui`, MIT, at
`f1f521f`); OpenFlow is Windmill's published flow format, named and not
read for this README.
