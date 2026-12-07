---
layout: book
book: cap
lang: en
kind: chapter
part: 5
chapter: "03"
order: 503
title: "The web UI, built in"
permalink: /cap/5/03-the-web-ui-built-in/
---

# 03. The web UI, built in

> `yui` is a server and a web application in one file. The Vue application is
> compiled into the binary, the binary serves it over HTTPS on a certificate
> it keeps in its own configuration row, and the same binary runs as a
> service, in a container, or from a terminal. This chapter follows `yui` from
> its build to a running service: how the application gets into the binary,
> which four routes serve it and what every answer carries, how the first
> start goes when nobody is there to answer its questions, and what the
> packages are. The reader should finish able to install `yui`, start it under
> systemd or Docker, get the first user in, and say what a broken or missing
> UI build looks like from outside.

## One binary, one browser

The crate is `yui`, version 0.4.1, MIT-licensed. Its server is `axum` on
`hyper`, with TLS by `rustls` through `tokio-rustls`; the application is Vue 3
with Pinia and `vue-i18n`, built by Vite. `signon`, the account service of
chapter 09, is a crate built into the same binary, used only when `yui` is
started with `--sso`. **Shipped**.

The binary is published in four forms of one version, each with `yui` at
`/usr/local/bin/yt-cluster/yui` and its licence texts and SBOM beside it:

| form | where | built for |
|---|---|---|
| deb | `apt install yui`, the `yt-cluster` distribution of `apt.dbinvent.com` | the build host's glibc |
| rpm | `dnf install yui`, its `yum/el9` | glibc 2.34 |
| tarball | `paks/yui-latest.tar.gz`, unpacked into `/usr/local` | static, musl |
| image | `dbinvent/yui` on Docker Hub | the Dockerfile |

0.4.1 was published in all four on 2026-12-07: a deb of 7.2 MB, an rpm of
7.7 MB, a tarball of 14 MB, and the image tagged `0.4.1`, `0.4` and `latest`.
The publishing run started the image, saw `/health` answer, and found the
setup token in its volume before it pushed it. **Shipped**, and that smoke
check is the only evidence that the packaged binary starts; the suites run a
binary built from the same tree.

Publishing waits for the login tests on the same push: `publish.yml` runs
after `test.yml` passes on `main`.

*Example: `ex/p5/03-the-published-image-starts/`.*

## The application is a table in the binary

`build.rs` walks `web/dist` - the output of the application's build - leaves
out dot files, sorts what it finds, and writes one generated file into the
build directory: a table of every file's path under `/v` and its bytes, by
`include_bytes!`, plus the icon from `static/favicon.ico`. `src/web.rs`
includes that table and serves from it. Nothing is written into `src/`, and
nothing is read from disk at run time: `yui` serves its pages from any working
directory, and a package is the binary and nothing beside it that the UI
needs. **Shipped**.

A build with no `web/dist` gets an empty table. A developer's build goes on
with a warning, and the binary serves the API and no page; at start it prints
that the web UI was not built. A package build sets `YUI_REQUIRE_WEB=1`, and
then the same case fails the build - the Dockerfile sets it, and so do the
yt-cluster package builds. **Shipped**. The build reruns when `web/dist`,
the icon or that variable changes.

The consequence is a coupling worth naming: the UI and the server are one
version. A fix to a page is a new binary and a new package, and there is no
way to run an older server with a newer application or the other way round.

## The front end refuses to build before Vite runs

`npm run build` in `web/` is three steps, and each stops the next:

1. `scripts/check-locales.mjs` compares every locale file with `en.json` and
   fails on a missing or an extra key, a different set of `{placeholder}`
   names, an empty value, or a file the application does not import and
   register;
2. `vue-tsc --noEmit` type-checks the application;
3. `vite build`, with base `/v/`, into `dist`, emptied first.

The languages are six: English, Russian, German, French, Japanese and
Chinese, in `web/src/locales/*.json` for the pages and `locales/*.toml` for
the console messages. A Rust test, `src/locale_test.rs`, checks both sets
again: every language has English's keys, each key the same placeholders as
often as English uses them, no file has an em dash, every non-English console
file loads with texts of its own, and every key the code names is defined in
English. **Shipped**; S9 `b1_the_language_switch_changes_the_page` switches a
page's language in a browser and passed in the lab run, so **tested** for the
switch.

What these checks prove is that the keys line up. They do not read the
translations, and nothing in the repository records a person who did.

## Four routes serve the whole UI

`web::mount` adds four routes, after every route of the API, so the
application's catch-all can never shadow an API path:

