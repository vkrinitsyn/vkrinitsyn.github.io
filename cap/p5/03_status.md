---
published: false
---

# 5.03 The web UI, built in - status

*Not book content.* The R2 evidence tag for every claim the chapter makes,
kept beside it and linked from nowhere. `cap/VERIFY.md` is the queue of the
tags that are not settled evidence; these tables are what it is extracted
from, and when an answer lands the row here and the prose it summarises are
corrected together, in both editions.

"0.4.1" and "the lab run" as defined in `01_status.md`.

| Claim | Status |
|---|---|
| Crate `yui` 0.4.1, MIT; `axum` on `hyper`, `rustls` via `tokio-rustls`; Vue 3, Pinia, `vue-i18n`, Vite; `signon` built in, used with `--sso` | **shipped** - `Cargo.toml`, `LICENSE`, `web/package.json`, `src/ytc/sso.rs` |
| Four forms, `/usr/local/bin/yt-cluster/yui`, licences and SBOM, the table of where and for what | **shipped** - `README.md` §Packages and the image; publish run 47723665764 |
| 0.4.1 published 2026-12-07: deb 7.2 MB, rpm 7.7 MB, tarball 14 MB (14,076,506 bytes), image tags `0.4.1`, `0.4`, `latest` | **shipped** - publish run 47723665764 log (`yui_0.4.1_amd64.deb (7.2M)`, `yui-0.4.1-1.x86_64.rpm (7.7M)`, `yui-0.4.1-x86_64-linux.tar.gz (14M)`, the three `pushed` lines) |
| The publishing run started the image, `/health` answered, setup token in the volume | **tested** (smoke) - same log: `OK dbinvent/yui:0.4.1: /health answers`, `OK ... setup-token in the volume` |
| `publish.yml` runs after `test.yml` passes on `main` | **shipped** - `README.md` §Packages; run 47723665764 event `workflow_run` |
| `build.rs`: table of `web/dist` (dot files out, sorted, `include_bytes!`) plus the icon; nothing into `src/`; nothing read from disk at run time | **shipped** - `build.rs` module doc, `src/web.rs` module doc and `mod files` |
| No `web/dist`: warning, empty table, API only, start prints `web-not-built`; `YUI_REQUIRE_WEB=1` fails the build; set by the Dockerfile and yt-cluster's package builds | **shipped** - `build.rs` comment, `src/web.rs` `mount`, `Dockerfile` line 33 `ENV ... YUI_REQUIRE_WEB=1`; yt-cluster's builds per `README.md` (not read in yt-cluster) |
| Reruns on `web/dist`, the icon, the variable | **shipped** - `build.rs` `rerun-if-changed` (dist, favicon, `build.rs`), `rerun-if-env-changed=YUI_REQUIRE_WEB` |
| UI and server are one version; a UI fix is a new package | **derived** |
| `npm run build` = check-locales, `vue-tsc --noEmit`, `vite build` (base `/v/`, `dist`, emptied) | **shipped** - `web/package.json`, `web/vite.config.ts` |
| check-locales fails on missing/extra key, different placeholders, empty value, a file not imported/registered | **shipped** - `web/scripts/check-locales.mjs` header |
| Six languages; Rust test checks keys, placeholder counts, no em dash, non-English console files load, every named key defined | **shipped** - `src/locale_test.rs` module doc; `locales/`, `web/src/locales/` |
| Language switch in a browser | **tested** - S9 `b1_the_language_switch_changes_the_page`, lab run |
| No record of a human review of translations | **open** - absence |
| Four web routes, mounted after the API | **shipped** - `src/web.rs` `mount`, `src/ytc/mod.rs` `app_with` |
| History-mode paths get `index.html`; an extension not in the build is 404; `..`, `.`, empty, backslash parts are no name | **shipped** - `page`, `is_history_path`, `plain_path` and the `web.rs` unit tests |
| `..` refused 400 before any route, also percent-decoded up to three times | **shipped** - `src/ytc/mod.rs` `path_has_dot_dot`, `reject_dot_dot`; `dot_dot_test.rs` |
| `/` redirects to `/v/` | **tested** - `login_test` `root_redirects_to_vue_app`: `TestYUI` run 47723229542 and lab run `login` |
| `assets/` immutable for a year, the page `no-cache` | **shipped** - `WebFile::into_response`, `web_file` |
| The six headers and their values on every response | **shipped** - `CONTENT_SECURITY_POLICY`, `SECURITY_HEADERS`, `with_security_headers`; unit tests named in Sources |
| Theme by `/v/theme-init.js` because of the CSP; a unit test refuses an inline script in `index.html` | **shipped** - `web/public/theme-init.js` header comment, `web/dist/index.html`, test `the_vue_entry_page_has_no_inline_script` |
| TLS 1.2/1.3, ALPN h2 and http/1.1, aws-lc-rs provider; a bad certificate stops the launch before the port opens | **shipped** - `src/http.rs` `tls_config`, `src/ytc/mod.rs` `launch` |
| The limits table | **shipped** - `src/http.rs` constants |
| Self-signed EC P-256, SHA-256, 100 days | **shipped** - `config.rs` `CURVE`, `gen_new_cfg`, `InstanceConfig::new` (`gen_new_cfg(host, 0, 100)`) |
| `POST /auth/cert` answers 501 | **tested** - S2 `f1_a_certificate_update_is_not_implemented` |
| Nothing renews the certificate; expired after 100 days until the row is changed | **derived** - no renewal code in `src/`; **open** - how an operator replaces it (no documented procedure) |
| The four arguments and `--sso=<file>`; the start's order and exit codes 1-10 as tabled | **shipped** - `src/main.rs` `main` |
| Wrong `--sso` file exits 7 with its place | **tested** - S10 harness, three files (`unknown field`, `superuser`, `not-an-id`), lab run `s10.log` |
| First start's four questions; defaults from `YUI_HOST`/`YUI_BIND`/`YUI_PORT` else `localhost`/`127.0.0.1`/`8083`; no stdin takes defaults | **shipped** - `main.rs` `ask`, `first_run_default` and its doc; `config.rs` `DEFAULT_*` |
| The systemd question when the id was generated | **shipped** - `main.rs` (`c.uuid_gen`, `ask-systemd`) |
| Setup token: 32 random bytes, base64url, `setup-token` beside the key, `0600`, path logged not token, `X-Setup-Token`, constant time, emptied once a user exists, none under `--sso` | **shipped** - `auth.rs` `SETUP_TOKEN_FILE`, `new_setup_token`, `write_secret`, `sync_setup_token`, `setup_token_ok`; `mod.rs` `launch` |
| First Root refused without/with wrong token, made with it, token refused after; Register page in a browser; URL test needs the token before any user | **tested** - S1 `c1`, `c2`, `d1`, `d3`, `e1`; S5 `c1_before_any_user_the_setup_token_is_needed`, lab run |
| `ytctl --ui` unit as `yui`'s README describes | **shipped** as documentation - `README.md`; `ytctl` not read (out of scope) |
| `yui`'s own unit: same arguments, `--sso=<file>` with whole path, single-quoted, `%` doubled, `/usr/lib/systemd/system` or the working directory with commands printed, mode `0640` | **shipped** - `main.rs` `unit_text`, `unit_arg`, `create_systemd_service`, `write_unit_file` and unit tests (not in a read run) |
| Image entrypoint: volume `/var/yt-cluster`, key once, uuid kept, `YUI_BIND=0.0.0.0`, stdin closed, `YUI_DB` required, `YUI_CONFIG` default, `docker exec ... cat` for the token | **shipped** - `dist/entrypoint.sh` |
| `npm run dev` proxies the four prefixes to `API_TARGET`, `secure: false`; no mock server | **shipped** - `web/vite.config.ts` |
| Without `web/dist`, `/` redirects to a 404 | **derived** - `mount` adds the routes regardless; `index` returns 404 with no file |
| Reload drops the proof key, so a new login | **shipped** - `web/src/dpop.ts` header comment |
| No first paint, latency or embed-size measurement | **open** - absence |

