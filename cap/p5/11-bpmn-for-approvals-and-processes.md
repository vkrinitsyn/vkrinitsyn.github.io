---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "11"
order: 511
title: "BPMN for approvals and processes"
permalink: /cap/5/11-bpmn-for-approvals-and-processes/
---

# 11. BPMN for approvals and processes

> An approval is the most common thing an operator console is asked to add,
> and the easiest to add badly: a button that sets a status. `yui`'s plan
> treats it instead as a step in a process - it waits for a number of people
> of the right groups, refuses the requester's own vote, can be vetoed and
> overridden, ends at a deadline - and treats BPMN as the format such
> processes are drawn and exchanged in, not a thing to execute. This chapter
> states plainly that none of it runs in `yui` today, and then sets out the
> model the plan commits to, so a reader can tell a design that holds
> together from one that does not. The reader should finish able to say what
> an approval step is in `yui`'s plan, what the six actions mean, what BPMN
> would and would not be used for, and what record a sign-off leaves.

## What runs today: nothing

Nothing of approvals or processes runs in `yui` 0.4.1. There is no flow
executor, no approval step, no BPMN import or export, no editor, no run view
and no inbox. What the repository holds is a plan, a sample document and the
declarations of the tables a run would write. `yui`'s own suite plan lists
approvals among the things "not built in yui yet", with no suite until they
are. **Not built**.

The reasons are dependencies, not neglect. An approval step needs the etcd
server's approval gate, which YT does not yet build in, because it needs the
etcd server's authentication adopted in the cluster first; and it needs a
flow executor, planned for `rppd`. Both are outside `yui` (chapter 08's P4
and P5).

## An approval is a step, not a button

In the plan an approval is a step of a flow that suspends until enough of the
right people have acted. The sample flow in `src/nocode/flow.rs` - an OpenFlow
document, the format chapter 07 chose - shows the shape, abbreviated here:

```yaml
summary: Order approval
schema: {}                      # the inputs, a JSON Schema
value:
  modules:
    - id: check
      value: {type: rawscript, language: postgresql, content: "select ..."}
    - id: approve
      value: {type: identity}
      suspend: {required_events: 2, timeout: 86400,
                user_groups_required: {type: static, value: [finance]},
                self_approval_disabled: true, resume_form: {schema: {}}}
    - id: route
      value:
        type: branchone
        branches: [{expr: "flow_input.amount > 1000", modules: [...]}]
        default: [...]
```

The approval step is the second module: it does nothing itself and suspends
until two events from members of `finance`, within a day, with the person who
started the flow refused as an approver, and with a form - itself a form
document - for what an approver fills in. The branch after it routes on the
input. **Design**; the sample is the whole of `flow.rs`.

Each part of a step answers a question a button cannot:

| the step says | so that |
|---|---|
| how many events | two of three approvers, not the first to click |
| which groups | the approvers are named by `signon` role, not by whoever sees the page |
| self-approval refused | the requester cannot approve their own request |
| a timeout | a request does not wait forever; a deadline can escalate |
| a resume form | what an approver records is a form row, validated like any other |

## Six actions, one scale

The plan uses one scale of six actions for every step, each level including
the ones below it:

| level | action |
|---|---|
| 1 | view |
| 2 | comment |
| 3 | recommend |
| 4 | approve |
| 5 | veto |
| 6 | override a veto |

Four rules make it more than a list. To approve is only to approve: saying no
takes the veto's level. A veto blocks every approval and ends the voting: the
step's count is void and the step ends vetoed. An override of a veto opens
the voting again, with the count from zero. And level 0, the default, denies
everything. A level is an attribute of the account, as a clearance is, so an
account of level 4 can do everything at 4 and under without a rule for each.
**Design**, recorded in `yui`'s TODO.

The scale is fixed, and the interface's job is to apply it, not to extend it:
an interface that offered a seventh action would be defining a rule the gate
does not know. Chapter 12 uses the same six numbers for what a person may do
with a form's rows.

*Example: `ex/p5/11-a-step-that-counts/`.*

<figure>
<img src="/cap/img/p5-11-approval-step.svg" alt="the six-action scale beside an approval step's states - waiting with a count, approved, vetoed, past the deadline - and the events that move it, with where each part would live">
<figcaption><b>Figure 5.11.1.</b>
An approval step as the plan describes it: the scale that decides who may
act, the step's states and the events between them, and the component each
part would live in. All of it is design.
</figcaption>
</figure>

## Where the gate is, and what an entry carries

An approval step's waiting is the etcd server's approval gate: a message that
waits in a queue until it has the needed votes, each vote's right decided by
the voter's level in `signon`. The plan adds, per step, a gate of its own -
one queue per flow step - whose required count comes from the step, whose
candidate groups become `signon` access entries at the approve level, and
whose deadline and escalation are an `rppd` scheduled job. Self-approval
refused is an addition to the gate itself. **Design**.

Every entry on such a queue is to be signed, with a header like a JWT or a
DPoP proof: who put it, their groups, the flow and step, issue and expiry
times, an id against replay, and a hash of the payload. A worker or a watcher
verifies it and takes only the events of its groups; an entry unsigned or not
verified is refused. It is the proof of chapter 10 applied to a queue rather
than to a request. **Design**, recorded in `yui`'s TODO.

