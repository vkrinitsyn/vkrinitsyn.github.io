#!/usr/bin/env python3
"""Re-check every row of chapter 2.17's inventory of absences against the tree.

    recheck.py [GIT_ROOT] [--brief]

Reads inventory.csv and, for each row, searches the files its `path` names for
its `probe` - a Python regular expression, matched line by line. The row's
`expect` says what the chapter's claim requires to be found:

    present      at least one line matches somewhere under `path`
    absent       no line matches anywhere under `path`
    count=<n>    exactly <n> files match `path` (the probe is not used)

A row whose finding does not match its expectation is a MISMATCH, and the exit
code is the number of them. A MISMATCH is not a bug in this program: it is the
inventory and the tree having parted company, which is the only reason this
directory exists.

No database, no cluster, no container runtime, no network - it reads text files.
GIT_ROOT is the directory holding the checkouts (yt-cluster, yt-cluster-lite/tests,
sge, schema_guard, rppd); it defaults to five directories above this one, where
they sit in the author's tree, and can be given as the one argument or in the
GIT_ROOT environment variable.

### What a negative probe does and does not establish

An `absent` row is evidence of absence **in the files searched, under the
spelling searched for**, and nothing more. A feature called something else, or
living in a repository this inventory does not name, would pass every probe
here. Each `absent` row therefore names a narrow path on purpose: a wide search
that finds nothing is a weaker statement than a narrow one, not a stronger one.
"""
import csv
import os
import re
import sys

SKIP = {".git", "target", "node_modules", "logs", "__pycache__", ".idea", "dist", "run"}
HERE = os.path.dirname(os.path.abspath(__file__))


def files_for(root, pattern):
    """Resolve one `path` cell to a list of files. The cell is <repo>/<path>,
    where the last component may be a *.ext glob and the rest are directories."""
    parts = pattern.replace("\\", "/").split("/")
    base = root
    for p in parts[:-1]:
        base = os.path.join(base, p)
    last = parts[-1]
    if "*" not in last:
        f = os.path.join(base, last)
        return [f] if os.path.isfile(f) else []
    if not os.path.isdir(base):
        # one level of directory glob, as in examples/*/test.sh
        up, mid = os.path.dirname(base), os.path.basename(base)
        if mid == "*" and os.path.isdir(up):
            out = []
            for d in sorted(os.listdir(up)):
                f = os.path.join(up, d, last)
                if os.path.isfile(f):
                    out.append(f)
            return out
        return []
    suffix = last.lstrip("*")
    return sorted(
        os.path.join(base, f) for f in os.listdir(base)
        if f.endswith(suffix) and os.path.isfile(os.path.join(base, f))
    )


def glob_files(root, pattern):
    """`examples/*/test.sh` style patterns, where the * is a directory."""
    parts = pattern.replace("\\", "/").split("/")
    if "*" in parts and parts.index("*") < len(parts) - 1:
        i = parts.index("*")
        base = os.path.join(root, *parts[:i])
        tail = parts[i + 1:]
        out = []
        if os.path.isdir(base):
            for d in sorted(os.listdir(base)):
                if d in SKIP:
                    continue
                f = os.path.join(base, d, *tail)
                if os.path.isfile(f):
                    out.append(f)
        return out
    return files_for(root, pattern)


def hits(path, rx):
    out = []
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for n, line in enumerate(f, 1):
                if rx.search(line):
                    out.append((n, line.rstrip()))
    except OSError as e:
        out.append((0, f"(could not read: {e})"))
    return out


def main():
    args = [a for a in sys.argv[1:] if a != "--brief"]
    brief = "--brief" in sys.argv[1:]
    root = args[0] if args else os.environ.get(
        "GIT_ROOT", os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "..")))
    print("=" * 78)
    print("chapter 2.17's inventory of absences, re-checked against the tree")
    print(f"GIT_ROOT = {root}")
    print("=" * 78)
    if brief:
        print("id     expect     found   verdict  absence")
        print("-" * 78)

    with open(os.path.join(HERE, "inventory.csv"), encoding="utf-8") as f:
        rows = list(csv.DictReader(f))

    mismatch = 0
    missing_path = 0
    for r in rows:
        want = r["expect"].strip()
        found = glob_files(root, r["path"])
        if not brief:
            print()
            print(f"{r['id']:<5} {r['absence']}")
            print(f"      status: {r['status']}  |  mechanism: {r['mechanism']}")
            print(f"      path  : {r['path']}  ({len(found)} file(s))")
        if want.startswith("count="):
            n = int(want.split("=", 1)[1])
            ok = len(found) == n
            shown = f"{len(found)} file(s)"
            if not brief:
                print(f"      expect: exactly {n} file(s)")
                print(f"      found : {len(found)}")
        else:
            if not found:
                print(f"{r['id']:<6} MISSING PATH - nothing to search; the probe says nothing"
                      if brief else
                      "      MISSING PATH - nothing to search; the probe says nothing")
                missing_path += 1
                continue
            rx = re.compile(r["probe"])
            all_hits = [(p, h) for p in found for h in hits(p, rx)]
            shown = f"{len(all_hits)} line(s)" if all_hits else "nothing"
            if not brief:
                print(f"      probe : /{r['probe']}/   expect: {want}")
                if all_hits:
                    for p, (n, line) in all_hits[:3]:
                        print(f"      found : {os.path.basename(p)}:{n}  {line.strip()[:62]}")
                    if len(all_hits) > 3:
                        print(f"              ... and {len(all_hits) - 3} more line(s)")
                else:
                    print("      found : nothing")
            ok = bool(all_hits) if want == "present" else not all_hits
        verdict = "ok" if ok else "MISMATCH"
        if brief:
            print(f"{r['id']:<6} {want:<10} {shown:<9} {verdict:<8} {r['absence'][:38]}")
        elif ok:
            print("      verdict: as the inventory says")
        else:
            print("      verdict: MISMATCH - " + r["means"])
        if not ok:
            mismatch += 1

    print()
    print("=" * 78)
    print(f"{len(rows)} rows: {len(rows) - mismatch - missing_path} as the inventory says, "
          f"{mismatch} mismatched, {missing_path} with no path to search")
    print("a mismatch is the inventory drifting from the tree, not this program failing")
    print("=" * 78)
    return mismatch


if __name__ == "__main__":
    sys.exit(main())
