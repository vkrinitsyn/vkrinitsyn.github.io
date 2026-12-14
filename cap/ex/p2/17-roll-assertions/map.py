#!/usr/bin/env python3
"""Map a roll's assertion groups onto the propositions of Part 2.

    map.py [path to 38_sge_worker.sh]

Reads three text files and nothing else: the roll's end-to-end script,
groups.csv (its 27 groups, and the proposition each bears on) and
propositions.csv (the propositions, and where each one's named check lives).
No database, no cluster, no container runtime, no network.

It does four things, in this order, because each is a different kind of claim:

1. counts, from the script's own text, how many assertion labels each group
   has and at how many call sites - a LOWER BOUND on a run, never a coverage
   figure, because one call inside a loop fires once per node;
2. checks that groups.csv names exactly the groups the script's header declares
   and that every group with a header line has at least one assertion;
3. reports, per proposition, which groups bear on it and how many labels they
   carry - and names the propositions with no group in this file at all;
4. says which single group ARGUES a proposition rather than guarding against a
   regression, taken from the `argues or guards` column of groups.csv.

Exit code is the number of inconsistencies found between the files.
"""
import csv
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT = os.path.join(
    HERE, "..", "..", "..", "..", "..", "yt-cluster-lite/tests", "topology", "38_sge_worker.sh"
)

HEADER = re.compile(r"^#\s+(W\d+)\s")          # a group's line in the "What is asserted" block
CALL = re.compile(r"\b(ok|check)\s+\"(W\d+[a-z]*)")   # an assertion call site and its label


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read().splitlines()


def main():
    script = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("ROLL_SCRIPT", DEFAULT)
    if not os.path.exists(script):
        print(f"no such file: {script}")
        print("pass the path to 38_sge_worker.sh, or set ROLL_SCRIPT")
        return 2
    lines = read(script)

    declared = []            # groups the header declares, in order
    labels = defaultdict(set)  # group -> set of distinct labels
    sites = Counter()          # group -> call sites
    in_header = False
    for line in lines:
        if line.startswith("# ## What is asserted"):
            in_header = True
        if in_header:
            m = HEADER.match(line)
            if m and m.group(1) not in declared:
                declared.append(m.group(1))
        if line.lstrip().startswith("#"):
            continue           # a comment is not a call site
        for _, label in CALL.findall(line):
            group = re.match(r"W\d+", label).group(0)
            labels[group].add(label)
            sites[group] += 1

    groups = {}
    with open(os.path.join(HERE, "groups.csv"), encoding="utf-8") as f:
        for row in csv.DictReader(f):
            groups[row["group"]] = row
    props = {}
    with open(os.path.join(HERE, "propositions.csv"), encoding="utf-8") as f:
        for row in csv.DictReader(f):
            props[row["proposition"]] = row

    bad = 0
    print("=" * 78)
    print(f"the roll taken apart: {os.path.basename(script)}, {len(lines)} lines")
    print("=" * 78)

    # 1 and 2 - the counts, and the two files against each other
    print(f"groups declared in the script's header : {len(declared)}")
    print(f"groups described in groups.csv         : {len(groups)}")
    only_script = [g for g in declared if g not in groups]
    only_csv = [g for g in groups if g not in declared]
    if only_script:
        print(f"  MISMATCH  in the script, not in groups.csv: {' '.join(only_script)}")
        bad += len(only_script)
    if only_csv:
        print(f"  MISMATCH  in groups.csv, not in the script: {' '.join(only_csv)}")
        bad += len(only_csv)
    silent = [g for g in declared if not labels.get(g)]
    if silent:
        print(f"  MISMATCH  declared but with no assertion call: {' '.join(silent)}")
        bad += len(silent)

    total_labels = sum(len(v) for v in labels.values())
    total_sites = sum(sites.values())
    print()
    print(f"distinct assertion labels : {total_labels}")
    print(f"assertion call sites      : {total_sites}")
    dupes = sorted(
        l for g in labels for l in labels[g]
        if sum(1 for line in lines if not line.lstrip().startswith("#")
               for _, x in CALL.findall(line) if x == l) > 1
    )
    if dupes:
        print(f"labels used at more than one call site: {' '.join(dupes)}")
        print("  so the two totals differ, and the label count is the smaller one")

    print()
    print("group  labels  sites  argues/guards  subject")
    print("-" * 78)
    for g in declared:
        row = groups.get(g, {})
        subject = row.get("subject", "(not in groups.csv)")
        print(f"{g:<6} {len(labels.get(g, ())):>6} {sites.get(g, 0):>6}  "
              f"{row.get('argues or guards', '?'):<13}  {subject[:40]}")

    # 3 and 4 - the propositions
    print()
    print("=" * 78)
    print("the propositions of Part 2, against this file's groups")
    print("=" * 78)
    by_prop = defaultdict(list)
    for g, row in groups.items():
        by_prop[row["proposition"]].append(g)
    order = sorted(declared, key=lambda g: int(g[1:]))
    for p in sorted(props):
        mine = [g for g in order if groups.get(g, {}).get("proposition") == p]
        n = sum(len(labels.get(g, ())) for g in mine)
        argue = [g for g in mine if groups[g]["argues or guards"] == "argues"]
        if mine:
            print(f"{p} (chapter {props[p]['chapter']}): {len(mine)} group(s), {n} labels"
                  f" - {' '.join(mine)}")
            print(f"     argues: {' '.join(argue) if argue else 'none - all of them guard'}")
        else:
            print(f"{p} (chapter {props[p]['chapter']}): NO GROUP IN THIS FILE")
            print(f"     its named check: {props[p]['where its named check lives']}")
    unassigned = [g for g in order if groups.get(g, {}).get("proposition") == "-"]
    print()
    print(f"groups bearing on none of the propositions: {len(unassigned)}")
    print(f"     {' '.join(unassigned)}")
    print(f"     {sum(len(labels.get(g, ())) for g in unassigned)} labels, "
          f"{sum(sites.get(g, 0) for g in unassigned)} call sites")

    print()
    print("=" * 78)
    argues = [g for g in order if groups.get(g, {}).get("argues or guards") == "argues"]
    print(f"of {len(declared)} groups, {len(argues)} argues a proposition: {' '.join(argues)}")
    print(f"the other {len(declared) - len(argues)} guard against a regression")
    print("a label count is a lower bound on a run and is not a coverage figure")
    print("=" * 78)
    return bad


if __name__ == "__main__":
    sys.exit(main())
