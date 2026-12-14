---
published: false
---

# 5.11 BPMN for approvals and processes - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 24 K characters across 14 sections; the sources carry the chapter.

## The sections

1. **The button this chapter refuses**
   An approval is not a UI action: etcd has no approval service, only puts and
   deletes on `/approval/` and a gated queue's producer key (`etcd/agent.md`
   §Approvals table row, line 52), and signon says outright that "what an
   approval is of, and what a veto does, is the caller's" (`signon/README.md`
   §The approval scale) - so the interface has no decision to make and this
   chapter's job is to say what it must model instead.

2. **A gate is not a process: what etcd ships, and what it does not**
   The whole built mechanism is one gate per message - `{"need": 2, "alias":
   "queue"}` at `/approval/{queue}`, votes put at `/approval/{queue}/{key}`,
   release into the queue at the count (`etcd/approval.md` §§The keys, The
   definition); `ytcluster_ui/nocode.md` §1 states the limit in one line: "One
   approval gate per message, not a multi-step flow".

3. **Six levels, and why the interface may not invent a seventh**
   view 1, comment 2, recommend 3, approve 4, veto 5, override 6, each level
   giving its action and every one below (`signon/README.md` §The approval
   scale, `labac::APPROVAL_ACTIONS`); the asymmetries are rules, not omissions
   - an approval is never taken back, to approve is not to veto, a veto drops
   the approvals collected, an override restarts the voting from zero
   (`etcd/approval.md` §Who may what; `ytcluster_ui/TODO.txt` [flows], the
   owner's notes of 2026-11-16 and 2026-11-18).

4. **Nothing of BPMN runs: the status, stated before the design**
   There is no BPMN 2.0 engine, no import of its XML and no flow executor -
   checked and written down as such in `dbinvent-infogr/demos/approvals.md`
   §To know before building it ("BPMN in the caption, checked"), which is why
   its own caption says "BPMN-style" and never "BPMN"; approvals themselves
   are built and tested in etcd 0.25 but **not in YT**, because ytserv does
   not build etcds with `approvals` until etcd `auth` is adopted
   (`etcd/agent.md` §Approvals - not adopted yet; `ytcluster_ui/nocode.md`
   §1).

5. **BPMN as an exchange format, and the subset that maps onto a flow**
   Import and export, not execution: user task to an approval or form step,
   service and script task to a script step, exclusive gateway to branch one,
   parallel gateway to branch all, sub-process to a sub-flow, timer to sleep;
   elements outside the subset refused by name; a user task's form-js JSON
   converted to a form row (`ytcluster_ui/nocode.md` §4.3 and §6.2 phase P8,
   which also adds candidate groups and completion count).

6. **Why there is no BPMN engine here: size, and licences**
   Flowable and Camunda are Java services and a BPMN engine is large, so YT
   needs a subset only (`ytcluster_ui/nocode.md` §3 Complexity); Camunda 8
   moved to the Camunda License 1.0 in 8.6 and bpmn-js and form-js ship under
   the bpmn.io licence, not an SPDX one, known for requiring its watermark to
   stay visible and unread as of 2026-11-25 (`nocode.md` §2 table, §7 Q2) -
   which leaves decision D9 open between bpmn-js in yui and yui's own step
   editor that reads and writes BPMN (`nocode.md` §6.4).

7. **The process is an OpenFlow document; the diagram is a projection of it**
   The stored artifact is OpenFlow (YAML in git, JSON in a row), the executor
   is YT's own in Rust, steps run as Python on rppd and as SQL by the caller's
   role, and an approval step is an etcd gate; BPMN is a second spelling of
   the same document, not the source of truth (`ytcluster_ui/nocode.md` §4.1,
   §6.1 Where the code goes, §6.2 P5).

8. **What a step needs that the gate does not have**
   `ytcluster_ui/nocode.md` §5 R5 lists the absences by name - steps, order,
   branches, deadlines, escalation, groups per step, a self-approval check -
   and assigns each: order and branches to the executor (P5), candidate groups
   to signon ACL entries on the per-step queue `<flow>.<step>`, a timer
   boundary event to a deadline and escalation by rppd cron, and self-approval
   refused to a new check in etcd's `vote()` costed as etcd minor 0.26.0
   (`nocode.md` §6.2 P6, §6.5).

9. **Editor, run view, inbox - and how a step reaches a person**
   The three screens are one line of plan each and none exists: P7 gives "the
   flow editor, run view, my-tasks inbox (approve, veto with a reason, the
   form)" and P8 the BPMN editing (`ytcluster_ui/nocode.md` §6.2), while yui
   today is phase 1 - six views, about 1,400 lines, clusters, stats, sign-in,
   DPoP (`nocode.md` §1; `ytcluster_ui/vue-plan.md` §5, where phases 2-8 are
   Ext JS screens and no phase mentions flows); a step reaches a person
   through signon's notify with a signed resume link (`nocode.md` P6), carried
   by one of signon's five channels or a built-in template whose body can hold
   `{link_url}` (`signon/README.md` §Notifications, §More messengers, by
   template); and the plan contradicts itself about the console -
   `nocode.md`'s head says the no-code UI is yui's web only and "ytctl's TUI
   keeps its own screens and gets none of it" (2026-11-25), while
   `ytcluster_ui/TODO.txt` [flows] (2026-11-16) still prices "TUI: the inbox,
   sign / approve" at 500-800 lines.

10. **The sign-off is a row; the state key is not the record**
    The state at `/approval/{queue}/{key}` is deleted when the message goes
    into the queue or is withdrawn (`etcd/approval.md` §The state) and
    `etcd/agent.md` §Approvals says of it plainly: "it shows, it decides
    nothing" - the durable record is `yt_nc_signoff` (account, time, the hash
    of what was signed), one of five schema_guard tables with a history table
    by R3's own rule (`ytcluster_ui/nocode.md` §6.1), kept in a cluster
    transaction (`ytcluster_ui/TODO.txt` [flows]).

