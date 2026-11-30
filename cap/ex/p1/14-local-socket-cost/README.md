# 14-local-socket-cost - the bill item that crosses no network

**Class: Simulated** - `share.py` is a self-contained program, no cluster, run
on the authoring machine, and the output below is its real output. Parts 1 to 4
are arithmetic over figures published in the book; part 5 is a measurement of
**this machine** and not of the product. `syscalls.sh` was **not run** and
shows no output.
**Requires:** Python 3 for `share.py`. `syscalls.sh` needs a node with the
extension installed, `strace`, and the operator tool to turn propagation off.

**Chapter:** 1.14, *The write path, statement by statement*
**Supports:** §The local share nobody counts - "four unix-socket gRPC calls
per transaction at about 415 µs each... 96% of it is inside libcurl's
`curl_easy_perform`... Four calls at 415 µs is about 1.7 ms per transaction,
which is 7% of the 23.6 ms `nodes=half` transaction and 20% of the 8.3 ms
`nodes=0` one - and 100% of what a single-node install with propagation off
would pay."

## What it does

The chapter's own measurements, checked against each other, and then three
things the numbers say that the chapter does not spell out. Then one
measurement taken here, which corroborates the *shape* of the claim and
nothing more.

## The output

**Part 1 - one call, and whether its parts add up:**

```
                         microseconds        share
                  lock           0.15         0.0%
                 setup           7.90         1.8%
       the call itself         415.00        96.0%
       post-processing           1.30         0.3%
        protobuf codec           8.00         1.9%
      sum of the parts         432.35
    total as published         430.00
```

The chapter's 96% inside libcurl comes out at **95.99%**, against the sum of
the parts rather than the rounded total - the stricter of the two.

**Part 2 - 96% inside libcurl is not 96% in syscalls:**

```
the call itself                       415.0 us
syscalls in it, about                    11
so, per syscall                        37.7 us
```

**Part 3 - the share of the bill:**

```
four calls at 415 us (the call only)         1.66 ms
four calls at 430 us (the whole call)        1.72 ms

                                     of 23.6 ms    of 8.3 ms
                     the call only         7.0%        20.0%
                    the whole call         7.3%        20.7%
```

**Part 4 - format against transport, in the book's own figures:**

```
protobuf, all 4 operations of a round trip     2.2000 us
  so per operation                             0.5500 us
the same codec inside one local call           8.0000 us
the local transport around it                   415.0 us

transport over format, locally:                     52x
transport over format, per wire operation:         755x
```

**Part 5 - a measurement here**, over a loopback TCP socket in Python, which
moves from run to run:

```
                                         microseconds
              encode the message, json          6.764
         encode a packed binary record          0.126
        one loopback socket round trip        100.308

      here, loopback trip over a binary encode        793x
       the rig, local call over its WIRE codec        755x
      the rig, local call over its LOCAL codec         52x
```

## What to look for

- **Part 2 turns the chapter's sentence into something to act on.** "96% is
  inside `curl_easy_perform`" reads like a reason to make fewer syscalls. At
  415 µs across about eleven syscalls, that is 37.7 µs each - a syscall costs
  of the order of one microsecond, so the syscalls are perhaps 3% of it and the
  HTTP/2 protocol machinery is the rest. The thing to remove is a protocol, not
  a system call.
- **Part 3's two rows are both worth having.** The first is what a faster
  transport could remove; the second is what the local path costs in total. The
  chapter's 7% and 20% are the second row rounded, and the arithmetic confirms
  them.
- **The figure in that sentence with no percent sign is the important one.** A
  single-node install with propagation off pays 1.72 ms per transaction and
  gets nothing replicated for it - 100% of its cluster overhead. That is the
  number to quote at anyone asking what the extension costs when it is not
  being used.
- **Part 4 flags a question rather than answering it.** The codec is 0.55 µs per
  operation on the wire and 8.0 µs inside a local call - a factor of fifteen for
  what is nominally the same encoding. Different paths, possibly different
  message sizes, so not a contradiction; but if the 8.0 µs is real then the
  codec is 1.9% of the local call and not a rounding error *there*.
- **Part 5 is weak evidence on that question, and it points one way.** A
  loopback round trip over a packed binary encode on this machine gives about
  790x; the rig's local call over its *wire* codec gives 755x; the rig's local
  call over its *local* codec gives 52x. The first two agree, on two unrelated
  machines with nothing in common but the shape of the comparison. The third is
  the odd one out, and it is the one using the 8.0 µs. The likeliest reading is
  that the 8.0 µs measures more than encoding - a buffer allocation, a copy, a
  wrapper - and the encoding itself is the rounding error the chapter says it
  is.
- **The hop is pinned by a share.** Calling 0.0022 ms "0.15% of a hop" puts a
  hop at 1.47 ms, and the rig's ICMP round-trip time is 0.75 ms - so 0.72 ms
  per hop is not wire. That is chapter 01's decomposition, and the reason the
  chapter's advice is not to buy a faster network first.
- **`syscalls.sh` gives the claim's checkable half.** `getsockname` twice per
  call and `poll` twice per call is the reuse-check preamble named in the
  chapter; `sendmsg` twice per call rather than once is the split send. Those
  are specific enough to confirm or to fail to confirm, which a timing is not.
  It also says to run the same transaction against an unconfigured table and
  subtract, because the attributable count is a much better number than a
  total.

## What it cannot show

- **Parts 1 to 4 measure nothing.** Every input is published in chapter 14. If
  one of those figures is wrong, this program is confidently wrong in the same
  direction - it is an audit of internal consistency.
- **Part 5 is not the product's measurement and must not be read as one.**
  Loopback TCP instead of a unix socket, CPython instead of C, no HTTP/2, no
  libcurl, no gRPC, and whatever machine happened to run it - on Windows, where
  loopback is not fast. Its absolute microseconds mean nothing here. Only the
  ratio was ever the point, and the ratio moves a few percent between runs.
- **It cannot reduce the 1.7 ms**, or say what would. The chapter calls this the
  one item on the bill that no network, no placement and no consistency setting
  can touch, which makes it interesting to whoever decides what to work on next
  - and that decision needs the daemon's own profile, not this.
- **`syscalls.sh` was not run**, needs root or the backend's own user, needs
  Linux, and needs propagation turned off by the operator tool first, which it
  prompts for rather than doing.
- It deliberately counts syscalls rather than printing their arguments. A full
  trace carries statement text and row contents, and that is not something an
  example in a book should be in the habit of emitting.
- **Four calls per transaction is taken as given.** Nothing here establishes
  that the number is four rather than three or five, nor what the four are for.
  `syscalls.sh` would show four repeats of one sequence if the claim holds, and
  that is as close as this directory gets.
- The chapter's figure is for one transaction with one write statement. Whether
  a transaction with three statements pays four calls or twelve is not something
  any of this says, and it changes part 3's shares if it is twelve.

## Source

§The local share nobody counts is the chapter's own: the five-line call
breakdown, the 430 µs total, four calls per transaction, 96% inside libcurl,
about eleven syscalls, the reuse-check preamble and the split send, the
0.0022 ms protobuf figure on a 149-byte row message, 0.15% of a hop, and the
7% / 20% / 100% shares. The ICMP round-trip time of 0.75 ms is the rig's, from
§Per statement, per transaction. The per-syscall arithmetic, the codec
discrepancy, the pinned hop and part 5's comparison are **derived** here.
