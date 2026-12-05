#!/usr/bin/env sh
# Simulated, for chapter 3.04: the shape of the cluster's certificates, on a
# throwaway CA per version and a throwaway node key, made for this run. It
# touches no node, no database and no existing key or certificate file.
#
# What it models, in the chapter's words: each master key version has its own
# CA, a self-signed P-256 certificate naming the cluster and the version; each
# approved node gets a certificate per version, issued for the public key the
# operator approved - there is no certificate request from the node - with the
# node's uuid as its common name and in its DNS name, a signing key usage, and
# use as both client and server.
#
# The subject layout and the names are this script's own; the product's exact
# fields are not reproduced. x509 needs a validity window, so OpenSSL's default
# is left in place, and it is not printed: it is not the product's.
#
# Every file lives in a temporary directory that is removed on exit. The node's
# private half never reaches a file: it goes from one OpenSSL process to the
# next through a pipe, and only its public half is kept.
set -eu
export MSYS_NO_PATHCONV=1   # Git for Windows: keep "/O=.../CN=..." as written

d="$(mktemp -d)"
trap 'rm -rf "$d"' EXIT INT TERM
cd "$d"
umask 077

cluster="$(python -I -c 'import uuid; print(uuid.uuid4())')"
node="$(python -I -c 'import uuid; print(uuid.uuid4())')"

fp() { # the 3.03 fingerprint of a public key read on stdin (PEM)
	echo "SHA256:$(openssl pkey -pubin -outform DER | openssl dgst -sha256 -binary \
		| base64 | tr -d =)"
}

# The node: a key pair made at its first start; the leader's record keeps the
# public half the operator approved, and its fingerprint.
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 2>/dev/null \
	| openssl pkey -pubout > approved.pub
approved="$(fp < approved.pub)"
echo "cluster:            $cluster"
echo "node uuid:          $node"
echo "approved key:       $approved"

printf '%s\n' \
	"[node]" \
	"basicConstraints = critical, CA:FALSE" \
	"keyUsage = critical, digitalSignature" \
	"extendedKeyUsage = serverAuth, clientAuth" \
	"subjectAltName = DNS:$node" > node.ext

for v in 1 2; do
	echo
	echo "== master key version $v =="
	# The CA of this version: self-signed P-256, naming the cluster and the version.
	openssl req -x509 -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc \
		-keyout ca$v.k -out ca$v.crt -subj "/O=cluster $cluster/CN=CA v$v" \
		-addext "basicConstraints=critical,CA:TRUE" \
		-addext "keyUsage=critical,keyCertSign,cRLSign" 2>/dev/null
	echo "CA $v"
	openssl x509 -in ca$v.crt -noout -subject -issuer | sed 's/^/  /'
	echo "  curve: $(openssl x509 -in ca$v.crt -noout -text \
		| sed -n 's/^ *ASN1 OID: *//p')"

	# The node's certificate of this version: from the approved public key,
	# signed by this version's CA. No request, and no node private key, is used.
	openssl x509 -new -subj "/CN=$node" -force_pubkey approved.pub \
		-CA ca$v.crt -CAkey ca$v.k -extfile node.ext -extensions node \
		-out node$v.crt 2>/dev/null
	echo "node certificate of v$v"
	openssl x509 -in node$v.crt -noout -subject -issuer \
		-ext basicConstraints,keyUsage,extendedKeyUsage,subjectAltName \
		| sed -e 's/ *$//' -e 's/^\(X509v3\|subject=\|issuer=\)/  \1/' -e 't' \
		      -e 's/^ */    /'
	got="$(openssl x509 -in node$v.crt -noout -pubkey | fp)"
	[ "$got" = "$approved" ] && echo "  its public key:   the approved key ($got)" \
		|| { echo "  its public key:   NOT the approved key ($got)"; exit 1; }
	echo "  verify with CA v$v: $(openssl verify -CAfile ca$v.crt node$v.crt 2>&1 \
		| sed 's/^[^:]*: //')"
done

echo
echo "== across versions =="
v1_by_v2="$(openssl verify -CAfile ca2.crt node1.crt 2>&1 | grep -o 'unable to get local issuer certificate' \
	|| echo 'verified')"
echo "the v1 certificate against CA v2 alone: $v1_by_v2"
echo "the same public key in both certificates: $(
	[ "$(openssl x509 -in node1.crt -noout -pubkey | fp)" = \
	  "$(openssl x509 -in node2.crt -noout -pubkey | fp)" ] && echo yes || echo no)"