| route | answer |
|---|---|
| `/` | a redirect to `/v/` |
| `/favicon.ico` | the icon, or 404 |
| `/v` and `/v/` | `index.html` |
| `/v/{*path}` | a file of the build; for a path with no extension, `index.html`, so the Vue router's history-mode pages survive a reload; anything else 404 |

A path with an extension that is not a file of the build is a 404, never the
index - so a missing script reads as missing, not as an HTML page the browser
then fails to run. A path part that is `..`, `.`, empty, or holds a backslash
is no file's name. Before any route, a request whose path holds `..` - as
sent, or after decoding percent escapes, up to three times over - is answered
400. **Shipped**; the root redirect is **tested** by the login suite's
`root_redirects_to_vue_app`, in GitHub's `TestYUI` run of 2026-12-07 and in
the lab run.

Vite names each asset by its content, so `assets/` is served
`public, max-age=31536000, immutable` and the page itself `no-cache`: a new
build is new names, fetched once, and an old tab picks them up at its next
load of the page.

<figure>
<img src="/cap/img/p5-03-build-to-binary.svg" alt="npm run build as three gated steps, build.rs turning web/dist into a table inside the binary, the four published forms of 0.4.1, and the four routes that serve the application">
<figcaption><b>Figure 5.03.1.</b>
The path from `web/` to a running page: the front end's three gated steps,
the generated table `build.rs` compiles in and what an empty `dist` does,
the four forms 0.4.1 was published in, and the four routes mounted after the
API.
</figcaption>
</figure>

## Every answer carries the same six headers

Every response - a page, an API answer, a refusal, a 404 - carries:

| header | value |
|---|---|
| `Content-Security-Policy` | `default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self' data:; connect-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'` |
| `X-Content-Type-Options` | `nosniff` |
| `X-Frame-Options` | `DENY` |
| `Referrer-Policy` | `no-referrer` |
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains` |
| `Permissions-Policy` | `interest-cohort=()` |

**Shipped**; a unit test asserts them on a page, an API refusal and a path
that is no route.

The policy has a visible effect on the page. Scripts load from `'self'` only,
with no `unsafe-eval` and no inline script, so the theme - light or dark, set
before the first paint to avoid a flash - is a file, `/v/theme-init.js`,
rather than a line in `index.html`, and a unit test fails the build's tests if
`index.html` ever gains an inline script. `connect-src 'self'` means the page
talks to the `yui` that served it and to nothing else; `signon`'s routes are
under the same origin for that reason.

## HTTPS is `yui`'s own

There is no proxy in front of `yui` in its design and no configuration file
for its listener. The certificate and its key are in `yui`'s configuration
row; so are the address and the port. At launch, `tls_config` builds a
`rustls` server on those - TLS 1.2 and 1.3, ALPN offering HTTP/2 and
HTTP/1.1 - and a certificate it cannot use stops the launch before the port
is opened. **Shipped**.

The listener's limits are constants:

| limit | value |
|---|---|
| a request body | 1 MB |
| an idle HTTP/1 connection | closed after 5 s |
| a TLS handshake | 10 s to finish |
| connections at once | 1024; past it, a new one waits in the listener's queue |
| HTTP/2 liveness | a ping every 30 s, closed after 20 s unanswered |
| stop | requests in flight get 5 s |

At its first start `yui` makes its certificate itself: an EC key on P-256 and
a self-signed X.509 certificate for the host name it was given, signed with
SHA-256, valid for 100 days. A browser warns about it, as about any
self-signed certificate. The route meant to replace it, `POST /auth/cert`,
answers 501: **tested** as unimplemented by S2
`f1_a_certificate_update_is_not_implemented`. Nothing in `yui` renews the
certificate, so a `yui` left running past its hundredth day serves an expired
one until someone changes the row. **Derived** from `gen_new_cfg` (called with
100 days) and the 501.

## Starting: four arguments and a few questions

`yui` is started with four values:

```sh
yui --uuid <instance id> --key <key file> \
    --db 'postgresql://user@host/db' --config <schema.table> [--sso=<file>]
