#!/usr/bin/env python3
# 08-two-databases-one-text - the skip list done by hand, for the command-line
# half of run.sh.
#
# THIS IS NOT A TOOL AND IT IS NOT THE PRODUCT. It exists to make one point:
# `snapshot_text(cfg, skip, log)` takes a list of schema-qualified table names
# and no sge subcommand does, so from the command line the only way to leave a
# database's own bookkeeping table out of the comparison is to cut it out of
# the text afterwards - and cutting a block out of YAML by indentation is
# exactly the kind of thing a comparison should not have to do.
#
# It drops the `- table:` blocks whose tableName is the one named, from every
# schema, in place. It knows sge's snapshot layout and nothing else: two
# spaces before `- table:`, six before its keys, and a schema starting at
# column zero with `- `.
#
# And it is not even equivalent to the skip list. A schema whose only table it
# drops is left with a bare `tables:` key, where the library leaves an empty
# map and the snapshot says `tables: []`. The two texts are the same schema
# and are not the same text, which is the shape of every hand-rolled
# normalisation: it has to agree with the writer about things nobody wrote
# down. It was checked against sge/examples/sql-and-yaml/test_result.yaml,
# dropping sge_history, which is the only check behind it.
#
# Run: python3 drop_table.py <snapshot.yaml> <tableName>

import sys

if len(sys.argv) != 3:
    sys.exit("drop_table.py <snapshot.yaml> <tableName>")

path, name = sys.argv[1], sys.argv[2]
want = "tableName: " + name

with open(path) as f:
    lines = f.read().splitlines(keepends=True)


def starts_block(line):
    return line.rstrip() == "  - table:"


def ends_block(line):
    # the next table of this schema, or the next schema
    return starts_block(line) or line.startswith("- ")


out, i, dropped = [], 0, 0
while i < len(lines):
    if not starts_block(lines[i]):
        out.append(lines[i])
        i += 1
        continue
    j = i + 1
    while j < len(lines) and not ends_block(lines[j]):
        j += 1
    block = lines[i:j]
    if any(line.strip() == want for line in block):
        dropped += 1
    else:
        out += block
    i = j

with open(path, "w") as f:
    f.writelines(out)

print("{}: dropped {} table block(s) named {}".format(path, dropped, name))