## Notes for the editor

- Sections dropped or merged: outline section 10 (`ytctl`'s `ui_identity`) -
  `ytctl` internals, out of scope; `yui`'s side (its key size check and exit
  codes) merged into "Starting". Section 13 ("what the built-in UI does not
  contain", the Ext JS removal) - history, dropped by the author's rule; the
  current gap is a pointer to ch01 and ch14. Section 1's binary size
  (36,212,376 bytes, a local build of 2026-11-29) replaced by the published
  package sizes, which carry their conditions; the local `target/release/yui`
  is now 28,479,904 bytes (2026-12-06) and is not cited.
- Section 8 (API before UI, `/api/v1` mounted) folded into "Four routes" and
  ch01; the outline's note that `vue-plan.md` still says to keep `/api/v1`
  unmounted is a stale-design note, not prose.
- New from the code: the generated certificate is valid for 100 days and
  nothing renews it (with `/auth/cert` a 501); the image's smoke checks in
  the publish run.
- Open items: certificate replacement procedure; translation review; no
  measurement.

## Examples and figures (steps 3 and 4)

| Item | Status |
|---|---|
| `ex/p5/03-the-published-image-starts/` - the smoke check and the publishing lines | **Verified** example; **tested** (smoke) - `Publish yui` run 47723665764 log; `dist/docker-smoke.sh` at `f1f521f` |
| `ex/p5/03-first-run-and-the-setup-token/` - the first-run routes before and after the first Root | **Verified** example; **tested** - lab run, `target/suites/s1.log` (14 passed) |
| `ex/p5/03-a-unit-yui-writes/` - the unit's text, quoting and mode | **Illustrative** example; **shipped** - `src/main.rs` `unit_text`, `unit_arg`, `write_unit_file` and their unit tests at `f1f521f`, no run read |
| Figure 5.03.1 `img/p5-03-build-to-binary.svg` | **shipped** - `web/package.json`, `web/scripts/check-locales.mjs`, `build.rs`, `src/web.rs`; the sizes from the publish run; the image's check **tested** (smoke) |
| Figure 5.03.2 `img/p5-03-start-order.svg` | **shipped** - `src/main.rs`; the `--sso` exit 7 **tested** (S10 harness), the token **tested** (S1) |

Open (steps 3 and 4):

- `/auth/check` answers `do register` / `do login` (S1 `b1`, `d2`); the
  application's guard uses `/auth/mode` and `/auth` instead. The chapter
  names neither route; nothing to correct.