```

The start goes in a fixed order, and each failure has its own exit code:

| step | on failure |
|---|---|
| read `--sso=<file>`, strictly, before anything else (chapter 09) | exit 7 |
| parse the arguments | exit 1 |
| read the key file; offer to make one if none is given or found | exit 5 (refused), 6 (unreadable or not writable) |
| the key is exactly 32 bytes | exit 7 |
| connect to `--db` | exit 4 |
| the table: read it, or offer to make it (by `schema_guard`, from `src/schema.yaml`) | exit 3 |
| the row of this instance: read and open it, or make one | exit 10 |
| the port answered at a first start is a number | exit 9 |
| launch: certificate, port, routes | exit 2 |

**Shipped**; `src/main.rs`. A wrong `--sso` file's exit 7, with the place of
the error in its message, is **tested** by S10's harness three times over.

A first start asks four things: whether to make the table, then the host name
the certificate should name, the address to bind and the port. Each question
has a default, and each default can come from the environment: `YUI_HOST`,
`YUI_BIND` and `YUI_PORT`, else `localhost`, `127.0.0.1` and `8083`. With
nothing on standard input - a service, a container - every question takes
its default. The answers, the certificate and an empty user list are sealed
into the new row and stored. **Shipped**.

When `yui` was started without `--uuid` and made an instance id itself, it
also asks, last, whether to write a systemd unit for the start it is about to
make - the next section's second writer.

<figure>
<img src="/cap/img/p5-03-start-order.svg" alt="the nine steps of yui's start as a ladder, each with its exit code, beside the first start's four questions and their defaults and the setup token's life">
<figcaption><b>Figure 5.03.2.</b>
`yui`'s start as a ladder of nine steps with the exit code of each failure;
beside it, what a first start asks and where each default comes from, and
the setup token from its making to its end.
</figcaption>
</figure>

## The first user, and the setup token

A fresh `yui` has no user, and a browser that reaches it is offered the
Register page, whose submission makes the first Root. That is the moment
anyone who can reach the port could take the instance, so the first-run
routes need a second thing only the host's owner has: a one-time token.

While no user exists, `yui` makes 32 random bytes, writes them base64url-
encoded to `setup-token` beside the key file with mode `0600`, and logs the
file's path - never the token. The first-run routes - making the first Root,
registering, and the database checks a setup wizard makes - need it in the
`X-Setup-Token` header, compared in constant time. Once a user exists, the
token is dropped and the file is overwritten empty. Under `--sso` there is no
first run, no token, and the file an earlier start left is emptied.
**Tested**: S1 refuses the first Root without the token and with a wrong one,
makes it with the right one, then refuses the token, and makes the first Root
through the Register page in a browser; S5 refuses a URL test without the
token before any user exists.

*Example: `ex/p5/03-first-run-and-the-setup-token/`.*

## Running as a service

Two things write a systemd unit for `yui`, in the same shape.

On a YT Cluster node, `ytctl --ui` installs the `yui` package and runs it as
`yui.service`, per `yui`'s README: a key and an id made once and kept in
`/var/yt-cluster`, the node's own PostgreSQL over its local socket, and the
table `public.ytcc_cfg`. Nobody answers the first start's questions there, so
it takes `127.0.0.1:8083` and writes the setup token beside the key.

`yui` writes a unit itself when asked at a start that made its own instance
id. The unit's `ExecStart` is `yui` with the same `--uuid`, `--key`, `--db`
and `--config` it was started with, and `--sso=<file>` with the file's whole
path when the start had one - a service that came up on `yui`'s own login
after being configured for `signon` would be a quiet change of who may sign
in. Each argument is single-quoted for systemd, with `%` doubled because
systemd expands specifiers even inside quotes. The unit goes to
`/usr/lib/systemd/system/<name>.service`, or, without the permission, to the
working directory with the commands to move and enable it printed. It is
written mode `0640`, because its `ExecStart` carries the database URL and so
its password. **Shipped**; unit tests fix the quoting, the mode and the
`--sso` argument.

The image is the same arrangement in a container. `dist/entrypoint.sh` keeps
everything in the volume `/var/yt-cluster`: it makes `yui.key` once in
`yui`'s own format, makes or reads `yui.uuid`, binds every address
(`YUI_BIND=0.0.0.0`), and starts `yui` with standard input closed, so a first
start takes its defaults. `YUI_DB` is required; `YUI_CONFIG` defaults to
`public.ytcc_cfg`. The setup token is read with
`docker exec <container> cat /var/yt-cluster/setup-token`. **Shipped**, and
checked by the publishing run as above.

*Examples: `ex/p5/03-a-unit-yui-writes/`,
`ex/p5/03-the-published-image-starts/`.*

## Development runs against a real server

`npm run dev` serves the application at `localhost:5173/v/` and proxies
`/auth`, `/c`, `/health` and `/api/v1` to `API_TARGET`, a running `yui`, with
certificate checking off so its self-signed certificate is accepted. There is
no mock server: a UI change is checked against a real `yui` on a real
PostgreSQL, and the suites do the same with a stub `yt_info()` standing in for
the cluster (chapter 14).

## Where the argument fails

**One version, one binary.** Building the UI in removes a deployment step and
a class of mismatch, and it makes every UI fix a server release.

**A build without the UI still mounts the UI's routes.** `/` redirects to
`/v/`, which is then a 404. A developer who forgot `npm run build` sees an
error page, not a message; the message is in the server's log.

**The certificate expires and is not renewed.** 100 days, no renewal, and the
replacement route is a 501.

**A reload is a sign-out.** The session's proof key lives in the page's
memory, by design (chapter 10), so a reload asks for the password again.

**Nothing is measured.** No first-paint time, no request latency, no size of
the embedded application against the binary without it. The package sizes
above are the only numbers, and they are of the whole program.

**The screens are fewer than the routes.** What the built-in application
shows today is chapter 01's ten pages; the views that exist in the tree and
are not routed are chapter 14's.

## What follows

Chapter 04 is what the cluster page shows of a running cluster and what the
monitoring API offers beyond it. Chapter 09 is the other way in, through
`signon`. Chapter 10 is the session the Register and Login pages start, and
the proof every request after them carries.

## Examples

Two are **verified**: the publishing run's own check of the image, from
GitHub's log of it, and suite S1 as the lab run logged it. One is
**illustrative**: the systemd unit `yui` writes, read from the code, with no
output. `ex/README.md` defines the classes.

- `ex/p5/03-the-published-image-starts/` - what `dist/docker-smoke.sh`
  does to an image before it is pushed, and the publishing run's lines for
  0.4.1: the version, `/health` answering, the setup token in the volume,
  the three packages and their sizes, and the push of the digest that was
  checked. It marks that only the image is started, and no page is loaded.
- `ex/p5/03-first-run-and-the-setup-token/` - the requests a `yui` with no
  user answers and how, before and after the first Root, with the token,
  without it and with a wrong one; and the Register page doing the same in a
  browser. It marks that the token's file is read from the code, not
  checked by the tests.
- `ex/p5/03-a-unit-yui-writes/` - the unit's text with placeholders, the
  quoting its unit tests fix for a percent-encoded password and an `--sso`
  file with a quote in its name, and where the file goes and with what
  mode. It marks that no unit was written for the book.

## Sources

The `yui` repository, `DBinvent/ytcluster_ui` (MIT):

- `Cargo.toml` (name, version, `axum`, `hyper`, `rustls`, `signon`);
  `README.md` §The web UI, §Run as a service, §Packages and the image.
- `build.rs` - the table of `web/dist`, `YUI_REQUIRE_WEB`, the reruns.
- `src/web.rs` - `mount`, `WebFile`, `web_file`, `is_history_path`,
  `plain_path`, `page`, and its tests; `src/ytc/mod.rs` - `app_with` (the
  order), `CONTENT_SECURITY_POLICY`, `SECURITY_HEADERS`, `reject_dot_dot`,
  `path_has_dot_dot`, the tests
  `every_response_carries_the_csp_and_the_frame_is_denied`,
  `the_whole_server_builds_and_every_answer_carries_the_security_headers`,
  `the_vue_entry_page_has_no_inline_script`; `src/ytc/dot_dot_test.rs`.
- `src/http.rs` - the module doc, `BODY_LIMIT`, `KEEP_ALIVE`,
  `HANDSHAKE_TIMEOUT`, `STOP_GRACE`, `MAX_CONNECTIONS`, `H2_PING_EVERY`,
  `H2_PING_TIMEOUT`, `tls_config`, `serve_at_most`.
- `src/main.rs` - `main` (the order and the exit codes), `first_run_default`,
  `unit_text`, `unit_arg`, `write_unit_file`, `create_systemd_service` and
  their tests; `src/schema.yaml`.
- `src/ytc/config.rs` - `gen_new_cfg`, `InstanceConfig::new`,
  `DEFAULT_HOST`, `DEFAULT_BIND`, `DEFAULT_PORT`.
- `src/ytc/auth.rs` - `SETUP_TOKEN_FILE`, `sync_setup_token`,
  `setup_token_ok`, `update_cert` (501).
- `web/package.json`, `web/vite.config.ts`, `web/scripts/check-locales.mjs`,
  `web/public/theme-init.js`, `web/index.html`; `src/locale_test.rs`;
  `locales/*.toml`, `web/src/locales/*.json`.
- `Dockerfile`, `dist/entrypoint.sh`; `.github/workflows/test.yml`,
  `publish.yml`.
- Runs: `TestYUI` 47723229542 (login tests, 4 passed); `Publish yui`
  47723665764 (0.4.1: deb, rpm, tarball, image, the image's smoke checks);
  the lab run of suites login, S1, S2, S5, S9, S10.

External: none.

<!-- nav -->
*[&larr; 5.02 `ytctl`: the console installer and operator](02-ytctl-the-console-installer-and-operator.md) &middot; [up: Part 5](00-part.md) &middot; [5.04 The dashboard &rarr;](04-the-dashboard.md)*
<!-- /nav -->
