# 05-value-rotation - a value rotated while both are accepted, from both sides

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are case K15 of
`yt-cluster-lite/tests/topology/34_skv_store.sh` and cases R5 to R10 of
`yt-cluster-lite/tests/topology/36_skv_rppd.sh`, two public scripts (PolyForm
Noncommercial), read from their text. Neither is in the nightly: no group of
`topology/run_a.sh` names them, and the suite's own index says so. So no
recorded run of either was read for this book.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host with the topology fixture up, a build with the secret store, and,
for the second script, the build that carries the Python server functions.
Every node of the fixture runs with the app key, which the store needs.

**Chapter:** 3.05, *SecretKV on the etcd KV*
**Supports:** the section *Rotating a value while both of them are accepted* -
the operator's side, by K15, and the side a consumer sees, by R5 to R10.

## What it shows

**The operator's side (K15).** On the leader, with the command-line tool, and
with the two timers shortened for the test - the discard 10 seconds after a
use, the hard discard 30 seconds after the start:

| what the script does | what it asserts | status |
|---|---|---|
| rotates a name that is not there, giving no value | the name is created with a value `ytserv` made, printed once, 43 characters, and it is the secret's value | **tested**, not in the nightly |
| rotates it to a new value | it rotates; the store's view says so, and that the new value is not in use yet, and shows no value | **tested**, not in the nightly |
| gets the value on the leader and on one follower | both hand out the new value | **tested**, not in the nightly |
| asks for a second rotation, then a put | both are refused while it runs | **tested**, not in the nightly |
| replaces the new value before anyone used it | the new value is replaced and the old one kept; the replacement is handed out | **tested**, not in the nightly |
| waits 20 seconds with no use | still rotating: the shorter timer counts from a use only | **tested**, not in the nightly |
| waits for the hard discard | the old value goes at the longer timer, counted from the start; the row is a plain value again, the replacement's | **tested**, not in the nightly |
| searches the configuration table of every node | no value of the rotation is in any row | **tested**, not in the nightly |

**The consumer's side (R5 to R10).** A server function is the consumer. It
checks presented values with the check call, its code holding the old and the
new value as a stand-in for a client presenting them:

| case | what is asserted | status |
|---|---|---|
| R5, R6 | a rotation starts; a second one is refused while it runs | **tested**, not in the nightly |
| R7 | the new value is replaced before any use | **tested**, not in the nightly |
| R8 | the check accepts the old value and the new one, and refuses the replaced one and a wrong one | **tested**, not in the nightly |
| R9 | the function's match of the new value is its use, and the store's view says since when; replacing the new value is refused from then on; before the discard interval the old value is still accepted | **tested**, not in the nightly |
| R10 | after the interval the old value is gone, the row a plain value, the old value refused and the new one accepted | **tested**, not in the nightly |

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up on a build that carries the store (and, for the second, the
server functions):

```sh
../nightly/locked.sh ./run_a.sh 34_skv_store.sh
../nightly/locked.sh ./run_a.sh 36_skv_rppd.sh
```

K15 is the store script's last case, after the cases that make, rotate,
retire and recover the master key; it makes one of its own if none is left.
Both scripts change the fixture's store as they go.

## What to look for

- **Two timers, two clocks.** K15 waits past the shorter timer with no use and
  the value still rotates; R9 and R10 make a use and the old value goes at the
  shorter timer after it. The shorter one counts from the first use, the
  longer from the start.
- **The check, not a comparison.** R8 is why the chapter tells a consumer to
  check a presented key rather than compare it with what get returns: get
  hands out the new value only, while both are accepted.
- **The replacement window closes at the first use.** K15 replaces an unused
  new value; R9 is refused the same once the function has used it.

## What it cannot show

- **A use reported by another member.** The server functions run on the
  leader, so R9's use is the leader's own. A member's use carried in its pings
  is a unit test in the closed tree, as the store script's header says.
- **A mixed cluster.** The refusal while a member cannot open the rotation's
  format is **shipped**; every node of the fixture runs one build.
- **The default timers.** Both scripts shorten them. The defaults, 60 seconds
  and an hour, are **shipped**, from the release notes.
- **"Every node".** K15 reads the new value on the leader and one follower.
- **A run.** Neither script is in the nightly, so no log of either was read.

## Source

`yt-cluster-lite/tests/topology/34_skv_store.sh`, case K15 as its header lists it;
`yt-cluster-lite/tests/topology/36_skv_rppd.sh`, cases R5 to R10 as its header
lists them; `topology/README.md` and `topology/run_a.sh` for "not in the
nightly". R1 to R4 of the second script are `ex/p3/01-function-secrets/`.