11. **The interface decides nothing: provider groups become levels in three
    tables**
    The whole access configuration an approval screen obeys is data in three
    tables - `labac_rules` mapping an OIDC `groups` claim to an ABAC group,
    `labac_entries` giving a group its level on resource `queue/pay` (or `*`
    for every queue), `labac_actions` holding the scale - set out row by row
    in `dbinvent-infogr/demos/approvals.md` §8 The mapping, in full, with
    `labac::remap` run at each sign-in (`signon/README.md` §Rules and
    §Resources and entries), and the leader, not the client's node, reads the
    account and counts the vote (`etcd/agent.md` §Approvals,
    `route_to_leader`).

12. **What is tested, and what the recorded demo shows**
    Three integration tests against a real signon database - a message waiting
    for its approvals with a veto and an override, a definition and a
    withdrawal with the no-way-around-it refusals, and a follower's votes
    decided by the leader (`etcd/tests/approvals.rs`, run as `cargo test
    --features approvals --test approvals`); the only approval interface that
    exists is a terminal one, the demo program `apv`
    (`yt-cluster-lite/tests/demo/approvals/`, `src/main.rs` 440 lines, on etcds
    0.25 and signon 1.2), scripted scene by scene in
    `dbinvent-infogr/demos/approvals.md`; the end-to-end `nocode/` suite that
    would cover a two-step BPMN process, two of three approving, a veto, an
    override and self-approval refused is phase T, not written
    (`ytcluster_ui/nocode.md` §6.2).

13. **Where the argument fails**
    Concedes: the chapter's title names a format the system does not read; the
    per-message gate cannot express the thesis's "process" and the multi-step
    design is P5-P8 at 32-44 days unbuilt (`nocode.md` §6.2 totals); the
    editor's base cannot be chosen until a licence text is read (Q2, D9); the
    release is at-least-once, so a leader lost between release and record
    delete leaves a complete count whose next approval releases the message
    again, with nothing said about what the screen shows then (`etcd/agent.md`
    §Known gaps [approve]); nothing bounds how many messages wait or their
    size; a revoked role works on for up to 5 s on a node that just checked it
    (`agent.md` §Known gaps [auth]); the TUI inbox conflict above is
    unresolved in the sources; and no number in this chapter is measured,
    because nothing of it runs.

14. **What follows**
    Chapter 12 takes the other half of the same question - what a user may
    see, and why the UI must not be the thing that decides - on Part 3's LABAC
    and `signon/README.md`; the mechanism this chapter kept at arm's length is
    Part 3 chapter 16, and the roadmap position of P5-P8 is chapter 14
    (`cap/PLAN.md` §4 Part 5; `cap/p5/00-part.md`).

## What no source provides

