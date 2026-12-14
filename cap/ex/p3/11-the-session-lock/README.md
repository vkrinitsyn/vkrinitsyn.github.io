# 11-the-session-lock - a connection entered for one person, and what it refuses

**Class: Verified** - the lines quoted below are the nightly's own log of the
`topology-3` suite in the run `20261204-080407` (2026-12-04 08:04 UTC, a
rerun, YT Cluster 1.21.11), the section for the cluster's session-lock script,
trimmed where marked. The script runs on a node of the suite's three-node
cluster, against the YT extension itself; it plays the proxy's login from a
superuser session and needs no `ytproxy` and no `signon`. Nothing was run on
the authoring machine.
**Requires:** to read: nothing. To run: the test repository's topology suite
and what it needs - a docker host, the cluster's package - where the script is
one of the third group's.

**Chapter:** 3.11, *RLS against LABAC*
**Supports:** the sections *What rls means here: ytproxy switches the role, the
extension locks it* - the role set as `SET ROLE` would and the claims beside
it, a one-time code returned to the caller, and a login that must be granted
the entering function; and *Why the switch is locked, and what the lock
refuses* - the resets refused, the claims written by the entering function
only, a role changed another way ending the session, leaving with the right
code and the entering call refused inside a transaction block.

## What it shows

| case | what the script checks | the chapter's status |
|---|---|---|
| L1 | entered for a person's role with a set of claims - ids per attribute and action, the every-resource list, a level: the current role is the person's, the level reads back from the claims, and the code returned is 64 hex digits | **tested** |
| L2 | while entered: `SET ROLE` and `RESET ROLE` refused, `DISCARD ALL` refused, `RESET ALL` refused, a write of the claims refused, and the role still the person's | **tested** |
| L3 | left with the code: the connection is the proxy's login again, with no claims, and `DISCARD ALL` is taken once left | **tested** |
| L4, L8 | a role changed another way while entered ends the session, and nothing runs after it [how the role is changed cut] | **tested** |
| L5 | a wrong code ends the session, and nothing runs after it | **tested** |
| L6 | unentered, a write of the claims is refused and there are none | **tested** |
| L7 | a role that is not granted the entering function cannot call it | **tested** |
| L9 | the entering call is refused inside a transaction block, and the session is still the login's | **tested** |
| L10 | claims set for a role outside the lock are none in its session | **tested** |

## The run

```
───────── 34c_session_lock.sh ─────────
  [pre-case] nodes ready, fixture config back, wipe + restart
== session lock: a connection entered for one person ==
  OK   L1 entered: the person's role, its claims, a code of 64
  OK   L2 SET ROLE and RESET ROLE refused while entered
  OK   L2 DISCARD refused while entered
  OK   L2 RESET ALL refused while entered
  OK   L2 the claims not written while entered
  OK   L2 the role still the person's
  OK   L3 left: ytproxy's login, no claims
  OK   L3 DISCARD ALL taken once left
  OK   L4 a role changed [how cut] ends the session
  OK   L4 nothing ran after it
  OK   L5 a wrong code ends the session
  OK   L5 nothing ran after it
  OK   L6 unentered, the claims refused
  OK   L6 no claims
  OK   L7 a role not granted [the entering function] cannot enter
  OK   L8 a role changed [how and where cut] ends the session
  OK   L8 nothing ran as the other role
  OK   L9 [the entering function] refused inside a transaction block
  OK   L9 the session still ytproxy's login
  OK   L10 claims set for a role are none in its session
  ---- 20 passed, 0 failed ----
── 34c_session_lock.sh: PASS (2 s)
[... the suite's other scripts cut ...]
ALL TOPOLOGY TESTS PASSED
---- topology: 473 passed, 0 failed ----
```

The box-drawing rules are the log's own. The function names in L7 and L9 are
replaced by the words the chapter uses for them.

## What to look for

- **A boundary, not a switch.** L2 is the difference between the lock and a
  bare `SET ROLE`: the statements that would undo the role are refused while
  the proxy holds the connection, and the role is still the person's after
  them.
- **The code is spent.** L3 leaves with the code the entering call returned;
  L5 shows that any other code ends the session rather than leaving it.
- **No claims without the lock.** L6 and L10: a session that was not entered
  has none, so a policy that reads them finds no id.

## What it cannot show

- **`SET SESSION AUTHORIZATION`.** The release notes list it among the
  refused statements; the script uses it only to play the proxy's login before
  entering, and does not try it while entered. Its refusal stays **shipped**.
- **The proxy.** No `ytproxy` is in this script. The proxy's side - the
  entering call before a person's statement, at the session's level - is
  `ex/p3/11-the-proxys-entry/`, against stand-in nodes.
- **Policies reading the claims.** No declared table is read here; the
  policies' text is `ex/p3/11-the-policies-text/`, and no recorded run
  applies both together.

## Source

The run is the nightly's `logs/20261204-080407/topology-3.log`; what each case
checks is read from `yt-cluster-lite/tests/topology/34c_session_lock.sh` (PolyForm
Noncommercial), whose header and comments are not reproduced.