## BPMN: drawn and exchanged, not executed

BPMN 2.0 is what process tools read and what people who model approvals
draw. The plan uses it for exactly that, in both directions, over the subset
that maps onto a flow:

| BPMN | becomes |
|---|---|
| user task | an approval step, or a form step; its candidate groups and completion count become the step's groups and count |
| service task, script task | a script step |
| exclusive gateway | a branch that takes the first match |
| parallel gateway | a branch that takes all |
| sub-process | a sub-flow |
| timer, including a boundary timer | a sleep, or a step's deadline |
| sequence flow | the order of steps |

A file from another tool comes in as a flow; a flow goes out as BPMN for
those tools. An element outside the subset is refused by name, so a process
that cannot be run is never imported as one that silently does less. A user
task's form, in the form-js JSON some modelers write, is converted to a form
document. **Design** - phase P8, which depends on approval steps and on the
flow pages.

No BPMN engine is planned. An engine is a large service; YT needs the subset,
and the flow executor already runs what the subset maps to. The process is the
OpenFlow document; the diagram is a projection of it.

## Editing a process

How a person edits a process in `yui` is an open decision: a third-party
BPMN modeler embedded in the page, or `yui`'s own step editor that reads and
writes BPMN. The first raises a licence question the plan records as unread -
what shipping that modeler inside `yui` would require - and the second is more
code. Either way the pages are a flow editor, a run view showing where each
instance is, and a my-tasks inbox where an approver approves, vetoes with a
reason or fills the resume form. A step reaches a person by `signon`'s
notification templates, with a signed link back to the step. **Design** -
phases P7 and P8; decision D9 open.

## The record a sign-off leaves

Each approval or veto is to be a row of `yt_nc_signoff` in the cluster's
database: the run, the step, the account, the action, the reason, the time,
and a hash of what was signed. The table is declared in `src/nocode/yt_nc.yaml`
beside `yt_nc_run` and `yt_nc_step`. Because it is a table of the cluster, a
sign-off replicates and survives a node's loss like any row, and the hash ties
it to the exact content that was approved. **Design**, with the declaration
**in the tree**. Chapter 13 takes the record up as a whole.

*Example: `ex/p5/11-the-signoff-table/`.*

## Where the argument fails

**Nothing runs.** Every row of this chapter is design or a declaration.

**The critical path is in other repositories.** The gate needs the etcd
server's authentication adopted by the cluster; the executor needs `rppd`.
`yui` cannot ship approvals alone.

**The editor is undecided, and so is a licence.** D9 and the modeler's terms
are open.

**The format's own terms are unconfirmed.** The plan records as open whether
YT may call its flow format compatible with OpenFlow, pending a reading of the
specification's licence.

**The scale is in a TODO.** The six actions and their rules are the owner's
notes in `yui`'s TODO, not a specification with tests.

## What follows

Chapter 12 is the same six levels applied to a form's rows and fields, and
where `yui` decides them. Chapter 13 is the record - what exists, and what a
sign-off would add.

## Examples

Nothing of this chapter runs, so neither example is verified. One is
**simulated**: a program run on the machine this book was written on that
plays the plan's rules out on one request, and its real output. One is
**illustrative**: the sign-off table's declaration, read from the source.
`ex/README.md` defines the classes.

- `ex/p5/11-a-step-that-counts/` - the sample flow's approval step - two
  events from `finance` in a day, the requester refused - with acts on the
  six-action scale answered one by one: a self-approval, an approval under
  the level, a recommendation recorded and not counted, a veto from outside
  the groups and one from inside, an override that reopens the count, an
  approval, a view at level 0, and a second step that runs past its
  deadline. It marks the two choices that are the model's and not the
  plan's.
- `ex/p5/11-the-signoff-table/` - the columns `yt_nc_signoff` is declared
  with, and its neighbours. It marks that the declared actions are five of
  the six and that nothing writes the table.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `TODO.md` §[flows] (the step, the signed queue entry, the action scale and
  its rules, the pages, notification).
- `nocode.md` §1 (the etcd server's gate: one gate per message), §4.1, §4.3
  (the BPMN subset), §5 R5, §6.2 (P4-P8), §6.4 (D9), §7 (Q1, Q2).
- `src/nocode/flow.rs` (the sample); `src/nocode/yt_nc.yaml` (`yt_nc_run`,
  `yt_nc_step`, `yt_nc_signoff`).
- `arch.md` §6; `tasks.md` "Waiting" (P4-P8).
- `tests/SUITES.md` - "Not built in yui yet" (Flows, Approvals).

External: OMG BPMN 2.0 specification (the element names); Windmill's OpenFlow
documentation (the suspend step's fields).

<!-- nav -->
*[&larr; 5.10 JWT against DPoP](10-jwt-against-dpop.md) &middot; [up: Part 5](00-part.md) &middot; [5.12 LABAC in the interface &rarr;](12-labac-in-the-interface.md)*
<!-- /nav -->
