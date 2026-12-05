# 04-certificate-shape - a CA per version, and a certificate made from the approved key

**Class: Simulated** - `certificate.sh` in this directory is a self-contained
shell script with no database and no cluster. It was run on the authoring
machine, and the output shown is its real output from that run. It models the
shape of the cluster's certificates as the chapter describes them, on a
throwaway CA and a throwaway node key made for the run; it does not exercise
the product, so it is evidence that the shape is coherent and checkable with
OpenSSL alone, not that the product issues these bytes.
**Requires:** a POSIX shell, OpenSSL 3.0 or later on the `PATH` (for
`openssl x509 -new` and `-force_pubkey`), and Python 3 as `python` for two
random uuids. Run here with OpenSSL 3.5.5 and Python 3.11.

**Chapter:** 3.04, *Admission, mutual TLS and the cluster's own CA*
**Supports:** the section *The CA is a cluster secret, one per master key
version* - that each version has its own self-signed P-256 CA naming the
cluster and the version, and that each approved node gets a certificate per
version, issued for the public key the operator approved, with no certificate
request from the node, the node's uuid as its common name and in its DNS name,
a signing key usage, and use as both client and server.

## What it shows

The script plays the leader for two master key versions:

1. **The approved key.** A node key pair is made, its private half dropped in
   the pipe, and its public half kept as the leader's record keeps it, with
   its `SHA256:` fingerprint, computed as chapter 03 defines it.
2. **A CA per version.** For version 1 and then version 2, a self-signed P-256
   CA whose subject names a cluster uuid and the version.
3. **A certificate per version from the approved key.** OpenSSL is given the
   approved public key itself (`-force_pubkey`) and the version's CA. No
   certificate request is made, and the node's private key is never used:
   there is none left to use.

For each certificate it prints the subject, the issuer and the four
extensions, checks that the certificate's public key has the approved
fingerprint, and verifies it against its own version's CA. Then it checks the
version 1 certificate against the CA of version 2 alone.

## The run

```
$ sh ./certificate.sh
cluster:            dc56ff2b-b4c9-4727-a037-edd90568bad7
node uuid:          e5224f07-4484-455c-a562-0f0b80ceef03
approved key:       SHA256:6yjHMwTKRQVY6Srj/RrhIwpYdMZUQ+0/zKJjI01uM/4

== master key version 1 ==
CA 1
  subject=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v1
  issuer=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v1
  curve: prime256v1
node certificate of v1
  subject=CN=e5224f07-4484-455c-a562-0f0b80ceef03
  issuer=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v1
  X509v3 Basic Constraints: critical
    CA:FALSE
  X509v3 Key Usage: critical
    Digital Signature
  X509v3 Extended Key Usage:
    TLS Web Server Authentication, TLS Web Client Authentication
  X509v3 Subject Alternative Name:
    DNS:e5224f07-4484-455c-a562-0f0b80ceef03
  its public key:   the approved key (SHA256:6yjHMwTKRQVY6Srj/RrhIwpYdMZUQ+0/zKJjI01uM/4)
  verify with CA v1: OK

== master key version 2 ==
CA 2
  subject=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v2
  issuer=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v2
  curve: prime256v1
node certificate of v2
  subject=CN=e5224f07-4484-455c-a562-0f0b80ceef03
  issuer=O=cluster dc56ff2b-b4c9-4727-a037-edd90568bad7, CN=CA v2
  X509v3 Basic Constraints: critical
    CA:FALSE
  X509v3 Key Usage: critical
    Digital Signature
  X509v3 Extended Key Usage:
    TLS Web Server Authentication, TLS Web Client Authentication
  X509v3 Subject Alternative Name:
    DNS:e5224f07-4484-455c-a562-0f0b80ceef03
  its public key:   the approved key (SHA256:6yjHMwTKRQVY6Srj/RrhIwpYdMZUQ+0/zKJjI01uM/4)
  verify with CA v2: OK

== across versions ==
the v1 certificate against CA v2 alone: unable to get local issuer certificate
the same public key in both certificates: yes
```

The uuids, the keys and so the fingerprint are new on every run; everything
else in the output is not. The keys and certificates existed only for that
run and no longer exist anywhere.

## How to run it

From this directory:

```sh
sh ./certificate.sh
```

It works in a temporary directory of its own, made with `mktemp -d` and
removed on exit, and writes nothing here. The CA keys of the run live there
for the seconds the script takes; the node's private half never reaches a
file.

## What to look for

- **`its public key: the approved key`, twice.** Both certificates carry the
  key whose fingerprint was approved, and nothing else. Issuing from the
  leader's record is what ties the transport to the approval: a certificate
  can only ever name a key an operator approved.
- **No request anywhere.** A certificate request is signed by the requester's
  private key and could carry any key the requester holds. Here there is no
  request and no private key to sign one.
- **The v1 certificate does not verify against CA v2 alone.** One CA per
  version: during a rotation a node holds a certificate of each, and once a
  version is retired its CA and the certificates under it go together.
- **The four extensions.** The uuid as the common name and in the DNS name,
  a signing key usage, and use as both client and server - so one certificate
  serves a node both when it dials and when it answers.

## What it cannot show

- **The product's exact fields.** The subject layout (`O=cluster ...`,
  `CN=CA v1`) and the basic-constraints line are this script's own. The chapter
  says that a CA names the cluster and the version and lists what a node's
  certificate carries; it does not reproduce the bytes, and neither does this
  script. The design leaves the transport unspecified at that level.
- **The validity window.** x509 needs one; the script leaves OpenSSL's default
  in place and does not print it, because it is not the product's.
- **Custody of the CA key.** In the product the CA's private key is an
  envelope sealed under its master key version. Here it is a file in a
  temporary directory for a few seconds. The sealing is chapter 02's.
- **That the product issues certificates this way.** That each approved node
  gets one per version is **tested** by the public mutual-TLS script
  (`ex/p3/04-mutual-tls-script/`), not in the nightly, and by the hier suite's
  setup in the nightly (`ex/p3/02-app-key-per-node/`); what a certificate
  carries is read from the build, **shipped**.

## Source

The certificate's contents are the chapter's, read from the build. The
fingerprint is chapter 03's (`ex/p3/03-fingerprint-by-hand/`). The script and
its output are this directory's own.
