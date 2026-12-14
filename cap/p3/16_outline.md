---
published: false
---

# 3.16 Approvals as a flow - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 22 K characters across 15 sections; the sources carry the chapter.

## The sections

1. **What is built is one gate, and the cluster does not use it yet**
   Status first, as this part requires: approvals are a build feature of etcds
   (`approvals`, which needs `auth` and signon's `labac`), released in 0.25
   and covered by named checks, while ytserv does not build etcds with it at
   all - etcd/release-notes/0.25.0.md, etcd/agent.md §'Approvals - not adopted
   yet', etcd/src/approve_test.rs (9 named unit tests),
   etcd/tests/approvals.rs (3 named integration tests), and the status line in
   ytcluster_ui/nocode.md §1 ('built and tested in etcd 0.25; not in YT yet').

2. **A gated queue holds the message; the producer and the consumer do nothing
   new**
   The mechanism in one page: a queue that has an approval definition is
   gated, a message put to it is held on the leader and no consumer sees it
   until enough different accounts approve, after which it enters the queue
   like any other message - the whole worked sequence (producer, two voters,
   release) is the opening diagram of etcd/approval.md, and the queue
   semantics it inherits are the ones Part 4 ch. 07 already published from
   etcd/queue.md.

3. **The keys, and the one that decides nothing**
   Four key shapes carry the whole feature - `/approval/{queue}` the
   definition, `/q/{queue}/p/{key}` the message, `/approval/{queue}/{key}`
   read as state and written as a vote - and the decision does not live in any
   of them: the system records `apv/def/<queue>` and `apv/msg/<queue>/<key
   hex>` are what the leader keeps, and the state key is an ordinary
   replicated key written after the record, so it 'shows, it decides nothing'
   (etcd/approval.md §The keys; etcd/agent.md §Approvals).

4. **The definition is two fields, and only root writes it**
   `{"need": 2, "alias": "queue"}`: `need` is 1 or more, `alias` names the
   labac resource kind the queue is a resource of, with an entry on resource
   `*` reaching every queue; root alone may put or delete it, a delete is
   refused while a message waits, and the server's own queues cannot be gated
   - etcd/approval.md §The definition, with the refusals read from
   etcd/src/approve.rs (`auth.not_root`, `approve.bad_def`,
   `approve.still_waiting`).

5. **Six levels, from view to override**
   The scale is signon's, not etcd's: view 1, comment 2, recommend 3, approve
   4, veto 5, override 6, and a level gives its action and every one below it
   - comment and recommend are recorded and count for nothing, approve counts
   once an account, veto drops the approvals collected, override lifts a veto
   and the voting starts again from zero (etcd/approval.md §Who may what;
   signon/README.md §The approval scale, `labac::APPROVAL_ACTIONS`; the
   action-level table's own description in signon/schema_labac.yaml).

6. **There is no vote that disapproves**
   The asymmetry is deliberate and is the single rule most likely to be
   misread: an approval is never taken back, there is no disapproving vote, to
   approve is not to veto and to veto is not to override - a reviewer who
   wants to stop a request has to hold the veto level, which is a strictly
   higher one (etcd/approval.md §Who may what; the behaviour is pinned by
   `a_veto_drops_the_voting_and_an_override_lifts_it` in
   etcd/src/approve_test.rs).

7. **A vote needs no permission on the key - labac decides it**
   Putting the message needs write on the producer key as on any queue, but a
   vote needs no key permission at all: the account comes from the token, its
   groups are its labac subject's plus its signon roles (an account that only
   ever signed in to etcd is judged by its roles), and the level is
   `Acl::allowed(subject, alias, queue, action)`; the account is read from
   signon on the leader at each vote rather than from the 5 s auth cache, so
   etcd auth's stale-role gap does not reach a vote (etcd/approval.md;
   etcd/agent.md §Approvals and §Known gaps).

8. **One node decides, and the votes outlive it**
   Approvals are a leader decision like leases and locks: a put on another
   node is forwarded to the leader with the caller's own token, the definition
   and the waiting message with its votes are kept as the leader's records on
   a majority of nodes or in the embedder's durable store, and a change of
   leader loses none of them - etcd/approval.md §What to know, etcd/agent.md
   §Approvals (`route_to_leader`, the three hooks in `srv/kv.rs`), and the
   integration test `a_follower_s_votes_are_the_leader_s` in
   etcd/tests/approvals.rs.

9. **A release is two writes, so the work can run twice**
   The message goes into the queue first and the record is deleted after, so a
   leader lost between the two leaves the message waiting with its count
   already complete and its next approval releases it again: at-least-once,
   the same contract the ungated queue has, which means an approved action
   must be safe to run twice - etcd/approval.md §What to know and the
   `[approve]` entry under §Known gaps in etcd/agent.md.

10. **No way around the count, root included**
    The refusals that make the gate a gate rather than a convention: a
    transaction touching these keys or a gated queue, a put on another key of
    a gated queue, and a range delete over `/approval/` are all refused - for
    root too - and a message key waits once, a second put of the same key
    being refused until the first went on or was withdrawn (etcd/approval.md
    §What to know; the status codes read from etcd/src/approve.rs,
    `approve.not_here` as permission denied; covered by
    `a_definition_and_a_withdrawal` in etcd/tests/approvals.rs).

