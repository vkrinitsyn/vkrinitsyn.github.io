# 02-provisioning-a-node - one POST, a script over SSH, and `ytctl --batch` at its end

**Class: Verified** - the test lines below are suite S11's log in the lab
run of `yui`'s suites (`tests/run.sh`, 2026-12-06 23:53 to 23:58 UTC,
three `dbinvent/yt` 1.21.11 node containers with sshd), read in
`target/suites/s11.log` under the `yui` tree on lab3. The tree run was
`8a808fd` with uncommitted changes, committed as `263e232`; the published
0.4.1 (`f1f521f`) differs from it only in a workflow file. The script and
the handler are quoted from `src/ytc/provision.sh.hbs` and
`src/ytc/node_exec_api.rs` at `f1f521f`. Nothing was run on the authoring
machine.
**Requires:** to read: nothing. To run: `tests/run.sh s11` on the lab's
docker host with the `dbinvent/yt` image.

**Chapter:** 5.02, *`ytctl`: the console installer and operator*
**Supports:** the section *Provisioning: `ytctl --batch` over SSH* - the
script, its last line, the steps the answer reports, and the narrower
install route.

## What it shows

The request, as the test sends it (the node's record trimmed; `n3` is the
fixture's container name, the secrets are placeholders):

```
POST /c/exec/{cid}/provision
{"node_config": {"name": "n3", "uuid": "<node uuid>", "host_addr": "n3",
                 "ssh_port": 22, "yt_port": 0, "user": "root",
                 "use_ssh_pwd": true, "ssh_pwd": "<password>",
                 "url": "postgresql://<user>:<password>@n3:5432/app",
                 "pg_db": "postgres", "pg_user": "", ...}}
```

The script `yui` renders for it, as the template stands at `f1f521f`
(`{{apt_host}}` is the repository host `yui` is configured with):

```sh
#!/bin/bash
set -euo pipefail

[ "$(whoami)" = "root" ] || { echo "Must run as root"; exit 1; }

pg_config --version
command -v curl >/dev/null && command -v gpg >/dev/null || { apt-get update && apt-get install -y curl gpg ca-certificates; }
if ! grep -rqs "{{apt_host}}" /etc/apt/sources.list /etc/apt/sources.list.d/; then
  test -f /usr/share/keyrings/dbinvent.gpg || curl -fsSL https://{{apt_host}}/dev.gpg.key | gpg --batch --no-tty --yes --dearmor -o /usr/share/keyrings/dbinvent.gpg
  echo "deb [arch=amd64 signed-by=/usr/share/keyrings/dbinvent.gpg] https://{{apt_host}} yt-cluster restricted" | tee /etc/apt/sources.list.d/dbinvent.list
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y yt-cluster
{{#if pgbouncer_cfg}}
printf '%s' '{{pgbouncer_cfg}}' | base64 -d | tee /etc/pgbouncer/pgbouncer.ini
{{/if}}
ytctl --batch -U {{pg_user}} -d {{dbname}} -i {{uuid}}{{bind_arg}} --max-prepared-transactions {{max_prepared_transactions}}{{pgb_arg}} --force --silent
```

The template's comment lines are cut. `{{dbname}}` is the node's `pg_db`,
or the URL's database only when `pg_db` is empty; `{{bind_arg}}` is
` --bind :<port>` only when the recorded port is above 1000. Over SSH, `yui`
sends the script as base64 to `/tmp/yt-cluster.sh`, then runs
`sudo -S -p '' /tmp/yt-cluster.sh` with the password and a newline on the
command's standard input.

The answer is a list of steps, each with its name, `success`, `stdout`,
`stderr` and `error`. The test checks two answers: with a wrong SSH
password, `success: false` and the first step `SSH Connect`; with the right
one, `success: true` and the steps

```
["Write provision script", "Run provision script"]
```

after which `/c/test/{cid}/{node}/pg` finds the extension on the node.

## The run

```
running 9 tests
test a1_a_node_is_added_by_its_key_and_its_host_key_pinned ... ok
test a2_a_node_is_added_by_the_clusters_key ... ok
test b1_a_changed_host_key_is_refused_until_accepted ... ok
test c1_install_yt_cluster_over_the_held_ssh ... ok
test c2_provision_a_node ... ok
test d1_setup_pg_user_makes_a_user_that_connects ... ok
test d2_setup_pg_ext_refuses_store_node_and_a_non_admin ... ok
test d3_setup_ext_on_yuis_database ... ok
test e1_test_pg_of_a_node ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 256.48s
```

Two lines before it are cut: an HTTP/2 preface error from the docker
client, and the fixture's `nodes n1 n2 n3 up (cluster <uuid>)`.

## What to look for

- **No parse of the transcript.** The answer carries the script's output as
  text; `success` is its exit status. Nothing in the answer says what
  `ytctl --batch` checked or changed.
- **The password is never an argument.** It is on `sudo -S`'s standard
  input, and the script's text travels as base64, so no quoting of it
  depends on what it contains.
- **The time.** S11 took 256 s for nine tests, most of it two package
  installs over a network; nothing in the suite times a single step.

## What it cannot show

- **A host without APT.** The containers are Debian; the script writes an
  APT source and calls `apt-get`.
- **The script's own output.** The suite asserts the step names and the
  extension afterwards; the log keeps neither the script's output nor
  `ytctl`'s.
- **A page.** The route is reached over HTTP by the suite; no page of 0.4.1
  calls it.

## Source

`tests/node_onboarding_test.rs` and `tests/suites/s11.sh`;
`src/ytc/provision.sh.hbs`; `src/ytc/node_exec_api.rs` (`provision`,
`provision_db`, `sudo_command`, `stdin_for_sudo`) - `yui`, MIT, at
`f1f521f`; the lab run's `target/suites/s11.log`.
