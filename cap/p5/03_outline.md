---
published: false
---

# 5.03 The web UI, built in - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **The UI is one binary and a browser**
   yui is its own crate and binary (`yui` 0.4.0, MIT, a Vue 3 app on an axum
   server), not a page inside ytserv and not a second control plane: the whole
   operator console is one executable plus a browser. Sources:
   ytcluster_ui/Cargo.toml (name, version, axum 0.8, hyper, tokio-rustls, the
   signon crate built in), README.md §The web UI: the Vue app, built in;
   observed, not measured: target/release/yui is 36,212,376 bytes in the tree
   (built 2026-11-29) against a 256 KB web/dist.

2. **`build.rs` makes `web/dist` a table in the binary, and nothing is read
   from disk**
   The embed mechanism in full: build.rs walks `web/dist`, skips dot files,
   sorts, and writes `$OUT_DIR/web_files.rs` as `WEB_FILES: &[(&str, &[u8])]`
   of `include_bytes!` plus `FAVICON` from static/favicon.ico;
   `rerun-if-changed` on both and on `YUI_REQUIRE_WEB`; nothing is written
   into `src/`. The consequence is the stated property: yui reads no UI file
   from disk and runs from any working directory. Sources: build.rs (whole
   file), src/web.rs module doc and `mod files { include!(...) }`.

3. **A build without the UI is a warning for a developer and an error for a
   package**
   Without `web/dist` the table is empty: a developer's build goes on with
   `cargo:warning=no web/dist`, and `YUI_REQUIRE_WEB=1` turns the same case
   into a build failure - the yt-cluster package builds set it, and
   build_proxy_ui.sh additionally refuses when web/dist/index.html is absent
   and only warns when dist is older than its sources. At runtime the mount
   prints `web-not-built` and serves the API alone. Sources: build.rs,
   yt-cluster/build_proxy_ui.sh, src/web.rs `mount`, locales/en.toml line 66.

