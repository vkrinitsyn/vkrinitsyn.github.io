#!/bin/sh
# 09-git-source step 3 - the branch moves while the roll is running.
#
# This is the half of W13 that makes the rest of it evidence. It commits a
# second script onto `rel` - a script the next node would otherwise be due to
# take, because its version is higher than the one the roll started with - and
# re-ships the repository to every node, so no node is reading a stale copy.
#
# Run it after the first node has finished its part and before the last node
# has started. The fixture does exactly that: it waits for the origin's
# `yt:done`, commits, re-ships, and only then waits for the rest.
#
# Needs: the `git` binary, and shell access to wherever the nodes read the
# repository from.
#
#   sh move.sh /tmp/sge_wg
#
# It was NOT run for the book. No output of it is shown.
set -eu

dest=${1:?usage: sh move.sh <directory>}
repo=$dest/repo
T=${T:-sw_t}

g() { git -C "$repo" -c user.name=sge -c user.email=sge@example.invalid \
	-c commit.gpgsign=false -c tag.gpgsign=false "$@"; }

before=$(g rev-parse rel)

g checkout -q rel
printf 'alter table %s add column g2 int;\n' "$T" > "$repo/V40_1__g.sql"
g add -A
g commit -qm two
after=$(g rev-parse rel)
chmod -R a+rX "$repo"

cat <<EOF

  rel before   $before    V40_0__g.sql
  rel now      $after    V40_0__g.sql, V40_1__g.sql

The branch has moved and the repository every node reads has the second
script in it. Nothing told the roll, and nothing should: the commit was
resolved before the first node ran.

What to assert when the roll ends, on every node:

  column g1   present      the commit the roll pinned
  column g2   absent       the commit the branch moved to
  script_tag  $before
              the whole commit, the same on every node's row

The fixture's own form of those three is W13b and W13c.
EOF
