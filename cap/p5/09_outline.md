---
published: false
---

# 5.09 Sign-in through `signon` - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 27 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **What yui's own login is, and why `--sso` exists**
   Settles what is being replaced: yui's users live as a login-to-(hash,
   group) map inside the encrypted config row, the hash is SHA3-512 under one
   constant salt with no KDF, the session is an HS256 JWT in a private cookie,
   and the first account to register becomes Root behind a setup-token file -
   so the pre-SSO login is an access gate, not an account system. Sources:
   ytcluster_ui/vue-plan.md §'Users'/'Sessions'/'DPoP' (the audit of the
   ExtJS-era auth model), yt-cluster/secrets.md §yui table and finding W8,
   ytcluster_ui/src/ytc/auth.rs, ytcluster_ui/README.md §'Run as a service'
   (the setup token).

2. **One flag, and the doors it closes**
   Settles the exact extent of the switch, route by route: with `--sso` yui's
   own cookie is not read at all, `PUT /auth/login`, `/auth/new` and `POST
   /auth` answer 409, `/auth/check` always answers 401 'do login' and never
   'do register', the first-run 417 is gone, `POST /c/setup/ext` is shut, and
   a setup token an earlier start left beside the key file is emptied rather
   than left usable. Sources: ytcluster_ui/src/ytc/auth.rs (`authenticate`,
   `OwnAccounts`, `first_run_check`, `check_new`, `sync_setup_token`),
   ytcluster_ui/src/ytc/sso.rs integration test
   `with_sso_a_caller_is_signons_session_and_gets_the_files_group`,
   locales/en.toml `sso-own-accounts-off`.

3. **The file is the whole policy, and it is read before anything else**
   Settles the start contract: `--sso=<file>` is read as the first thing main
   does, a file that cannot be read or does not parse exits 7 before any
   database is opened, `deny_unknown_fields` makes an unknown key fatal, every
   refusal names its place ('map 2: as ...'), and only the one spelling is
   accepted - `--sso file`, `-sso=f`, `--SSO=f` and `--sso-file=f` are errors
   rather than a silent start on yui's own login. Sources:
   ytcluster_ui/src/ytc/sso.rs (`from_args`, `SsoConfig::parse`, tests
   `the_flag_names_a_file_that_must_be_right` and
   `a_wrong_file_is_refused_with_its_place`), src/main.rs lines 74-82.

4. **A rule names an address or a role, and the first one decides**
   Settles the mapping: `[[map]]` takes `user` (the account's address,
   lower-cased) or `group` (a role the account holds in signon) - one of the
   two, never both - and `as`, the yui group; the first rule that names an
   account wins, so stronger rules go first, and a name appearing in two rules
   stops the start because the second would never be read. Sources:
   ytcluster_ui/sso.sample.toml, src/ytc/sso.rs (`RuleFile`, `Who`,
   `group_of`, test `the_first_rule_that_names_an_account_gives_its_group`),
   ytcluster_ui/README.md §'Sign-in through signon'.