- No BPMN subset specification exists at element level: the sources give one
  six-pair mapping sentence and a phase description, never a list of BPMN 2.0
  element names in and out, no reference to BPMN20.xsd elements beyond the
  names in nocode.md §4.3/P8, and no example BPMN XML anywhere in any repo.
- No worked round trip: no BPMN file exported from Camunda or Flowable is
  shown imported, and no flow is shown exported as BPMN. The chapter cannot
  demonstrate the exchange it describes.
- No interface artifact for approvals: no wireframe, screenshot, route list or
  JSON shape for the flow editor, run view or my-tasks inbox. vue-plan.md §6
  documents JSON shapes for phase 1 only, and ytcluster_ui/locales was not
  checked for approval vocabulary.
- The bpmn.io licence text was never fetched (nocode.md §7 Q2 says so), so
  decision D9 - bpmn-js in yui against yui's own step editor - cannot be
  resolved, priced or even fairly described.
- No DDL for yt_nc_flow, yt_nc_run, yt_nc_step or yt_nc_signoff: nocode.md
  §6.1 names the tables and their intent, nothing gives columns, types or the
  history table's shape.
- Nothing measured, anywhere: no timing, no step count a flow can hold, no
  vote latency through the leader, no size of a waiting message. Correct,
  since nothing is built, but it leaves the chapter with no number of its own.
- No source says what an operator screen shows during the at-least-once
  release window, during a leader change mid-vote, or when a gate's definition
  is refused deletion because a message waits.
- The boundary with Part 3 chapter 16 ("Approvals as a flow", same two main
  sources) is not drawn by any source. The split - mechanism there, modelling
  and interface here - is an editorial decision the plan does not state, and
  both rows name etcd/approval.md first.
- No escalation example: rppd cron is named as the deadline and escalation
  runner (nocode.md R5, P6) but no cron function, no template and no
  escalation path is written down.
- Nothing supports a decision-table, DMN or CMMN story, so the title's
  "processes" cannot be widened past approvals.

## In the contract, in no source read

