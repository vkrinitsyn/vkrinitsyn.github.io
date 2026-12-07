# 12-a-group-per-route - what each of the five groups reaches, in 0.4.1

**Class: Verified** - the test lines below are suite S3's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:51 UTC), read in
`target/suites/s3.log` under the `yui` tree on lab3, with the group checks
of S12, S14 and S16 from the same run (`s12.log`, `s14.log`, `s16.log`).
The tree run was `8a808fd` with uncommitted changes, committed as
`263e232`; the published 0.4.1 (`f1f521f`) differs from it only in a
workflow file. Nothing was run on the authoring machine.
**Requires:** to read: nothing. To run: `tests/run.sh s3` on a docker
host; S12, S14 and S16 need the `dbinvent/yt` image.

**Chapter:** 5.12, *LABAC in the interface*
**Supports:** the section *What `yui` decides today: a group, per route* -
a group and a cluster list decide which cluster a person reads and which
operations they run, and nothing decides rows or fields.

## What it shows

A user is made by Root with a group, which may carry a list of cluster
ids:

```
POST /auth/new           {"login": "<name>", "new_pwd": "<password>"}
PUT  /auth?login=<name>  {"group": {"Admin": ["<cluster id>"]},
                          "pwd": "<password>"}
GET  /auth               200 Admin([<cluster id>])    (as that user)
```

(a group is set only with a password, and only for a user that exists,
`a3`). What the suites assert, group by group:

| group | reaches | refused | test |
|---|---|---|---|
| Root | everything; makes users, sets groups, makes and deletes a cluster | - | S3 `a1`, `c1` |
| Admin of `[A]` | lists and reads `A`; renames `A`; table settings and triggers; `/cmd`, `/sql`, `/ssh`; pause, resume, purge | cluster `B` (403); deleting `A` and making a cluster (Root only); making users | S3 `a2`, `b2`; S12 `b1`; S14 `e1`; S16 `a1` |
| Oper of `[A]` | lists and reads `A` and its nodes; compares tables | renaming `A`, dropping a node, every table write (403) | S3 `b3`; S14 `e1` |
| User of `[A]` | as Oper for reading | as Oper | S3 `b3`; S14 `e1` |
| User of `[]` | every cluster: an empty list is all | - | S3 `b4` |
| Guest | sign in | no cluster listed; `/c/self`, `/c/pg-version`, `/c/help`, every cluster route (403) | S3 `b1`; S14 `e1` |

## The run

```
running 8 tests
test a1_root_makes_a_user_and_gives_it_a_group ... ok
test a2_only_root_makes_users_and_gives_groups ... ok
test a3_a_group_without_a_password_or_of_no_user_is_refused ... ok
test b1_a_guest_reads_no_cluster_data ... ok
test b2_an_admin_reaches_its_own_clusters_only ... ok
test b3_an_oper_and_a_user_read_but_do_not_change ... ok
test b4_an_empty_list_is_every_cluster ... ok
test c1_root_deletes_a_cluster ... ok

test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.23s
```

The group lines of the other suites, from the same run:

```
test b1_only_an_admin_of_the_cluster_execs ... ok                    (S12)
test e1_a_user_reads_an_oper_does_not_change_an_admin_does ... ok    (S14)
test a1_only_an_admin_of_the_cluster_pauses_resumes_or_purges ... ok (S16)
```

## What to look for

- **An empty list is every cluster.** `b4`. That is why chapter 09's file
  refuses a scoped rule without `clusters`.
- **Oper and User read alike here.** What separates them in 0.4.1 is a job
  that writes and a diff's confirmation (chapter 09's table), not anything
  these tests touch.
- **Nothing about rows.** No assertion is about which rows or fields a
  person sees: the shipped routes show clusters, nodes and tables, not an
  application's data.

## What it cannot show

- **A level.** `signon` is built into 0.4.1 without its LABAC part; no
  level is read anywhere.
- **The groups under `--sso`.** These users are `yui`'s own; a group given
  by an `--sso` rule reaches the same checks, with no signed-in run.

## Source

`tests/users_roles_test.rs`, `tests/exec_test.rs`, `tests/tables_test.rs`,
`tests/pause_purge_test.rs`; `src/ytc/config.rs` (`UserClusterGroup`,
`expect`, `may_read`) - `yui`, MIT, at `f1f521f`; the lab run's
`target/suites/s3.log`, `s12.log`, `s14.log`, `s16.log`.
