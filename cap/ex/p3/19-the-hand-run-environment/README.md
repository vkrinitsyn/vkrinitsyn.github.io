# 19-the-hand-run-environment - six containers, seven scripts, and how to run them by hand

**Class: Illustrative** - no run of this environment is recorded anywhere, so
no output is shown. It is the public suite for the leveled access path in
`yt-cluster-lite/tests` (PolyForm Noncommercial), run by hand and not by the
nightly: it is absent from the nightly's suite list, its results file and
its coverage file, and no run of it is committed. What follows is described
from its committed files - its README, the run-all script and the header of
the environment's settings - and the check counts are counted from the text
of its scripts. They are what the scripts assert, not results read.
**Requires:** to run: what the suite's README lists - `cargo`, `curl`,
`python3`, `ssh` to a docker host, and a `ytproxy` checkout beside the test
repository. The suite builds its own binaries and brings up everything else
in containers on that host.

**Chapter:** 3.19, *Verified*
**Supports:** the section *Six containers and one path* - the six
containers, what each holds, and the path a person's access takes through
them; and, in *What is verified here, and what the nightly does not run*,
the fifth row of the ledger: a suite that is complete and public, run by
hand, with no recorded run.

## What it shows

The six containers, as the environment's settings list them:

| container | what it holds |
|---|---|
| PostgreSQL | four databases: the provider's, `signon`'s, and the test schema twice - once deployed for `security=lsr`, once for `security=rls` |
| FerrisKey | the OIDC provider: a realm, a client, a tree of groups and six people; tested with FerrisKey 0.10.0 |
| etcd | the schema map `ytproxy` reads its covered tables and their join keys from |
| the host program | the smallest site `signon` can be mounted in: it checks the provider's `id_token`, runs `signon`'s rules and answers `signon`'s token |
| `ytproxy` in the rewrite mode | over the database deployed for `security=lsr` |
| `ytproxy` in the row-level security mode | over the database deployed for `security=rls` |

The path runs left to right: a name and a password to FerrisKey, an
`id_token` naming the person's groups, the host program's token for the
subject `signon`'s rules made of them, and a session through either proxy
that enters the token and reads the rows the person may reach. No `ytserv`
runs here: the host program prints the schema map's keys and a script puts
them into etcd.

The run-all script runs seven scripts in order and then takes everything
down:

| step | what it does | checks it asserts |
|---|---|---|
| the build | `ytproxy` with its leveled-access feature, and the host program | none |
| the bring-up | PostgreSQL with its four databases, etcd, FerrisKey | none |
| the provider's side | the realm, the client, the scope that puts groups into a token, the group tree, the people | 2 |
| the setup | the host program; `signon`'s rules and entries; the schema deployed under both modes, its rows; the schema map; both proxies | 7 |
| the sign-in | every person signs in; what the rules made of each; a token for a lower level; what is not an `id_token` | 13 |
| the queries | every person against every table, in both modes | 88 |
| the regroup | groups change at the provider, and the tokens from before | 15 |

That is 125 checks in a full run. A failure in the build, the bring-up, the
provider's side or the setup stops the run there, since what is built on
it would only fail after it; a failed check script does not stop the next
one. The run ends with one line saying all passed or naming the scripts
that failed.

## How to run it by hand

From a checkout of the test repository, with the settings file the
repository's own example describes naming the docker host:

1. run the suite's run-all script; it builds, brings the environment up,
   sets it up, runs every check and takes it down;
2. to look around afterwards, set the setting that keeps it up, and run the
   suite's take-down script when done;
3. on a host the nightly also uses, run it under the nightly's lock, as the
   suite's README says, so that the two do not meet.

The keys and tokens are made for one run and are not kept. The containers'
own logins are throwaway values of the environment and are not repeated
here.

## What it cannot show

- **A result.** Nothing here is a pass count. A reader who runs it gets the
  first recorded run; this book has none to quote.
- **A cluster.** One PostgreSQL server holds every database, the schema map
  is put by a script, and nothing covers replication, a leader change or a
  node joining.
- **What the checks are about.** The fixture is `ex/p3/09-the-fixture/`,
  the sign-in and the host program `ex/p3/06-labac-accounts/`, the reads and
  writes in both modes `ex/p3/11-both-modes/`, and the regroup
  `ex/p3/10-the-regroup/`.

## Source

The suite's README, its run-all script and the header of its environment
settings, in `yt-cluster-lite/tests` (PolyForm Noncommercial); the check counts
from its provider, setup, sign-in, query and regroup scripts as chapter 19's
status table counts them.
