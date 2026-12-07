# 06-a-nodes-record - the fields that reach a node, screened on the way out, pinned and sealed

**Class: Verified** - the test lines below are suites S4 (2026-12-06 23:51
UTC) and S11 (23:53 to 23:58 UTC) in the lab run of `yui`'s suites, read in
`target/suites/s4.log` and `s11.log` under the `yui` tree on lab3. The tree
run was `8a808fd` with uncommitted changes, committed as `263e232`; the
published 0.4.1 (`f1f521f`) differs from it only in a workflow file.
Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s4 s11` on a docker
host; S11 needs the `dbinvent/yt` image.

**Chapter:** 5.06, *Basic configuration requirements*
**Supports:** the section *A node's record* - the fields, the host key
pinned at first login, the cluster key long or absent, every secret
screened in a read and none in clear in the stored row.

## What it shows

A node's record as S11 posts it to add a node (`POST /c/stat/{cid}`; the
secrets are placeholders here):

```json
{"node_config": {"name": "n2", "uuid": "<node id>", "host_addr": "n2", "ssh_port": 22,
                 "yt_port": 0, "rsa_pem": "<the node's private key>", "use_cluster_key": false,
                 "use_ssh_pwd": false, "ssh_pwd": "", "user": "root",
                 "url": "postgresql://<user>:<password>@n2:5432/app",
                 "pg_db": "postgres", "pg_user": "", "pg_pwd": ""}}
```

What the tests assert of it:

| test | what |
|---|---|
| S4 `b1` | a cluster is read with its key as `*****`; renamed; a cluster key shorter than 100 characters refused and the stored one kept; an empty one clears it |
| S4 `c1` | a node added, changed and dropped through `/c/stat/{cid}`; in every read its secrets are `*****` |
| S4 `e2` | `SELECT config FROM public.ytcc_cfg` over SQL: none of the cluster key, the SSH password, the PostgreSQL password, Root's password or the names of the kept cluster and node appears in the stored bytes |
| S4 `z1` | after a restart of `yui`, the cluster and its node are read back, still screened |
| S11 `a1` | a node dropped and added again by its own key: its SSH works, and its host key's fingerprint is recorded |
| S11 `a2` | a node added by the cluster's shared key |
| S11 `b1` | a host key that changed is refused, with both fingerprints, until an Admin accepts the new one |

## The run

```
running 9 tests
test a1_init_makes_the_cluster_of_the_stub_node ... ok
test a2_init_of_an_id_there_already_is_refused ... ok
test b1_a_cluster_is_read_renamed_and_its_key_set ... ok
test c1_a_node_is_added_changed_and_dropped_its_secrets_screened ... ok
test d1_an_unknown_cluster_or_node_is_refused ... ok
test d2_the_local_reads_self_help_version_apt_ping ... ok
test d3_the_reads_of_a_node_that_does_not_answer ... ok
test e1_the_kept_cluster_gets_its_secrets ... ok
test e2_the_stored_config_holds_no_secret_in_clear ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 1 filtered out; finished in 0.50s

== 23:51:38 [s4] restart of yui

running 1 test
test z1_after_a_restart_the_config_is_there ... ok

test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 9 filtered out; finished in 0.06s
```

```
running 9 tests
test a1_a_node_is_added_by_its_key_and_its_host_key_pinned ... ok
test a2_a_node_is_added_by_the_clusters_key ... ok
test b1_a_changed_host_key_is_refused_until_accepted ... ok
[...]
test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 256.48s
```

S4 first, with the harness's restart line between its two runs; S11
second, trimmed.

## What to look for

- **Screened, not removed.** A read says a secret is set by showing
  `*****`; a save that sends `*****` back keeps the stored value (S4 `b1`,
  "screened key kept").
- **The stored row is ciphertext.** `e2` reads the row over SQL, as anyone
  with the database could, and finds no secret in it - the seal of
  `ex/p5/02-the-shared-row/` seen from outside.
- **Trust on first use, then a refusal.** The fingerprint is taken at the
  first good login; a different one later is an Admin's decision.

## What it cannot show

- **The key file's protection.** The row is safe only while the key file
  is; nothing here tests where the file is kept.
- **A page.** The Node data tab shows these records screened (chapter 04);
  no routed page edits them.

## Source

`tests/clusters_config_test.rs`, `tests/node_onboarding_test.rs`,
`tests/suites/s4.sh`, `tests/suites/s11.sh` (`yui`, MIT, at `f1f521f`);
the lab run's `target/suites/s4.log` and `s11.log`.
