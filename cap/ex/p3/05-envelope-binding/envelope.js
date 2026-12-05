// Simulated, for chapter 3.05: why an envelope moved anywhere else does not
// open. It opens no socket, touches no node and reads no file. Both master key
// versions are random bytes made in memory for the run and dropped with it.
//
// What it models, in the chapter's words: an envelope is a format byte, the key
// version as four bytes, a 12-byte random nonce, the ciphertext and the GCM tag,
// sealed with AES-256-GCM under the version it names. The authenticated data is
// not stored: it is a domain label, the cluster's uuid, the secret's name, the
// key version and the row's term and sequence, and the opener rebuilds it from
// where it found the envelope. The label and the byte layout of that data are
// this program's own, not the product's.
"use strict";
const crypto = require("crypto");

const FORMAT = 1;
const LABEL = "model envelope, format 1"; // this program's label

// The master key versions this "cluster" holds: random, in memory only.
const keys = { 1: crypto.randomBytes(32), 2: crypto.randomBytes(32) };

// Length-prefixed, so no two different places give the same bytes.
function aad(place, version) {
  const parts = [LABEL, place.cluster, place.name, String(version),
                 String(place.term), String(place.seq)];
  return Buffer.concat(parts.map((p) => {
    const b = Buffer.from(p, "utf8");
    const n = Buffer.alloc(4);
    n.writeUInt32BE(b.length);
    return Buffer.concat([n, b]);
  }));
}

function seal(value, place, version) {
  const nonce = crypto.randomBytes(12);
  const c = crypto.createCipheriv("aes-256-gcm", keys[version], nonce);
  c.setAAD(aad(place, version));
  const ct = Buffer.concat([c.update(value, "utf8"), c.final()]);
  const head = Buffer.alloc(5);
  head.writeUInt8(FORMAT, 0);
  head.writeUInt32BE(version, 1);
  return Buffer.concat([head, nonce, ct, c.getAuthTag()]).toString("base64");
}

// The opener knows only the row it read: where it is, and the envelope in it.
function open(envelopeB64, place) {
  const e = Buffer.from(envelopeB64, "base64");
  if (e.length < 1 + 4 + 12 + 16) return "refused before decryption: truncated";
  if (e[0] !== FORMAT) return `refused before decryption: unknown format ${e[0]}`;
  const version = e.readUInt32BE(1);
  if (!keys[version]) return `refused: no master key version ${version} here`;
  const nonce = e.subarray(5, 17);
  const ct = e.subarray(17, e.length - 16);
  const tag = e.subarray(e.length - 16);
  const d = crypto.createDecipheriv("aes-256-gcm", keys[version], nonce);
  d.setAAD(aad(place, version)); // rebuilt from the place, never read from e
  d.setAuthTag(tag);
  try {
    const v = Buffer.concat([d.update(ct), d.final()]).toString("utf8");
    return `opens: "${v}" (under v${version})`;
  } catch (_) {
    return `refused: the tag does not verify (under v${version})`;
  }
}

const clusterA = crypto.randomUUID();
const clusterB = crypto.randomUUID();
const home = { cluster: clusterA, name: "db_password", term: 7, seq: 1042 };
const env = seal("s3cret-value", home, 1);

const raw = Buffer.from(env, "base64");
console.log(`node ${process.version}, OpenSSL ${process.versions.openssl}`);
console.log(`envelope: ${raw.length} bytes = 1 format + 4 version + 12 nonce` +
            ` + ${raw.length - 33} ciphertext + 16 tag; stored as base64`);
console.log(`authenticated data: not stored; rebuilt by the opener from` +
            ` (cluster, name, v, term, seq)`);
console.log();

const withVersion = (b64, v) => {
  const b = Buffer.from(b64, "base64");
  b.writeUInt32BE(v, 1);
  return b.toString("base64");
};
const withFormat = (b64, f) => {
  const b = Buffer.from(b64, "base64");
  b.writeUInt8(f, 0);
  return b.toString("base64");
};

const cases = [
  ["where it was written", env, home],
  ["copied under another name", env, { ...home, name: "api_key" }],
  ["carried to another cluster", env, { ...home, cluster: clusterB }],
  ["its clear version edited to 2", withVersion(env, 2), home],
  ["written back at a later position", env, { ...home, term: 8, seq: 1310 }],
  ["truncated", Buffer.from(env, "base64").subarray(0, 20).toString("base64"), home],
  ["an unknown format byte", withFormat(env, 9), home],
];
console.log(`${"the envelope, read".padEnd(36)} the opener says`);
for (const [what, e, place] of cases) {
  console.log(`${what.padEnd(36)} ${open(e, place)}`);
}

// A master key rotation re-seals at the row's new place, with a new nonce.
const moved = { ...home, term: 8, seq: 1310 };
const resealed = seal("s3cret-value", moved, 2);
console.log();
console.log(`${"re-sealed at the new position, v2".padEnd(36)} ${open(resealed, moved)}`);
console.log(`${"the same nonce as before".padEnd(36)} ` +
            (Buffer.from(resealed, "base64").subarray(5, 17)
               .equals(raw.subarray(5, 17)) ? "yes" : "no"));