11. **The state is deleted, so there is nothing left to audit**
    The chapter's hardest concession against its own contract: the state
    record - who requested, who approved, who recommended, the comments, the
    vetoing account, the value - is deleted when the message goes into the
    queue and when it is withdrawn, so the shipped gate leaves no record of
    the decision it enforced; the sign-off row that would keep an account, a
    time and a hash of what was signed is design, not product
    (etcd/approval.md §The state; the designed table in ytcluster_ui/nocode.md
    §6.1, used for mechanism only under the plan's disclosure rule). Forwards
    to ch. 18.

12. **What has to land before the cluster can use any of it**
    Adoption is a security-chain problem, which is why it belongs in this
    part: etcd auth first - one peer token for the cluster taken from its
    secret store, the cluster's database holding signon's tables and synced
    like any other table so a session signed in on one node is known on every
    node, ytserv's own in-process etcd calls sent as a peer's, rppd embedding
    etcds on the same settings - and then signon's labac tables present before
    `approvals` is built in at all (etcd/agent.md §'Auth - not adopted yet'
    and §'Approvals - not adopted yet'). Ties back to ch. 05 and ch. 07-09.

13. **A gate is not a process: the five things it lacks**
    Named plainly, the distance between what ships and what the chapter's
    title promises: steps and their order, branches, deadlines and escalation,
    candidate groups per step, and a self-approval check are all absent from
    the gate, and the designed shape puts them outside etcd - one gate per
    user task on a queue named for the flow and the step, its count from the
    task's completion count, candidate groups as ACL entries at the approve
    level, timers as scheduled functions, the order and the branches the
    executor's business, with self-approval refused added inside etcd's vote
    (ytcluster_ui/nocode.md §5 R5 and §4; mechanism only, status Design,
    nothing built). The modelling itself is Part 5 ch. 11.

14. **Where the argument fails**
    Real concessions, each from a source: nothing bounds how many messages
    wait nor their size, each being a system record (etcd/agent.md §Known
    gaps); no number exists anywhere for a gated put, a vote's leader round
    trip or a waiting message's cost, so under the book's numbers rule this
    chapter carries none; the designed end-to-end suite does not exist in
    yt-cluster-lite/tests (no `nocode/` directory, checked 2026-11-30), so every
    claim past etcd's own tests is read from code and docs; a veto carries no
    reason, only `comment` takes text (etcd/approval.md); and whether a
    definition's count may be raised while messages wait is undocumented - the
    code reads it at each vote and refuses only the delete
    (etcd/src/approve.rs), which the chapter must state as derived.

15. **What follows**
    Ch. 17 for who tells a reviewer there is something to decide (the
    notification channels and their templates), ch. 18 for the audit record
    this chapter could not produce, Part 2 ch. 11 for the schema roll's own
    double check, which is a different mechanism on different rows, and Part 5
    ch. 07, 08 and 11 for the no-code base, the phase plan and approvals
    modelled as a process - the plan's own source row for Part 5 ch. 11 points
    back here, so the boundary is: this chapter owns the gate, that one owns
    the drawing.

## What no source provides

- No measured number of any kind: no latency for a gated put, no cost of the
  vote's forced leader round trip, no tested bound on how many messages can
  wait. Under R3 the chapter can carry no figure at all, which costs it the
  kind of section Part 1 chapters lean on.
- No cluster-level evidence. The designed `nocode/` end-to-end suite (a
  two-step approval process, two of three approving, a veto, an override,
  self-approval refused) does not exist in yt-cluster-lite/tests - verified
  2026-11-30 - so outside etcd's own 12 named tests everything is derived from
  source and docs.
- No reviewer-facing surface. ytcluster_ui's README names no flow, inbox or
  approval screen, so the chapter cannot show what a reviewer actually sees;
  the only shipped way to cast a vote is a put from an etcd v3 client.
- No retention or read-back story for a completed approval: nothing says who
  may read a decision afterwards, where it would live, or for how long - which
  is exactly the part of the thesis the shipped gate deletes.
- No approval notification. signon's templates carry a generic `{link_url}`
  per channel but no approval or resume template, and the signed resume link
  is design; ch. 17 inherits the gap rather than filling it here.
- No BPMN artefact anywhere: no document, no element list, no converter, no
  sample file - only the subset named in an internal design note. The chapter
  cannot show BPMN at work, only say what the mapping would be.
- Two semantics a working engineer will ask about and no doc answers: whether
  a definition's `need` may be changed while messages wait (the code reads it
  at each vote; only the delete is refused), and whether an approver's level
  is re-checked at release time.
- No argument from the project itself about which operations deserve a gate -
  no separation-of-duties guidance, no worked case (a payment, a schema roll,
  a key rotation), so the judgement call has to come from standards background
  rather than from a source.

## In the contract, in no source read