- The thesis - "modelling an approval as a process, not a button" - is not
  supported as something that can be done today. No source shows a multi-step
  approval process modelled, stored or executed anywhere: the built artifact
  is one gate per message (nocode.md §1: "One approval gate per message, not a
  multi-step flow"), there is no executor, and the multi-step design is phases
  P5-P8, unbuilt. The chapter can publish the contract of the modelling; it
  cannot teach the reader to model one.
- "processes" in the chapter title, beyond approvals. Purchase orders, expense
  claims, access requests and release sign-offs appear only as caption copy in
  dbinvent-infogr/demos/approvals.md §0; no source models a general business
  process.
- The plan row's own sources do not carry the chapter's subject.
  etcd/approval.md (4,650 bytes) contains no mention of BPMN, flows, steps,
  deadlines or an editor; the BPMN material is entirely in
  ytcluster_ui/nocode.md (§§2, 3, 4.3, 5 R5, 6.2 P8, 6.4 D9, 6.5, 7 Q2) and
  ytcluster_ui/TODO.txt [flows], neither of which the plan's row names. The
  row needs correcting rather than the chapter widening.
- An approval-process editor in yui, in any form. P8 offers two candidate
  editors and picks neither; yui's built UI is six views with no flow, form or
  approval screen (nocode.md §1, ytcluster_ui/README.md §done/TODO).
- Any claim that BPMN is executed, interpreted or validated by YT.
  dbinvent-infogr/demos/approvals.md states the opposite in terms, and is the
  reason its own caption reads "BPMN-style".
- A self-approval check, a deadline, an escalation, groups per step, branches
  or step order existing in the gate. nocode.md §5 R5 lists all of these under
  "Absent".
- Approvals running on a YT Cluster node at all: etcd/agent.md §"Approvals -
  not adopted yet" says ytserv does not build etcds with the feature until
  etcd auth is adopted, and the demo runs etcds standalone beside rppd, not in
  a cluster.

## On the sources

Paths read, all absolute. Named in the plan's row: etcd/approval.md (4,650
bytes - present, read in full; the complete client contract of the gate, and
it says nothing about BPMN, flows or an interface). Part 3 ch. 16 is a stub
only: cap/p3/16-approvals-as-a-flow.md exists as a planned-not-written file,
so it is a forward reference, not a source.  The plan's "Where the source
material is" table is wrong for this chapter. It routes "everything else" to
yt-cluster/, but every Part 5 source lives in the sibling repo ytcluster_ui/ :
nocode.md (34,486 bytes), vue-plan.md (52,070), TODO.txt (6,843), README.md
(7,800), sso.sample.toml. yt-cluster/TODO.md line 172 points to
../ytcluster_ui/nocode.md itself. Recommend adding a ytcluster_ui row to that
table. There is no nocode.md, vue-plan.md or ytcluster_ui/ under yt-cluster/.
Sources this chapter actually rests on, beyond the row: ytcluster_ui/nocode.md
- §1 What YT has (the etcds-approvals row carries the "not in YT yet" and "one
gate per message" statements), §2 The candidates (licences for Flowable,
Camunda 8, bpmn-js, form-js, BPMN 2.0/OMG), §3 By the four measures, §4.3 the
BPMN subset mapping, §5 R5 (the absences and the design, owner 2026-11-25),
§6.1-6.5 (where the code goes, phases P4-P8/T with lines, days and tokens,
milestone 4, decisions D9, other projects that change incl. etcd minor
0.26.0), §7 Q1-Q2. ytcluster_ui/TODO.txt lines 31-68, the [flows] block - the
richest single statement of the approval semantics and the only place the TUI
inbox is priced; owner-dated 2026-11-16 and 2026-11-18, so older than
nocode.md and overridden by it on "web only". etcd/agent.md - line 52,
§Approvals (lines 228-251: the three kv.rs hooks, leader decides, sys records
apv/def and apv/msg, "it shows, it decides nothing"), §"Approvals - not
adopted yet" (557), §Known gaps [approve] and [auth]. signon/README.md lines
243-247 (the approval scale, and the sentence that the meaning of an approval
is the caller's) plus §Notifications and §More messengers, by template (the
five channels and {link_url}). etcd/tests/approvals.rs (347 lines, three
#[tokio::test] cases, skipped without SIGNON_TEST_DB).  Not in the plan's
source map but load-bearing, and I recommend adding it:
dbinvent-infogr/demos/approvals.md (15,633 bytes) - a full scene-by-scene
operator narrative of the approval flow with the labac_rules / labac_entries /
labac_actions rows printed, and the §"To know before building it" note headed
"BPMN in the caption, checked" which is the cleanest status statement in any
source: no BPMN engine, no XML import, no flow executor. Its companion
yt-cluster-lite/tests/demo/approvals/ holds the built demo (Cargo.toml on etcds
0.25 features=["approvals"] and signon 1.2 features=["labac"], src/main.rs 440
lines, the `apv` binary with idp and desk subcommands, prepare.sh, run.sh,
director.sh, pane.sh, pay_release.py) - the only approval interface that
exists in any repo, and it is a terminal prompt.  Also checked and found empty
of this subject: ytcluster_ui/vue-plan.md (phases 0-9 are Ext JS screen ports;
no flow, approval or inbox phase; phase 1 is the only one in the tree),
ytcluster_ui/README.md (no approval content; its §done is "cluster level
access, runtime stat"), and a repo-wide search for bpmn/camunda/zeebe in etcd
(no matches) and yt-cluster (one match, TODO.md line 172, pointing at
nocode.md). sge-approval.yml (2,919 bytes) is an SGE schema file, unrelated to
this chapter. Nothing named in the plan for this chapter is missing.  One
conflict between sources, recorded for "Where the argument fails": nocode.md's
head (2026-11-25) says the no-code UI is yui's web only and that ytctl's TUI
"gets none of it"; TODO.txt [flows] line 66 (2026-11-16) still lists "TUI: the
inbox, sign / approve" at 500-800 lines. The later document wins, but the
chapter should say so rather than quietly pick one.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Кнопка, от которой эта глава отказывается
2. Шлюз - не процесс: что etcd даёт и чего не даёт
3. Шесть уровней, и почему интерфейс не вправе придумать седьмой
4. BPMN здесь не исполняется: статус - прежде замысла
5. BPMN как формат обмена и подмножество, которое ложится на поток
6. Почему здесь нет движка BPMN: размер и лицензии
7. Процесс - это документ OpenFlow, а схема - его проекция
8. Чего шагу не хватает в шлюзе
9. Редактор, просмотр прогона, входящие - и как шаг доходит до человека
10. Отметка о согласовании - строка в таблице, а не ключ состояния
11. Интерфейс ничего не решает: группы провайдера превращаются в уровни в трёх
    таблицах
12. Что проверено тестами и что показывает записанная демонстрация
13. Где довод не работает
14. Что дальше
