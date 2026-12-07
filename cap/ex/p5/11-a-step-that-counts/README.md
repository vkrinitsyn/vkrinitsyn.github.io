# 11-a-step-that-counts - an approval step's rules, played out on one request

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no database, no `yui` and no gate. It models the
approval step as chapter 5.11 describes the plan - which is **design**:
nothing of it exists in `yui` 0.4.1 or in YT. It was run on the authoring
machine on 2026-12-06, and the output shown is its real output. It is
evidence about whether the plan's rules hold together, not about any code.
**Requires:** Python 3 and its standard library. Run here with Python
3.11.4 on Windows.

**Chapter:** 5.11, *BPMN for approvals and processes*
**Supports:** the sections *An approval is a step, not a button* - the
count, the groups, self-approval refused, the deadline - and *Six actions,
one scale* - approve is only approve, a veto voids the count and ends the
step, an override reopens it from zero, level 0 denies everything.

## What it shows

One step as the sample flow's `approve` module states it: two approve
events from members of `finance` within 86,400 s, the requester's own vote
refused. Then a sequence of acts by people with levels on the six-step
scale, each answered by the rule that decides it, and a second step that
nobody acts on in time.

The people, their groups and levels, and the order of events are this
program's own. Two choices are the model's and not the plan's: a veto and
an override are taken only from members of the step's groups, as an
approval is; and a step past its deadline is reported as such, where the
plan has a scheduled job escalate it.

## The run

```
$ python model.py
a step: 2 approve events from 'finance' within 86400 s; the requester may not approve
t=    10  rita   approve   -> refused: the requester's own vote
t=    20  sam    approve   -> refused: level 3 is under 4
t=    30  sam    recommend -> recorded, not counted
t=    40  ann    approve   -> counted, 1 of 2
t=    50  vic    veto      -> refused: in none of ['finance']
t=    60  vic    veto      -> vetoed (no budget): the count is void, the step ends
t=    70  ben    approve   -> refused: the step is vetoed
t=    80  olga   override  -> the voting opens again, count 0 of 2
t=    90  ann    approve   -> counted, 1 of 2
t=   100  ben    approve   -> counted, 2 of 2: approved
t=   110  zed    view      -> refused: level 0 is under 1
the step ends: approved
a second step, nobody acting in time:
t= 86401  ann    approve   -> refused: the step is past its deadline
the step ends: past its deadline
```

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **Ann approves twice and counts twice.** Her first approval was voided by
  the veto; after the override the count starts from zero, so her second
  approval is a new event, not a duplicate.
- **A recommendation is not half an approval.** Sam's level 3 lets him
  recommend; it is recorded and not counted.
- **The requester is refused by rule, not by level.** Rita has the level to
  approve and is still refused.
- **Nothing is a button.** Every outcome is a rule applied to an event; no
  act sets the step's state directly except through those rules.

## What it cannot show

- **The gate.** The plan puts the waiting in the etcd server's approval
  gate, one queue per step, with signed entries; none of that is modelled.
- **A sign-off's record.** The plan's `yt_nc_signoff` row - account,
  action, reason, time, a hash of what was signed - is not written here.
- **BPMN.** No BPMN file exists in any source to import; none is invented.

## Source

The rules are chapter 5.11's account of the plan, whose sources the chapter
cites; the step's numbers are the sample
in `src/nocode/flow.rs` (`yui`, MIT, at `f1f521f`). The program and its
output are this directory's own.