- "BPMN over approval steps" - nothing in any repository executes, imports or
  exports BPMN. The subset mapping (user task to an approval step, exclusive
  gateway to a branch, timer to a deadline) exists only as an internal design
  note with nothing built, and the plan itself assigns the modelling chapter
  to Part 5 ch. 11, whose source row cites this chapter. The chapter can state
  the mapping's shape and its status; it cannot teach modelling or show a flow
  running.
- "an audit record" - the shipped gate deletes the state when the message is
  released and when it is withdrawn, so no record of the decision survives.
  The sign-off row that would hold an account, a time and a hash of what was
  signed is design. The chapter has to concede this rather than describe it.
- "approval steps" in the plural, ordered - the gate is one gate per message.
  Steps, order, branches, deadlines, escalation and per-step groups are absent
  by the subsystem's own account.
- "a reviewer" as a person at a screen - there is no inbox, no resume form, no
  sign-off UI, and no self-approval check, so the only reviewer the sources
  support is an account holding a level, voting through an etcd client.
- The whole chapter's subject is not adopted in YT Cluster: ytserv does not
  build etcds with the feature. A reader cannot do anything in a running
  cluster with this chapter today, and the chapter must say so in its first
  paragraph.

## On the sources

Sources read in full or in the relevant part: etcd/approval.md (4,650 bytes -
the only complete description, and the chapter's spine); etcd/agent.md
§Approvals (internals: the rules as plain functions, three hooks in
`srv/kv.rs`, the leader decides, the system records `apv/def/` and `apv/msg/`,
release as put-then-delete), §'Approvals - not adopted yet', §'Auth - not
adopted yet', §Known gaps; etcd/release-notes/0.25.0.md; etcd/src/approve.rs
(520 lines - the refusal statuses and the fact that `need` is read at each
vote); etcd/src/approve_test.rs (9 named unit tests) and
etcd/tests/approvals.rs (3 named integration tests) - together these are what
lets the gate be tagged tested rather than shipped; signon/README.md §The
approval scale (`labac::APPROVAL_ACTIONS`, signon 1.1) and
signon/schema_labac.yaml (the action-level table's description confirms the
1-6 scale independently of etcd).  The plan's second source, `ytcluster_ui`,
resolves to ytcluster_ui/nocode.md (34 K, §§1, 4, 5 R5, 6.1, 6.5 read) and
TODO.txt `[flows]`. Both are internal under the plan's disclosure rule, so
they are used for mechanism only: no owner names, no dated deliberations, no
phase, line or token estimates, no TODO text quoted. nocode.md §1's own status
row is the sentence to lean on, and §5 R5 is the authoritative list of what
the gate lacks.  Boundary with other chapters, under the one-source-of-truth
rule: nocode.md §§2-4, 6 and 8 (candidates, the four measures, the phase plan,
SQLPage) belong to Part 5 ch. 07 and 08, and BPMN modelling to Part 5 ch. 11 -
so this chapter publishes the gate's contract and forwards the drawing. The
queue contract it inherits is already published in Part 4 ch. 07 from
etcd/queue.md and is cited, not restated.  Not found, and said so rather than
invented: no `nocode/` suite in yt-cluster-lite/tests (the directory listing has
labac, migrate, llm, security, jepsen and others, no nocode); no approval or
resume template in signon/notify-templates.toml, only the generic `{link_url}`
per channel; no BPMN file located - a recursive search of the UI repository
over the network drive timed out, but nocode.md states the BPMN phase is
unbuilt, so the absence follows from the doc as well. signon/DESIGN.md
contains nothing on approvals. signon/priv.key and ytcluster_ui/priv.key were
not opened.  Path note: `etcd/approval.md` in the plan means etcd/approval.md;
the site's abridged etcd/README.md (610 bytes) was not used.  Section tail:
the written chapter will carry the house Examples, Figures and Sources
sections after 'What follows', as p1/16 and p4/01 do; they are not counted
among the 15 above. Likely examples: the key table, the definition and state
JSON, the two labac calls that give a role the approve level on one queue, a
vote transcript reaching the count, a veto and an override, and the refusals
by status code. Likely figure: the gate as a held message with its votes on
the leader, beside the same queue ungated. Russian titles follow the edition's
fixed renderings ('Где довод не работает', 'Что дальше') and the stub's own
chapter title, 'Согласования как процесс'.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Построен один шлюз, и кластер его ещё не использует
2. Очередь со шлюзом держит сообщение: ни производитель, ни потребитель не
   делают ничего нового
3. Ключи, и тот из них, который ничего не решает
4. Определение - это два поля, и пишет его только root
5. Шесть уровней: от просмотра до отмены вето
6. Голоса «против» не существует
7. Для голоса не нужно право на ключ - решает labac
8. Решает один узел, а голоса его переживают
9. Освобождение - это две записи, поэтому работа может выполниться дважды
10. Обойти счёт нельзя - и root тоже
11. Состояние удаляется, и аудировать нечего
12. Что должно появиться раньше, чем кластер сможет этим пользоваться
13. Шлюз - это не процесс: пять вещей, которых в нём нет
14. Где довод не работает
15. Что дальше