4. **The front-end build refuses before Vite runs, and six languages are a
   test, not a review**
   `npm run build` is three gates in order: check-locales.mjs, `vue-tsc
   --noEmit`, then `vite build` (Vite 8, base `/v/`, outDir dist,
   emptyOutDir); the locale checker fails on a missing or extra key, a changed
   `{placeholder}` set, an empty value, or a file i18n.ts does not import. The
   Rust side checks the same six languages again across both locale sets.
   Sources: web/package.json, web/vite.config.ts,
   web/scripts/check-locales.mjs, src/locale_test.rs (locales/*.toml and
   web/src/locales/*.json: en's keys, identical placeholders, no U+2014, every
   key the code names defined in en).

5. **The whole UI is four routes, and a path that is not a file's name gets
   none of them**
   `web::mount` adds exactly four: `/` redirecting to `/v/`, `/favicon.ico`,
   `/v` and `/v/{*path}`; a request is a file of the build (content type from
   the extension, `assets/` immutable for a year, the page `no-cache`), or
   index.html for a history-mode path, or 404 - never the index for a path
   with an extension. `plain_path` and `is_history_path` refuse `..`, `.`, a
   backslash and dot files, and `reject_dot_dot` answers 400 before any route,
   with the security headers, including percent-encoded forms. Sources:
   src/web.rs (routes, `WebFile`, three tests), src/ytc/dot_dot_test.rs.

6. **Every answer carries the same six headers, and that moved one script out
   of the page**
   `SECURITY_HEADERS` on every response: a CSP with `script-src 'self'`, no
   `unsafe-eval`, `frame-ancestors 'none'`, plus nosniff, `X-Frame-Options:
   DENY`, no-referrer, HSTS and the Permissions-Policy Rocket's Shield used to
   send. The CSP is why the theme is set by `/v/theme-init.js` instead of an
   inline script, which the built index.html shows. Sources: src/ytc/mod.rs
   `CONTENT_SECURITY_POLICY`, `SECURITY_HEADERS`, and the test
   `every_response_carries_the_csp_and_the_frame_is_denied`;
   web/public/theme-init.js; web/dist/index.html.

7. **HTTPS is yui's own, on the certificate in its config row**
   There is no `Rocket.toml` and no fronting server in the contract:
   `tls_config` builds rustls on a named aws-lc-rs provider from the config's
   certificate and key and fails the launch before the port is opened; the
   address and port come from the same row; the listener's limits are stated
   constants (1 MB JSON body, 5 s keep-alive, 10 s handshake, 1024
   connections, HTTP/2 ping every 30 s with a 20 s timeout, 5 s stop grace).
   Sources: src/http.rs (module doc, constants, `tls_config`,
   `serve_at_most`), src/ytc/mod.rs `launch`.

8. **The API mounts before the UI, and the UI's catch-all is last**
   `app_with` mounts health, auth, node_api, testing, exec, setup, tabl, job,
   diff and purge, then `/api/v1`, then the web app, so `/v/{*path}` cannot
   shadow an API route; signon's routes are nested only with `--sso`, behind
   their own origin guard. `/api/v1` is now mounted and every route is a POST
   taking cluster and node ids in a JSON body, with PostgreSQL URLs resolved
   on the server - which closes vue-plan.md's F7/D4, where the plan still says
   to keep it unmounted. Sources: src/ytc/mod.rs `app_with`, src/api/mod.rs
   module doc and `routes()`, vue-plan.md §§2c, 7, 8.

9. **`ytctl --ui` installs it as `yui.service`, and yui writes the same unit
   itself**
   Two writers, one unit shape. ytctl's `--ui` installs the `yui` binary from
   the package beside ytserv and an ExecStart of four arguments - instance id,
   key file, this node's catalog over the Unix socket, and `public.ytcc_cfg` -
   asserted verbatim in a test. yui's own interactive path asks `ask-systemd`,
   writes `<exe>.service` into /usr/lib/systemd/system or falls back to the
   working directory with the move and enable commands printed; the file is
   0640 because ExecStart carries the database password, and `unit_arg`
   single-quotes and doubles `%` after a percent-encoded password broke the
   unit (fixed 2026-11-10). Sources: yt-cluster/ytctl/src/consts.rs
   (`YT_UI_*`), ytctl/src/actions/server_install.rs (`ui_exec` and its test),
   src/main.rs (`unit_text`, `create_systemd_service`, `unit_arg`,
   `write_unit_file` and their tests).

10. **The key and the instance id are kept, or the clusters go with them**
    `ui_identity` makes `yui.key` (32 random bytes, base64 between `-----BEGIN
    KEY-----` lines, mode 0600, the service user's) and `yui.uuid` once in the
    working directory and keeps both across installs, because the id names
    yui's config row and the key is the only thing that reads it; a key
    present without its id is refused with the recovery instruction rather
    than replaced, and a dry run makes neither. On yui's side the key must
    decode to exactly 32 bytes or the process exits 7, and a missing file
    offers to generate one or exits 5. Sources:
    ytctl/src/actions/server_install.rs (`ui_identity`, `ui_key_text`,
    `UI_NEW_UUID`), src/main.rs key handling and exit codes, vue-plan.md §4.1.

11. **Under systemd nobody answers the first-start questions**
    At its first start yui creates the config table and its row from the
    defaults of the questions it would otherwise ask - 127.0.0.1:8083, HTTPS,
    a self-signed certificate for the host - and stores them so the next start
    keeps that certificate; a row the ytctl TUI made arrives with no
    certificate, address or port and gets all three while the TUI's own fields
    are left untouched. The same start writes `setup-token` (mode 0600) beside
    the key file and logs the path, never the token; the first-run routes need
    it in `X-Setup-Token`, and the file is emptied once a user exists (and
    left empty under `--sso`, which has no first run). Sources: README.md §Run
    as a service, src/ytc/config.rs `DEFAULT_BIND`/`DEFAULT_PORT` and
    `a_config_the_tui_made_gets_a_certificate_an_address_and_a_port`,
    src/ytc/auth.rs `sync_setup_token`/`setup_token_ok` and their tests,
    src/ytc/mod.rs `launch`, web/README.md §Setup token.

12. **Development is a proxy to the real server, not a second one**
    `npm run dev` serves the app at localhost:5173/v/ and proxies `/auth`,
    `/c`, `/health` and `/api/v1` to `API_TARGET` with `secure: false`, so the
    self-signed certificate is accepted and no mock server exists; login works
    in dev because cookies are shared by host and not by port. The practical
    rule that follows: there is no way to run the UI against a stub, so a UI
    change is checked against a real yui and a real PostgreSQL. Sources:
    web/vite.config.ts, web/README.md §Run in development.

13. **What the built-in UI does not contain**
    The Ext JS console it replaced is gone, not hidden: 13 JS files (5,801
    lines), app.css, index.html, static/cluster/, static/index.html and the 36
    generated static handlers were removed 2026-11-14, the commercial Ext JS
    7.8 copy was never in the repository, and the screens it had that the Vue
    app lacks - this host, cluster and node creation, the add-node wizard, SQL
    and SSH terminals, tables and triggers, jobs, data diff, user admin - are
    simply out of the UI until phases 2-8 port them. The written chapter must
    also say that web/README.md's own layout list is behind the code (four
    views listed, six in web/src/views, including the two signon views).
    Sources: README.md, TODO.txt §[web], vue-plan.md §§1, 2b, 5 and decision
    D6; web/README.md against web/src/views and web/dist/assets.

14. **Where the argument fails**
    Real concessions from the sources: phase 1's sign-off is explicitly not
    done (phone width with a 16 px gutter, dark-theme parity, a live run
    against a server, the locales) - vue-plan.md §5; building the UI in means
    a UI fix is a rebuild and a package, and build_proxy_ui.sh only warns when
    dist is stale and packs it as it is; without web/dist the four routes
    still mount, so `/` redirects to a 404; the DPoP key pair lives in memory,
    so a page reload asks for a login again (F4), and the job and diff
    registries are lost on restart (F5); purge and pause are stubs that answer
    200 (F3); the only test that starts yui for real is `#[ignore]` and needs
    `YTCTL_YUI`, and its match string still looks for `launching rocket at
    ...` while locales/en.toml now logs `launching the web server at ...`, so
    it would not pass as written; nothing is measured - no first paint, no
    request latency, no size the embed adds, and one 195 KB JS chunk that
    nobody has profiled. Sources: vue-plan.md §§5, 7; build_proxy_ui.sh;
    ytctl/src/tui/db.rs `yui_listens`; locales/en.toml line 64;
    web/dist/assets.

15. **What follows**
    Hands off deliberately: what the operator must see in five seconds is
    chapter 04, the typed editor over one cell of yt_config is chapter 05,
    sign-in through signon and the `--sso` rules are chapter 09, bearer tokens
    against proof of possession is chapter 10, and the phase-by-phase state of
    the Vue port is chapter 14. Source: cap/PLAN.md §4 Part 5 table.

## What no source provides

- No image of the Vue app exists anywhere in the sources - no screenshot, no
  mock-up. The part's figure budget (~18, 'the most visual') cannot be met for
  this chapter from source material; figures must be drawn (the
  build-to-binary pipeline, the four routes and their three answers, the
  unit's four arguments) or produced by actually running yui and capturing it.
- No measurement of what the embed costs. The sources give the whole release
  binary (36,212,376 bytes, one developer build in the tree) and the dist
  directory (256 KB, 195,330 bytes of it one JS chunk), but no before/after
  size, no first paint, no request latency for /v, and no memory figure.
  Everything in the chapter about serving is 'shipped' and 'tested by unit
  test', never 'measured'.
- No verified live browser run. vue-plan.md §5 lists phase 1's remaining
  checks as not run, and the one integration test that starts yui against real
  PostgreSQL (ytctl/src/tui/db.rs live_yui_starts_on_a_config_the_tui_saved)
  is #[ignore] and gated on the YTCTL_YUI environment variable. No source
  records a passing run of it.
- No upgrade or rollback story for the built-in UI. Content-hashed asset names
  and the no-cache page are in the code, but no source says what happens to an
  open browser session across a yui package upgrade, or how a bad UI build is
  rolled back.
- No deployment guidance around the self-served HTTPS: nothing says whether
  yui is meant to sit behind a reverse proxy, what HSTS with a self-signed
  certificate means for an operator's browser, or how the certificate is
  replaced (POST /auth/cert is unimplemented!() and unmounted).
- No service story off Linux. README.md says yui 'runs on windows, manage
  linux nodes', while create_systemd_service and write_with_mode are Unix-only
  (std::os::unix) and the only installer path is ytctl --ui writing a systemd
  unit. How yui runs as a service on Windows is in no source.
- No CI that builds web/dist. build_proxy_ui.sh states npm run build is done
  'by hand, not here', and .github/workflows carries an audit job; nothing
  guarantees a package's embedded UI matches web/src at the commit it was cut
  from.

## In the contract, in no source read

- The plan row's thesis is fully supported, but its source list is not:
  'ytcluster_ui/README.md' alone supports perhaps a third of the chapter. The
  serving contract, the build chain, the listener, the unit and the
  first-start defaults come from build.rs, src/web.rs, src/http.rs,
  src/main.rs, src/ytc/mod.rs, src/ytc/config.rs, web/package.json,
  web/vite.config.ts, web/README.md and ytctl/src/actions/server_install.rs -
  the plan entry should be widened to name them rather than the chapter
  narrowed.
- 'Shipped inside the binary' cannot be priced from any source: no measurement
  attributes binary size, start-up time or memory to the embedded UI.
- Running yui as a service anywhere but Linux/systemd is unsupported, although
  the README claims yui runs on Windows.
- That a released package always carries a current UI is unsupported:
  build_proxy_ui.sh warns about a stale web/dist and ships it anyway, and no
  automated build produces dist.
- Any claim that the UI is usable on a phone, or has dark-theme parity, is
  unsupported: vue-plan.md §5 lists both as checks not run.
- Any claim that the Vue app reaches parity with the Ext JS console is
  unsupported and contradicted by its own sources: phases 2-8 are not started
  (vue-plan.md §5, TODO.txt [web]).

## On the sources

All sources named by the plan row were found and read; nothing was missing.
Primary: ytcluster_ui/README.md (7,800 bytes - §§'The web UI: the Vue app,
built in', 'Run as a service', 'One config with ytctl's TUI'), build.rs
(3,481), src/web.rs (9,082, including its four tests), src/http.rs (21,805 -
constants, tls_config, serve_at_most), src/ytc/mod.rs (14,723 - app_with,
launch, SECURITY_HEADERS, CONTENT_SECURITY_POLICY), src/main.rs (35,154 - key
handling, unit_text, create_systemd_service, unit_arg, write_unit_file),
src/ytc/auth.rs (setup-token: SETUP_TOKEN_FILE, sync_setup_token,
setup_token_ok and tests), src/ytc/config.rs (DEFAULT_BIND 127.0.0.1,
DEFAULT_PORT 8083, the TUI-made-row test), src/ytc/dot_dot_test.rs,
src/locale_test.rs, src/api/mod.rs, Cargo.toml, TODO.txt, vue-plan.md (52,070
- §§0, 1, 2b, 2c, 2d, 4, 5, 7, 8), web/README.md, web/package.json,
web/vite.config.ts, web/scripts/check-locales.mjs, web/public/theme-init.js,
web/dist/ (index.html 617 bytes, 11 assets, 256 KB total), locales/en.toml and
ru.toml, release-notes/0.4.0.md, version.md. Service side:
yt-cluster/ytctl/src/consts.rs, ytctl/src/actions/server_install.rs (ui_exec,
ui_identity, ui_key_text and tests), ytctl/src/tui/db.rs (yui_listens,
live_yui_starts_on_a_config_the_tui_saved), yt-cluster/build_proxy_ui.sh.
Three places where the docs are behind the code, so the chapter must prefer
the code and say so: (1) vue-plan.md F7/D4 says keep /api/v1 unmounted, but
src/ytc/mod.rs mounts it and src/api/mod.rs resolves URLs server-side from ids
in a JSON body - F7 is closed; (2) vue-plan.md F6 warns about an uncommitted
ytctl path dependency, which is not in Cargo.toml now ('2026-11-11: yui no
longer builds ytctl', src/api/mod.rs), so every 'back by ytctl lib' verdict in
that plan is design, not code; (3) web/README.md's Layout section lists four
views while web/src/views holds six (SsoAccountView.vue, SsoConfirmView.vue),
and vue-plan.md's whole §2 is written against Rocket, with a note at the top
redirecting the reader to the axum code. One stale test worth reporting as
content: ytctl's yui_listens matches the log line 'launching rocket at
https://localhost:<port> ' while locales/en.toml line 64 now reads 'launching
the web server at https://%{host}:%{port} ...', so the ignored live round-trip
check would not pass as written. Status vocabulary for this chapter: the
embed, the four routes, the path refusals, the security headers, the TLS
listener, the unit writers and the setup token are shipped and covered by unit
tests in the repository; the ytctl--yui round trip is tested but opt-in and
currently stale; nothing here is measured; phases 2-8, the no-code
applications and the flow engine are design.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Интерфейс - это один бинарник и браузер
2. build.rs превращает web/dist в таблицу внутри бинарника, и с диска не
   читается ничего
3. Сборка без интерфейса: разработчику - предупреждение, пакету - ошибка
4. Сборка фронтенда падает раньше Vite, а шесть языков держит тест, а не
   рецензент
5. Весь интерфейс - это четыре маршрута, и путь, не похожий на имя файла, не
   получает ни одного
6. Каждый ответ несёт одни и те же шесть заголовков, и из-за этого один скрипт
   ушёл из страницы
7. HTTPS поднимает сам yui, на сертификате из своей строки конфигурации
8. API монтируется раньше интерфейса, а его catch-all - последним
9. ytctl --ui ставит его как yui.service, и тот же юнит yui пишет сам
10. Ключ и идентификатор экземпляра сохраняются, иначе кластеры уходят вместе
    с ними
11. Под systemd на вопросы первого запуска не отвечает никто
12. Разработка - это прокси к настоящему серверу, а не второй сервер
13. Чего во встроенном интерфейсе нет
14. Где довод не работает
15. Что дальше
