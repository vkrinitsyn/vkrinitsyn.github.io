#!/bin/sh
# 09-git-source step 1 - the repository every node will clone.
#
# The shape is W13's, from yt-cluster-lite/tests/topology/38_sge_worker.sh: a default
# branch holding no script at all, and the scripts on a branch called `rel`
# which is not the default. That is deliberate. A node that cloned shallowly
# would hold the remote's HEAD alone and would not have `rel` in it until it
# fetched, so a roll from `rel` only works if the fetch-by-hash path works.
#
# Run on: the node a roll will be started from, which is the node that has to
# be able to reach the repository. In the fixture each node is given its own
# copy over file://; in production this is one URL every node can reach.
#
# Needs: the `git` binary. No network - the URL this builds is file://.
#
#   sh origin.sh /tmp/sge_wg         # <- the directory the nodes read from
#
# It was NOT run for the book. No output of it is shown.
set -eu

dest=${1:?usage: sh origin.sh <directory>}
repo=$dest/repo
T=${T:-sw_t}

# a fixed identity and no signing, whatever the operator's own git config says:
# the fixture does the same, so that the commits do not depend on the machine
g() { git -C "$repo" -c user.name=sge -c user.email=sge@example.invalid \
	-c commit.gpgsign=false -c tag.gpgsign=false "$@"; }

rm -rf "$repo"
mkdir -p "$repo"
git init -q -b main "$repo"

# main: nothing a loader would run. A roll that quietly fell back to the
# remote's default branch would therefore apply nothing and look like a
# success, which is the failure this shape is built to catch.
printf 'not a script\n' > "$repo/README"
g add -A
g commit -qm base

# rel: the one script of this roll
g checkout -q -b rel
printf 'alter table %s add column g1 int;\n' "$T" > "$repo/V40_0__g.sql"
g add -A
g commit -qm one

first=$(g rev-parse HEAD)
chmod -R a+rX "$repo"

cat <<EOF

the repository is at $repo

  default branch   main      README only
  roll branch      rel       V40_0__g.sql
  rel's commit     $first

  the URL for source_git:
      file://$repo

  the whole commit is what every node's row must end up holding - not the
  branch name, and not a short form of it. Twelve hex digits of it:
      $(printf '%s' "$first" | cut -c1-12)
EOF
