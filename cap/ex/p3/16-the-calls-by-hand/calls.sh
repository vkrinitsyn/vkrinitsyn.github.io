#!/bin/sh
# Illustrative - not run for the book; no output is shown anywhere for it.
#
# The approval gate of an etcds node, driven by hand with etcdctl, in the
# order of etcd/approval.md: a definition, a held message, votes by level, a
# veto and an override, the release, a withdrawal, and the definition's
# delete. Each account signs in with its own password: etcdctl asks for it.
#
# Needs: one etcds node built with `--features approvals`, serving with
# authentication on and signon's database behind it; in signon, the queue
# `pay` registered as a LABAC resource of the kind `queue`, and the roles
# below given their levels on it (recommenders 3, approvers 4, vetoers 5,
# overriders 6), as signon's documentation shows; and the accounts ROOT,
# PAT, RAE, ANN, BOB, VIC and OVI, PAT holding the role `producers`.
set -eu
: "${ETCDS:?set ETCDS to the node's client address, host:port}"
for a in ROOT PAT RAE ANN BOB VIC OVI; do
  eval ": \"\${$a:?set $a to that account's name}\""
done

as() { who=$1; shift; etcdctl --endpoints="$ETCDS" --user="$who" "$@"; }

# 1. root gates the queue: two different accounts must approve
as "$ROOT" put /approval/pay '{"need": 2}'
as "$ROOT" get /approval/pay

# 2. the producer's grant is the one any producer of the queue needs
as "$ROOT" role grant-permission --prefix producers write /q/pay/p/

# 3. a consumer of its own, in another terminal (acknowledge a delivered
#    message by deleting the key the watch shows):
#      etcdctl --endpoints="$ETCDS" --user="$ROOT" watch /q/pay/c/<a uuid>

# 4. the producer puts as on any queue; the message waits
as "$PAT" put /q/pay/p/k1 'pay 100'
as "$ROOT" get /approval/pay/k1          # the state: need, by, value, votes

# 5. the votes: the value is the action
as "$RAE" put /approval/pay/k1 'comment matches the order'
as "$RAE" put /approval/pay/k1 recommend
as "$ANN" put /approval/pay/k1 approve   # 1 of 2
as "$VIC" put /approval/pay/k1 veto      # the approval collected is dropped
as "$OVI" put /approval/pay/k1 override  # the voting starts again
as "$ANN" put /approval/pay/k1 approve   # 1 of 2
as "$BOB" put /approval/pay/k1 approve   # 2 of 2: into the queue
as "$ROOT" get /approval/pay/k1          # nothing: the state went with it

# 6. a second message, withdrawn by its producer before anyone approves
as "$PAT" put /q/pay/p/k2 'pay 200'
as "$PAT" del /approval/pay/k2

# 7. nothing waits, so root may open the queue again
as "$ROOT" del /approval/pay
