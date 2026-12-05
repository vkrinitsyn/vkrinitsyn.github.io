# 04-first-byte - one port, both protocols, told apart by one byte

**Class: Simulated** - `first_byte.py` in this directory is a self-contained
Python program with no database, no cluster and no socket. It was run on the
authoring machine, and the output shown is its real output from that run. It
models the rule the chapter gives for the shared peer port; it does not
exercise the product's listener, so it is evidence that the rule is sound, not
that the product implements it this way.
**Requires:** Python 3.7 or later with its `ssl` module built against an
OpenSSL that speaks TLS 1.3. Run here with Python 3.11.4 and the OpenSSL 1.1.1u
it ships with.

**Chapter:** 3.04, *Admission, mutual TLS and the cluster's own CA*
**Supports:** the section *One port, both protocols - and the three calls that
stay plaintext* - that the listener reads the first byte of a connection and
tells a TLS handshake from plaintext, so a cluster can move to TLS on the port
it already has, without a second port or a flag day.

## What it shows

A TLS connection opens with a record whose first byte is its type, and a
handshake record is type 22, `0x16`. A plaintext gRPC connection opens with the
HTTP/2 preface, `PRI * HTTP/2.0`, and a plaintext HTTP/1.1 connection with a
method name; both begin with a printable capital letter. Neither starts with
`0x16`, so one byte, read before anything else, decides which protocol to
speak.

The program makes a real TLS 1.3 ClientHello in memory - Python's `ssl` module
writing into a memory buffer, with no peer to send it to - and sets it beside
the two plaintext openings. It prints the first byte of each and what a reader
of that byte alone would conclude.

## The run

```
$ python -I first_byte.py
python ssl: OpenSSL 1.1.1u  30 May 2023
ClientHello: 215 bytes; record type 0x16, handshake type 0x01 (1 = ClientHello)

connection opens with              first byte   the listener reads
TLS 1.3 ClientHello                0x16         TLS handshake
plaintext gRPC (HTTP/2 preface)    0x50 'P'     plaintext
plaintext HTTP/1.1 request         0x47 'G'     plaintext
```

The size of the ClientHello depends on the OpenSSL that made it; its first
byte does not.

## How to run it

From this directory:

```sh
python -I first_byte.py
```

It opens no socket and writes nothing.

## What to look for

- **`0x16` against a capital letter.** The two protocols differ in their very
  first byte, which is why the port needs no flag, no second listener and no
  agreement in advance about which one a peer will speak.
- **Nothing about trust.** The byte only chooses the protocol. Whether a TLS
  peer is let in - a certificate from one of this cluster's live CAs, a key not
  revoked, the uuid that was dialled - and whether a plaintext call is still
  answered once TLS is required are decided after it, and are the chapter's
  subject, not this program's.

## What it cannot show

- **The product's listener.** That `ytserv`'s gRPC, the embedded etcd and the
  server-function runtime share one peer port, and that its listener sorts
  connections this way, is **shipped**, from the design. Which plaintext
  openings the product's port actually sees is not modelled; the two here are
  the common ones.
- **Mutual TLS itself.** No certificate is presented or checked. A TLS hello
  answered with a node's certificate, and a client without one refused, are
  in the public mutual-TLS script (`ex/p3/04-mutual-tls-script/`), which ran
  green once and is not in the nightly.
- **The move to TLS.** The two stages - TLS between members as soon as each has
  a certificate, then required - are the cluster's, not the byte's.

## Source

The rule is the chapter's, from the store's design. TLS record type 22 is the
handshake type of the TLS record layer (RFC 8446, section 5.1); the HTTP/2
preface is RFC 9113, section 3.4. The program and its output are this
directory's own.