5. **Five groups, and the scope three of them must state**
   Settles what each group may do and why the scope cannot be omitted: Root
   changes everything including others' access, Admin reaches clusters over
   SSH to install nodes, Oper reconfigures them through psql, User is a
   non-superuser psql, Guest reads the stat UI; admin/oper/user must write
   `clusters = [ids]` or `clusters = "all"`, because yui's own check reads an
   empty list as every cluster - a rule that said nothing would be the widest
   one there is. Sources: ytcluster_ui/src/ytc/config.rs (`UserClusterGroup`,
   `expect`, `check_acc`), src/ytc/sso.rs (`yui_group`, the 'needs
   clusters'/'clusters is empty'/'takes no clusters' refusals).

6. **The accounts become rows in yui's own database**
   Settles where the identities land: `signon::migrate` applies signon's
   schema into yui's own database (schema `public`) at start through
   schema_guard, its routes mount at `/api/account`, its housekeeping sweep is
   spawned - and because nothing is shared between signon sites but the code,
   a database another signon site also writes gives yui that site's accounts,
   roles and sessions. Sources: ytcluster_ui/README.md §'Sign-in through
   signon' (first bullet), src/ytc/sso.rs `start`, src/ytc/mod.rs
   `app_with`/`launch`, signon/README.md §Schema and §Architecture,
   signon/DESIGN.md §7 ('cross-site SSO: explicitly not a goal').

7. **The providers are the environment's, and three of them need a mail
   relay**
   Settles how a person actually signs in: the seven providers come from
   `OAUTH_<P>_CLIENT_ID`/`_SECRET` in yui's environment (Apple by a .p8 key),
   a provider with no credentials simply has no button, the way back is
   `<base_url>/api/account/oauth/<provider>/callback`, and Microsoft, Amazon
   and Facebook park a pending identity that finishes only with a mailed
   six-digit code - so without `EMAIL_HOST`/`EMAIL_PROVIDER` their sign-in
   cannot complete and `allow_password` refuses to start at all. Sources:
   ytcluster_ui/README.md §'Sign-in through signon' (last bullet),
   src/ytc/sso.rs (`mail_configured`, `start`), signon/README.md §Environment
   and §SSO, signon/DESIGN.md §5.

8. **The rules name addresses, so the address must be vouched for**
   Settles the one real attack on this design and the three guards against it:
   a rule keys on an address, Microsoft's `email` is whatever a tenant
   administrator set and carries no `email_verified` (the nOAuth takeover), so
   `allowed_domains` holds every rule to addresses of named domains,
   `default_group = "guest"` is refused without them because it would
   otherwise admit anyone any provider signs in, and an account with no
   address at all gets no group. Sources: signon/DESIGN.md §5 (2026-10
   additions), ytcluster_ui/src/ytc/sso.rs (`group_of`, `Denied::Domain`, the
   `needs security.allowed_domains` refusal, `caller`), sso.sample.toml
   §security.

9. **Every request asks signon again**
   Settles the revocation contract: the caller is signon's session read from
   the database on every request and the yui group is recomputed from the
   file's rules each time, so a suspended account or a deleted session is out
   at once and nothing is cached in a token - the opposite of the
   JWT-carries-roles pattern signon's design rejects by name; no session is
   401, a session whose account no rule names is 403. Sources:
   ytcluster_ui/src/ytc/sso.rs (`Sso::caller` and the test's suspend/delete
   assertions), signon/README.md §'Using it' (`CurrentUser` re-reads roles per
   request), signon/DESIGN.md §1 ('claims that carry verified and roles').

10. **A cookie, not a bound token: the origin guard stands in for DPoP**
    Settles what protects the session once SSO is on: yui's own path can bind
    a login to a browser-held DPoP key, signon has no DPoP at all, and with
    `--sso` yui's cookie branch is never reached - so the defence is signon's
    HttpOnly/SameSite=Lax/Secure cookie plus yui's origin guard, which refuses
    any non-GET/HEAD/OPTIONS request whose Origin is not in `allowed_origins`,
    including an unreadable one or two of them, while a request with no Origin
    (a tool) goes through. Sources: ytcluster_ui/src/ytc/sso.rs
    (`origin_guard`, `origin`, the odd-origin test cases), src/ytc/auth.rs
    (`authenticate`, `verify_dpop_key`), signon/DESIGN.md §4 (cookies, and the
    guard's two exemptions).

11. **What the interface is allowed to know**
    Settles the second half of the chapter's contract: `GET /auth/mode` tells
    the Vue app three things - whether SSO is on, where the account root is,
    whether a password is allowed - and `GET /auth` returns one group string
    ('Root', 'Oper([id])'); the UI never sees the rules, the other accounts or
    a permission list, it accepts an account root only if it is a path of this
    site and a provider href only under that root, it shows 'no access' for a
    403 rather than guessing, and a failed mode read is left unknown instead
    of falling back to 'own login'. Sources: ytcluster_ui/src/ytc/auth.rs
    `mode`, web/src/api.ts (`isAccountRoot`, `mode`, `providers`),
    web/src/stores/session.ts (`check`, `applyFailure`),
    web/src/views/LoginView.vue.

12. **signon's data key comes from yui's key file**
    Settles the key chain and the gap it does not close: one key per purpose
    is derived from `yui.key` by HKDF-SHA256 (`yui-signon-data/1` among them),
    SSO refuses to start without that data key and refuses one under 32 bytes,
    which is what keeps a mailed code as `HMAC(data key, H1)` and the PKCE
    verifier stored nowhere (secrets.md V4 and V5, both marked fixed) - while
    A4 stays open: `yui.key` is still a root of its own beside the cluster's
    store. Sources: ytcluster_ui/src/ytc/config.rs (`SIGNON_DATA`,
    `purpose_key`), src/ytc/mod.rs `launch`, release-notes/0.4.0.md,
    yt-cluster/secrets.md §yui, §signon and findings V4, V5, A4, W6.

13. **What is tested, and on what**
    States the status honestly: the file's reading, the group mapping, the
    origin and password-path rules and the flag's spellings are unit-tested;
    the whole path - a real session cookie, a role granted with
    `signon::grant_role`, the 409s, the 404 password routes, the cross-origin
    refusal, suspension and the emptied setup token - is one in-process test
    against a scratch Postgres that skips with a note unless `SIGNON_TEST_DB`
    is set (and fails loudly if it is set and unreachable); signon's own
    41-check smoke suite belongs to a site, not to the repository, and no
    measurement of any kind exists for this path. Sources:
    ytcluster_ui/src/ytc/sso.rs §tests, signon/README.md §Tests.

14. **Where the argument fails**
    Concedes what the sources themselves concede: signon does not read an
    identity provider's groups (Entra ID, LDAP), so every role is granted by
    hand; there is no MFA anywhere in signon and the console inherits whatever
    the provider enforces; the policy file is read only at start, so a rule
    change is a restart; `ytctl --ui` writes a unit with no `--sso`, so SSO is
    an operator's own step and the unit yui rewrites is the only thing that
    carries the flag forward; a start with no Root rule is a warning, not a
    refusal, and leaves nobody able to change the setup; yui builds signon
    with `oauth` alone, so SAML, the SSO broker and labac are not in this
    binary; and the per-request lookup is a database round trip whose cost is
    derived, never measured. Sources: ytcluster_ui/README.md §'Sign-in through
    signon' (the group bullet), signon/DESIGN.md §7, src/ytc/sso.rs
    (`from_args`, `names_a_root`), locales/en.toml `sso-no-root`,
    ytcluster_ui/Cargo.toml (signon features),
    yt-cluster/ytctl/src/actions/server_install.rs.

15. **What follows**
    Hands off the three questions this chapter deliberately does not answer:
    the bearer-against-proof-of-possession argument and whether an operator
    console needs DPoP (ch. 10), approvals as a modelled process signed by an
    account in a signon role (ch. 11, from ytcluster_ui/TODO.txt §flows), what
    a user at a given level may see and why the UI must not be the thing that
    decides (ch. 12), and the record of who did what (ch. 13). Sources:
    cap/PLAN.md §4 Part 5 chapter rows 10-13, ytcluster_ui/TODO.txt §[flows].

## What no source provides

- No measurement of any kind: no sign-in latency, no cost of the per-request
  signon lookup, no operator trial, no account counts. Every claim in the
  chapter is shipped or tested, none measured.
- No operator runbook end to end. Nothing in any source shows registering an
  OAuth app at a provider, where yui's systemd unit gets `OAUTH_*`/`EMAIL_*`
  from (the unit yui writes has no `EnvironmentFile=`), and how the file and
  the flag are added to an install `ytctl --ui` already made.
- No path for granting a signon role. `signon::grant_role` is a function and
  the tables are `roles`/`user_roles`; no source documents a command, a screen
  or a procedure an operator would actually use, and yui's own UI has none.
- No reload story. The file is read once at start; no source names a way to
  change the rules, revoke a group or rotate `allowed_origins` without
  restarting yui, and none says what happens to live sessions across such a
  restart.
- No statement of what yui records of an operator's action under SSO. signon
  writes `auth_events` for sign-ins; nothing says what yui writes for a
  cluster change made by a named account, which leaves ch. 13's record
  unanchored here.
- The table count does not reconcile: ytcluster_ui/README.md says signon makes
  13 tables in yui's database; signon/schema.yaml holds 12 tables plus the
  `cd_template` template (13 `tableName:` entries). Needs resolving with the
  author rather than rounding.
- No figure material. The sign-in screen exists only as Vue source
  (LoginView.vue, SsoAccountView.vue, SsoConfirmView.vue); no screenshot,
  mock-up or screen description exists for the part's figure budget.
- Nothing on Windows. yui's README says it runs on Windows and manages Linux
  nodes, but the SSO test database, the socket URL and the service unit are
  Linux-only; no source says whether `--sso` is exercised on Windows at all.

## In the contract, in no source read

- A levelled-attribute account of what the UI may see. yui builds signon with
  `oauth` only (ytcluster_ui/Cargo.toml), so labac's tables and predicates are
  not in this binary; any claim that the console's visibility is driven by
  LABAC is unsupported for Part 5 ch. 09 and belongs to ch. 12 as Design.
- Importing a provider's own groups. ytcluster_ui/README.md states signon does
  not read Entra ID or LDAP groups yet; the absence can be stated, but no
  source supports describing an import, a sync or a mapping from a directory.
- Any third way in. No source supports a client-certificate, Kerberos, PAM or
  API-key sign-in for yui: the two mechanisms are yui's own login and signon,
  and nothing else exists.
- Federated or cross-site sign-in for the cluster console. signon's `sso`,
  `saml` and `sso-broker` features and their SSO service exist, but yui
  enables none of them and no source says a cluster console is meant to
  federate; proposing it would be invention.
- A quantified security claim. The chapter can say what each guard refuses,
  but no source supports a statement about residual risk, an attack that was
  attempted and failed, or any external review of this path (signon's SAML
  verifier is the only thing marked 'pending external review', and it is not
  in yui's build).
- MFA on the console. signon/DESIGN.md §7 says MFA/TOTP is deliberately not
  built; nothing supports a statement about what an operator console should do
  instead beyond relying on the provider.

## On the sources

The plan's row for 5.09 names `ytcluster_ui/README.md` §Sign-in and
`sso.sample.toml`. Both exist and are the real thing: ytcluster_ui/README.md
(7.8 K; the §'Sign-in through signon (--sso)' block is ~3.5 K of dense prose,
every line on contract) and ytcluster_ui/sso.sample.toml (2.5 K, fully
commented). PLAN.md §'Where the source material is' is written for Part 4 and
names neither repo explicitly; both are siblings under and were checked
present, as were signon/ and yt-cluster/.  The plan's two named sources are
not enough on their own and I used four more that the row does not name. The
plan row should be widened to carry them: (1) ytcluster_ui/src/ytc/sso.rs -
835 lines, about 550 of implementation with the design stated in doc comments
and 285 of tests, including the one integration test; this is the
authoritative source for every claim in sections 3, 4, 5, 8, 9, 10 and 13 and
no prose source covers the refusals it enumerates. (2)
ytcluster_ui/src/ytc/auth.rs, src/ytc/mod.rs, src/ytc/config.rs, src/main.rs,
Cargo.toml, locales/en.toml and locales/ru.toml - the switch, the group
lattice, the key derivation, the start sequence, the five operator messages in
six languages (ru.toml gives the Russian edition its terminology directly).
(3) signon/README.md (42 K; §Architecture, §Endpoints, §Environment, §'Keys
and what the tables keep', §Schema, §Tests, §SSO) and DESIGN.md (17.7 K; §1
what it keeps, §4 security invariants, §5 OAuth2/SSO with the nOAuth
paragraph, §7 deliberately not built) - the only sources for what signon
actually is; the plan names them for ch. 12, not ch. 09. (4)
yt-cluster/secrets.md (64 K; §yui, §signon, findings V1, V3, V4, V5, A4, W6,
W8) and ytcluster_ui/release-notes/0.4.0.md - the key chain and the open gap.
Also used: ytcluster_ui/web/src/{api.ts, stores/session.ts,
views/LoginView.vue, router.ts, dpop.ts} for section 11; vue-plan.md
§§'Users'/'Sessions'/'DPoP' for section 1; ytcluster_ui/TODO.txt §[flows] for
the hand-off; yt-cluster/ytctl/src/actions/server_install.rs to confirm the
installed unit carries no `--sso` (grep over ytctl/src for 'sso|signon'
returns nothing relevant).  One thing to correct in the plan: PLAN.md §'Source
volume per part' calls Part 5 the thinnest (~95 KB of ytcluster_ui, nocode,
vue-plan) and says it needs the most original writing. For this chapter that
is wrong - the material is abundant and almost entirely primary, because the
plan's count leaves out src/ytc/sso.rs, signon's two documents and secrets.md.
5.09 is one of the best-evidenced chapters in the part and needs almost no
outside standard; the standards chapter next door (5.10, JWT against DPoP) is
where RFC 7519 and RFC 9449 belong.  Unverified claim carried into the chapter
as a VERIFY tag rather than prose: ytcluster_ui/README.md's '13 tables'
against signon/schema.yaml's 12 tables plus one template. Status language for
the whole chapter: shipped and unit-tested throughout; the end-to-end path
tested only where a scratch Postgres is reachable (`SIGNON_TEST_DB`); yui
0.4.0 itself 'not published yet' per its release notes; nothing here measured.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. Что такое собственный вход yui и зачем нужен `--sso`
2. Один флаг и двери, которые он закрывает
3. Файл - это вся политика доступа, и читается он раньше всего остального
4. Правило называет адрес или роль, и решает первое из них
5. Пять групп, и область, которую три из них обязаны указать
6. Учётные записи становятся строками в собственной базе yui
7. Провайдеры берутся из окружения, а трём из них нужен почтовый ретранслятор
8. Правила называют адреса, поэтому адрес должен быть подтверждён провайдером
9. Каждый запрос снова спрашивает signon
10. Cookie вместо привязанного токена: вместо DPoP работает проверка источника
11. Что интерфейсу позволено знать
12. Ключ данных signon выводится из файла ключа yui
13. Что проверено и на чём
14. Где довод не работает
15. Что дальше
