#!/usr/bin/env sh
# Simulated, for chapter 3.03: the node key's fingerprint format, reproduced on
# a throwaway P-256 key made in memory for this run. It touches no node, no
# database and no key file: the private half never leaves the pipe, and only
# its public half is kept, in a shell variable, until the script ends.
#
# The format, as the chapter states it: "SHA256:" followed by the unpadded
# base64 of the SHA-256 of the public key's DER SubjectPublicKeyInfo.
set -eu

pub="$(openssl ecparam -name prime256v1 -genkey -noout | openssl pkey -pubout)"

echo "curve:      $(printf '%s\n' "$pub" | openssl pkey -pubin -text_pub -noout \
	| sed -n 's/^ *ASN1 OID: *//p')"
echo "SPKI (DER): $(printf '%s\n' "$pub" | openssl pkey -pubin -outform DER | wc -c | tr -d ' ') bytes"

# Route 1: the chapter's pipeline, as printed, with OpenSSL alone.
fp1="SHA256:$(printf '%s\n' "$pub" | openssl pkey -pubin -outform DER \
	| openssl dgst -sha256 -binary | base64 | tr -d =)"

# Route 2: the same definition from a second implementation, Python's hashlib
# and base64 over the same DER bytes.
fp2="$(printf '%s\n' "$pub" | openssl pkey -pubin -outform DER | python -I -c '
import base64, hashlib, sys
d = hashlib.sha256(sys.stdin.buffer.read()).digest()
print("SHA256:" + base64.b64encode(d).decode().rstrip("="))')"

echo "route 1:    $fp1"
echo "route 2:    $fp2"
echo "length:     ${#fp1} characters (7 for the prefix, 43 for 32 bytes unpadded)"
[ "$fp1" = "$fp2" ] && echo "result:     the two routes agree" || { echo "result:     MISMATCH"; exit 1; }
