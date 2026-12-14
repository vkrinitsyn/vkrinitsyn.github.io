# 04-mutual-tls-script - the transport's own public script, case by case

**Class: Illustrative** - no run of this script was read for the book, so no
output is shown. The script is `yt-cluster-lite/tests/topology/35_skv_mtls.sh`, a
public script (PolyForm Noncommercial). It is not in any of the nightly's
groups (`topology/run_a.sh` lists it in none of `PART_1` to `PART_4`), and the
suite's own index says it is not in the nightly yet. The chapter's one run of
it - green, 32 checks, on a four-node store fixture - is the store design's
own record, which this book reports and did not re-read as a log.
**Requires:** to read: nothing. To run: the `yt-cluster-lite/tests` repository, a
Docker host able to bring up the topology fixture, the cluster's package built
with the store, and an app key for every node (`YX_SECRET`, which the
fixture's bring-up passes to each node).

**Chapter:** 3.04, *Admission, mutual TLS and the cluster's own CA*
**Supports:** the section *The CA is a cluster secret, one per master key
version* - the CA of version 1 with its key sealed under that version, one
certificate per node, every node taking its own, and a rotation that runs both
CAs and retires the first - and the section *One port, both protocols - and
the three calls that stay plaintext* - TLS required once every member has a
certificate, the certificate on the wire, plaintext refused with three doors
left open, a cold start and a rotation under TLS, and `peer_tls` off again.

## What it shows

The script turns the transport on in a cluster that already has the store, and
walks it through the life the chapter describes. Its cases, in its own order:

| case | what the script does | what it asserts | the chapter's status |
|---|---|---|---|
| M1 | sets the store up: the gate and the store on, genesis on the leader, every node approved | every node holds version 1; no CA exists yet - TLS is off until asked for | **tested**, once |
| M2 | turns `peer_tls` on | the leader made the CA of version 1, its key sealed under version 1, one certificate per node; every node took its own | **tested**, once |
| M3 | waits | every member reported a certificate, the leader requires TLS, and every node says so | **tested**, once |
| M4 | opens a TLS hello to a peer, then one with no client certificate | the peer answers with its own certificate - its uuid as the common name, issued by the CA of version 1 - and refuses the client without one | **tested**, once |
| M5 | makes plaintext peer calls | a data call is refused, naming the transport; the join request and the ping still answer | **tested**, once |
| M6 | writes a cluster row | it reaches every node over TLS and reads on each | **tested**, once |
| M7 | stops every daemon and starts them all together, TLS required | a leader is elected, every node is back on its certificate and holds version 1 from its own key, a write replicates, and no member was refused for speaking plaintext since | **tested**, once |
| M8 | rotates under a load of writes and reads | version 2 and its CA; certificates of both versions on every node while it runs; version 1's CA and certificates retired once every member confirmed version 2; every node on version 2 alone; no write or read failed | **tested**, once |
| M10 | replaces one member's node key while TLS is required, with the CA pinned at its install | it enrolls, is approved, takes the leader's bundle through the pin, speaks TLS with a certificate of version 2 and holds version 2 again | written, **not run** |
| M9 | turns `peer_tls` off | the requirement and the certificates go, and the cluster writes over plaintext again | **tested**, once |

Three cases carry most of the chapter's weight.

**M5 is the requirement with its doors.** Required mode is not "everything
over TLS". A node with no certificate has to be able to ask for one, so the
join request and the anonymous ping answer over plaintext while a data call is
refused. The case asserts both halves; enrollment, the third door, is named in
the script's header and not asked separately.

**M7 is the case a transport most often gets wrong.** With TLS required and
every daemon down at once, no node can lean on a peer that is already up. The
script asserts that the cluster comes back on certificates alone, from each
node's own key, and that nobody was refused for falling back to plaintext.

**M8 counts failures, and times nothing.** It asserts that no write or read
failed during the rotation; it does not measure a handshake or the cost of
TLS. The chapter's "Nothing is priced" rests on that.

## How to run it

In a clone of `yt-cluster-lite/tests`, on a Docker host, from `topology/`, with the
store's package built as the suite's README describes:

```sh
./00_build.sh && ./10_up.sh && ./35_skv_mtls.sh
./90_down.sh
```

The suite's README says an individual script re-runs against a live fixture
without rebuilding. This one turns the store and the transport on and, at the
end, the transport off again.

## What to look for

When it is run:

- **M1's "TLS is off until asked for"** before M2's CA. A cluster with the
  store and no `peer_tls` has no CA at all.
- **M4's issuer line.** The certificate a peer answers with names the CA of
  version 1 - the CA of a master key version, not a CA of its own.
- **M7's last line, zero refusals.** A cold start that only worked because a
  node fell back to plaintext would show here.
- **M10.** Whether it passes is the open question; until a run of it is read,
  a member that lost its key coming back through the pinned CA is
  **shipped**, not tested.

## What it cannot show

- **That it passes on the build a reader has.** No run is shown, and the
  nightly does not run it.
- **The exporter binding.** No case binds a proof to its TLS connection,
  because that binding is **not built**.
- **Links between clusters.** This is one cluster. The links, and the
  transport under them, are in the nightly's hier suite; see
  `ex/p3/02-linked-clusters/`.
- **A price.** No case times anything.

## Source

`yt-cluster-lite/tests/topology/35_skv_mtls.sh`, cases M1 to M10 as its header lists
them; `topology/README.md` for its description and "Not in the nightly yet";
`topology/run_a.sh` for the parts that do not list it. The record of its one
green run is the store design's, as the chapter reports it.
