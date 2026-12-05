"""Two keys in one column while it rotates: a model, not ytproxy.

A self-contained model with its own names: a table of eight rows whose column
`note` is sealed, two column keys kept as store secrets, and a master key that
seals those secrets. It runs a master key rotation, then the column's own
rotation as a job in batches, and compares the rows' bytes before and after
each. The cipher is a toy built from SHA-256 so that the model needs nothing
but Python's standard library; it is not the proxy's cipher and is not meant
to protect anything. Nonces come from a seeded generator so the run repeats.
"""

import hashlib
import random

RNG = random.Random(15)
BATCH = 3


def stream(key, nonce, n):
    out = b""
    i = 0
    while len(out) < n:
        out += hashlib.sha256(key + nonce + i.to_bytes(4, "big")).digest()
        i += 1
    return out[:n]


def seal(key_name, key, plain):
    nonce = bytes(RNG.getrandbits(8) for _ in range(12))
    body = bytes(a ^ b for a, b in zip(plain.encode(), stream(key, nonce, len(plain))))
    return (key_name, nonce, body)          # the key's name travels in clear


def open_(env, keys):
    name, nonce, body = env
    return bytes(a ^ b for a, b in zip(body, stream(keys[name], nonce, len(body)))).decode()


def digest(rows):
    return {k: hashlib.sha256(repr(v).encode()).hexdigest()[:8] for k, v in rows.items()}


def changed(before, after):
    return sum(1 for k in before if before[k] != after[k])


def main():
    mk = {1: b"master-v1"}
    store = {}                                  # store secrets, sealed under a master key version
    col_keys = {"note_key_a": b"column-key-a", "note_key_b": b"column-key-b"}
    for name, k in col_keys.items():
        store[name] = (1, seal("mk1", mk[1], k.hex()))
    group = {"column": "app.public.crates.note", "secret": "note_key_a"}
    rows = {f"row{i}": seal("note_key_a", col_keys["note_key_a"], f"note {i}") for i in range(1, 9)}
    print(f"group: {group}")
    print(f"rows : {len(rows)}, each naming {', '.join(sorted(set(v[0] for v in rows.values())))}")

    print("\n== a master key rotation: v1 -> v2, the store's envelopes re-sealed")
    mk[2] = b"master-v2"
    s0, r0 = digest(store), digest(rows)
    for name in store:
        ver, env = store[name]
        plain = open_(env, {"mk1": mk[1]})
        store[name] = (2, seal("mk2", mk[2], plain))
    print(f"store envelopes changed: {changed(s0, digest(store))} of {len(store)}")
    print(f"column rows changed    : {changed(r0, digest(rows))} of {len(rows)}")

    print("\n== the column's rotation: note_key_a -> note_key_b, as a job")
    group = {"column": "app.public.crates.note", "secret": "note_key_b", "previous": "note_key_a"}
    print(f"group: {group}")
    r0 = digest(rows)
    todo = [k for k, v in rows.items() if v[0] == group["previous"]]
    batch_no = 0
    while todo:
        batch_no += 1
        for k in todo[:BATCH]:
            plain = open_(rows[k], col_keys)        # opened with the key the value names
            rows[k] = seal(group["secret"], col_keys[group["secret"]], plain)
        todo = todo[BATCH:]
        names = [v[0][-1] for v in rows.values()]
        reads = [open_(v, col_keys) for v in rows.values()]
        print(f"batch {batch_no}: the key each row names, a or b: {''.join(names)}; "
              f"every row reads: {all(r.startswith('note ') for r in reads)}")
    print(f"column rows changed    : {changed(r0, digest(rows))} of {len(rows)}")
    group.pop("previous")
    print(f"group: {group}")
    s1 = digest(store)
    print(f"store envelopes changed by the job: {changed(s1, digest(store))} of {len(store)}")


if __name__ == "__main__":
    main()
