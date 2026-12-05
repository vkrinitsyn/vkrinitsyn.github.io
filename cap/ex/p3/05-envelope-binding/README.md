# 05-envelope-binding - an envelope opens only where it was written

**Class: Simulated** - `envelope.js` in this directory is a self-contained
Node.js program with no database, no cluster and no socket. It was run on the
authoring machine, and the output shown is its real output from that run. It
models the envelope as the chapter describes it, with two master key versions
made of random bytes in memory for the run; it does not exercise the product,
so it is evidence that the binding refuses what the chapter says it refuses,
not that the product's bytes are these.
**Requires:** Node.js 15.6 or later (for `crypto.randomUUID`), with its
built-in `crypto` module. Run here with Node.js 20.5.0 and the OpenSSL 3.0.9
it ships with.

**Chapter:** 3.05, *SecretKV on the etcd KV*
**Supports:** the section *The envelope, and the four substitutions its AAD
refuses* - that the authenticated data is not stored but rebuilt by the opener
from where it found the envelope, so that an envelope copied under another
name, carried to another cluster, given another version or written back at
another position does not open; and that a truncated envelope and an unknown
format byte are refused by their structure, before any decryption.

## What it shows

The program seals one value as a row of one cluster would hold it: a format
byte, the key version as four bytes, a 12-byte random nonce, the ciphertext and
the GCM tag, under AES-256-GCM with the version's key. The authenticated data
is a label, the cluster's uuid, the secret's name, the version, and the row's
term and sequence. None of it is in the envelope. The opener is given the
envelope and the place it was read from, nothing else, and rebuilds the data
from that place.

It then reads the same envelope from places it was not written to, edits its
clear fields, and prints what the opener says each time. Last, it re-seals the
value at a later position under version 2, as a master key rotation does.

## The run

```
$ node envelope.js
node v20.5.0, OpenSSL 3.0.9+quic
envelope: 45 bytes = 1 format + 4 version + 12 nonce + 12 ciphertext + 16 tag; stored as base64
authenticated data: not stored; rebuilt by the opener from (cluster, name, v, term, seq)

the envelope, read                   the opener says
where it was written                 opens: "s3cret-value" (under v1)
copied under another name            refused: the tag does not verify (under v1)
carried to another cluster           refused: the tag does not verify (under v1)
its clear version edited to 2        refused: the tag does not verify (under v2)
written back at a later position     refused: the tag does not verify (under v1)
truncated                            refused before decryption: truncated
an unknown format byte               refused before decryption: unknown format 9

re-sealed at the new position, v2    opens: "s3cret-value" (under v2)
the same nonce as before             no
```

The keys, the nonces and the two cluster uuids are new on every run and are
not printed; every line above comes out the same each time. The keys existed
only in the program's memory and were never written anywhere.

## How to run it

From this directory:

```sh
node envelope.js
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **One envelope, five places, one opening.** The bytes are the same in the
  first five rows. What changes is where the opener found them, and with it
  the data the opener rebuilds; only the place it was written to rebuilds the
  data the tag was made over.
- **The edited version goes to the other key and still fails.** The version is
  in clear because a node needs it to pick a key. Editing it does send the
  opener to version 2, and the tag fails there too, because the version is in
  the authenticated data as well.
- **The later position.** This is an old value restored over a newer one: the
  envelope is whole and was once valid, and it does not open at the newer
  row's place.
- **Two refusals with no key involved.** A truncated envelope and an unknown
  format byte never reach the cipher.
- **The re-seal.** A rotation re-seals at the row's place under the new
  version with a fresh nonce, and that envelope opens there.

## What it cannot show

- **The product's bytes.** The label, the order of the fields and their
  length prefixes are this program's. The chapter names what the
  authenticated data contains, not its encoding, and neither does this.
- **The second format.** A value being rotated is a payload sealed whole under
  a label of its own; this program models the first format only.
- **That the product refuses these.** Each substitution is a unit test in the
  closed tree, **shipped** in the chapter's tags; the public script checks the
  store end to end and more coarsely.

## Source

The format and the contents of the authenticated data are the chapter's, from
the store's design. AES-GCM with additional authenticated data is NIST SP
800-38D. The program and its output are this directory's own.
