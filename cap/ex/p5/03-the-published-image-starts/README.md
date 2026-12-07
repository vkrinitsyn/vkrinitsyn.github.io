# 03-the-published-image-starts - the check 0.4.1's image passed before it was pushed

**Class: Verified** - the lines below are the log of the `Publish yui`
workflow's run 47723665764 on `DBinvent/ytcluster_ui` (2026-12-07, job
`build-and-publish`, 8 min 8 s), read with
`gh run view 47723665764 -R DBinvent/ytcluster_ui --log`, trimmed where
marked. The run built and published 0.4.1 from `f1f521f`. The check's
script is `dist/docker-smoke.sh` at that commit. Nothing was run on the
authoring machine.
**Requires:** to read: nothing. To run the same check: a docker host and
`bash dist/docker-smoke.sh <image>` from a checkout of `yui`; it pulls
`postgres:16`.

**Chapter:** 5.03, *The web UI, built in*
**Supports:** the section *One binary, one browser* - the four forms of one
version, their sizes, and the smoke check that is the only evidence the
packaged binary starts; and *Running as a service* - the image's volume and
its setup token.

## What it shows

`dist/docker-smoke.sh` does three things to an image before the push, in a
docker network, volume and PostgreSQL of its own, all removed afterwards,
pass or fail:

1. runs `yui --version` in the image and compares the version with the one
   being published;
2. starts PostgreSQL 16 and the image beside it with only `YUI_DB` set,
   and waits up to 60 s for `https://127.0.0.1:8083/health` to answer inside
   the container;
3. checks that `/var/yt-cluster/setup-token` in the volume is not empty.

The image's entrypoint closes standard input, so the first start takes
every default: `127.0.0.1:8083` inside the container, a self-signed
certificate, a key and an instance id made in the volume, and the setup
token beside the key because no user exists.

## The run

```
  OK    dbinvent/yui:0.4.1: yui 0.4.1
  OK    dbinvent/yui:0.4.1: /health answers
  OK    dbinvent/yui:0.4.1: setup-token in the volume
[...]
  [path cut]/yui_0.4.1_amd64.deb (7.2M)
  [path cut]/yui-0.4.1-1.x86_64.rpm (7.7M)
  [path cut]/yui-0.4.1-x86_64-linux.tar.gz (14M)
[...]
Published paks/yui-0.4.1-bf5c2a47.tar.gz (0.4.1, 14076506 bytes, sha256 bf5c2a47ecdd), paks/yui-latest.tar.gz and paks/yui.json
  OK    dbinvent/yui:0.4.1 as built before: sha256:dfa2940b309f
[...]
  OK    pushed dbinvent/yui:0.4.1 (sha256:dfa2940b309f[...]), public
  OK    pushed dbinvent/yui:0.4 (sha256:dfa2940b309f[...]), public
  OK    pushed dbinvent/yui:latest (sha256:dfa2940b309f[...]), public
```

The log's timestamps are cut; the three checks ran at 00:44:56 to 00:45:01
UTC and the last push at 00:45:54. The runner's build paths are cut.

## What to look for

- **The order.** The checks run on the image as built, and the push that
  follows names the same digest (`as built before`), so the image that
  answered is the image that was published.
- **A first start with nobody there.** `/health` answering means the image
  made its key, its row and its certificate with no questions answered.
- **The token, not its value.** The check tests that the file is not empty;
  the log never prints it.

## What it cannot show

- **The deb, the rpm or the tarball starting.** Only the image is started;
  the three packages are built and published.
- **A page.** `/health` is an API route; nothing here loads `/v/`.
- **A sign-in.** The first Root is not made; that is suite S1, beside this
  directory as `03-first-run-and-the-setup-token`.

## Source

`gh run view 47723665764 -R DBinvent/ytcluster_ui --log`;
`dist/docker-smoke.sh`, `dist/entrypoint.sh` and
`.github/workflows/publish.yml` (`yui`, MIT, at `f1f521f`).
