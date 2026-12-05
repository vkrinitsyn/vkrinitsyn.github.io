# 03-fingerprint-by-hand - the node key's fingerprint, from its public half and OpenSSL alone

**Class: Simulated** - `fingerprint.sh` in this directory is a self-contained
shell script with no database and no cluster. It was run on the authoring
machine, and the output shown is its real output from that run. It models the
fingerprint's stated format on a key made for the run; it does not exercise the
product, so it is evidence that the format is reproducible by hand, not that
the product's own fingerprint command prints the same string.
**Requires:** a POSIX shell, OpenSSL 1.1 or later on the `PATH`, and Python 3
as `python` for the second route. Run here with OpenSSL 3.5.5 and Python 3.11.

**Chapter:** 3.03, *Master key against node key*
**Supports:** the section *The node key is an identity, not a key store* - that
the fingerprint is `SHA256:` followed by the unpadded base64 of the SHA-256 of
the public key's DER SubjectPublicKeyInfo, and that an operator gets the string
from the public half with OpenSSL alone.

## What it shows

The script makes a throwaway NIST P-256 key pair in memory, keeps only its
public half, and computes the fingerprint twice:

1. **The chapter's pipeline, as printed:** `openssl pkey` to DER, `openssl
   dgst -sha256 -binary`, `base64`, `tr -d =`.
2. **The definition again, by a second implementation:** Python's `hashlib`
   and `base64` over the same DER bytes, with the padding stripped.

It prints the curve, the size of the DER SubjectPublicKeyInfo, both strings
and their length, and fails if they differ.

## The run

```
$ sh ./fingerprint.sh
curve:      prime256v1
SPKI (DER): 91 bytes
route 1:    SHA256:2u1UmzrxVjsqVBSFm54pYAQBJ92bDHzE7U4cqN46kig
route 2:    SHA256:2u1UmzrxVjsqVBSFm54pYAQBJ92bDHzE7U4cqN46kig
length:     50 characters (7 for the prefix, 43 for 32 bytes unpadded)
result:     the two routes agree
```

The key is new on every run, so the string is too; the curve, the 91 bytes and
the 50 characters are not. The key this string names existed only for that
run and no longer exists anywhere.

## How to run it

From this directory:

```sh
sh ./fingerprint.sh
```

It writes nothing to disk. The private half of the key goes from one OpenSSL
process to the next through a pipe and is discarded; the public half lives in
a shell variable until the script ends.

## What to look for

- **The two routes agree.** The format is a definition anyone can compute,
  not a value only the product can produce.
- **43 characters after the prefix.** Base64 of 32 bytes is 44 characters
  with one `=` of padding; the format drops it. A string with an `=` at the end
  was computed with the padding left in, and will not match the one the leader
  shows.
- **`prime256v1`.** OpenSSL's name for NIST P-256, the curve the chapter
  gives for the node key.

## What it cannot show

- **That the product prints the same string.** The format is **shipped**, the
  design's statement; the pipeline is the design's stated reproduction, and no
  public script runs it against a node's public key or compares it with the
  command-line tool's fingerprint command.
- **Where a node keeps its public half.** The chapter says it is kept as PEM
  beside the private key and names no file; this script takes no file at all.
- **Anything about the comparison itself.** Two equal strings on two screens
  are the operator's evidence only if the operator reads both; see
  `ex/p3/01-admission/` for the approval the comparison precedes.

## Source

The format and the pipeline are the chapter's, from the store's design. The
script and its output are this directory's own.
