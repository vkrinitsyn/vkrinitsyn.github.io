# 01-function-secrets - a server function reads the secrets it lists, and no other

**Class: Illustrative** - not run for the book, so no output is shown. The
assertions described below are cases R2 to R4 of
`yt-cluster-lite/tests/topology/36_skv_rppd.sh`, a public script (PolyForm
Noncommercial), read from its text. The script is **not in the nightly** - the
suite's own index lists it as not yet run there - so no recorded run of it was
read for this book.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host with the topology fixture up on the build that carries the Python
server functions, and a build with the secret store.

**Chapter:** 3.01, *A threat model for a multi-writer cluster*
**Supports:** the section *The adversaries, and what each one cannot do* - the
row for a writer of server function code: it reads, inside the function, the
secrets that function lists, and cannot read one it does not.

## What it shows

The script declares one Python server function that runs on commit, with one
secret name in its list. It puts a random value under that name, commits a row
to trigger the function, and reads what the function left behind. The function
writes only digests and markers to a sink table, never a value, so the sink can
be searched afterwards.

| case | what is asserted | status |
|---|---|---|
| R1 | the store is on, every node approved, and the value is put on the leader | **tested**, not in the nightly |
| R2 | the function read the listed secret: the sink holds the value's SHA-256, and the run logged no error | **tested**, not in the nightly |
| R3 | a name the function does not list is refused, and nothing was opened for it | **tested**, not in the nightly |
| R4 | the plaintext is in no table on any node: not the sink, not the function log, not the configuration table | **tested**, not in the nightly |

R2 and R3 together are the row of the adversary table. A function reaches a
secret only through `SECRET.get`, for a name in its own list, and the value is
opened in `ytserv`'s memory and handed to the interpreter. R4 is the store's
rule seen from the other side: the value was in a function's memory and
reached no table, including the log a failed function would have written to.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
fixture up on the build that carries the server functions:

```sh
../nightly/locked.sh ./run_a.sh 36_skv_rppd.sh
```

## What to look for

- **R3's second line.** The refusal alone would not be enough; the script
  asserts that nothing was opened for the unlisted name either.
- **R4 searches the function log.** The place a stray value would land is the
  output and error columns of the log, and the script reads both on every node.

## What it cannot show

- **The other two bounds on a function writer.** `ytserv` strips the app key
  from the environment of every child process it starts, and makes itself
  non-dumpable when it holds one. Both are **shipped**; neither is asserted by
  this script.
- **What a function does with a value it was allowed.** A function that lists a
  secret can read it, and from then on the value is the function's. The bound is
  on which secrets, not on what is done with them.
- **A run.** The script is not in the nightly, so no log of it was read and
  none is shown.

## Source

`yt-cluster-lite/tests/topology/36_skv_rppd.sh`, cases R1 to R4 as its header lists
them; `topology/README.md` for "not in the nightly yet".
