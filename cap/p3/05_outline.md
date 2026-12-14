---
published: false
---

# 3.05 SecretKV on the etcd KV - the outline

*Not book content.* Step 1 for this chapter, kept beside it and linked from
nowhere: the sections the named sources actually support, what each one
settles and which file carries it. The stub carries the titles and the size;
this is the reasoning under them, and the gaps are named here rather than
discovered halfway through writing. Step 2 consumes it.

Projected 31 K characters across 15 sections; the sources carry more than the
chapter needs.

## The sections

1. **"SecretKV" names a mirror; the store is a config table**
   Settles the chapter's first correction: the truth is config-table module
   `X` (`ConfigModule::Secret = b'X'`), leader-only, in `CFGLC`, replicated by
   the cluster's own commit, and etcds `/secret/` is a per-node read-only
   mirror each node writes from its own rows - plus why (D4): the predecessor
   design had the KV plane carry the secrets with an inquiry protocol, and
   etcds has no consensus, no persistence, no leases, while the config table
   already has a single writer, quorum, durability across a full restart,
   recon that keeps X rows in, and never crosses a relay.
   `ytserv/skv-secrets.md` §§"Where I had to choose" (D4), "The `/secret/`
   namespace in etcds" → Where the data lives; read against Part 4 ch. 01's
   four-contract table

2. **Eight row kinds, one of which never leaves the database**
   The X-row-to-etcd-key mapping, name by name: `<name>` →
   `/secret/encrypted/<name>`, `@keyver`, `@canary/<n>`, `@pub/<uuid>`,
   `@wrap/<n>/<uuid>`, `@wrap/<n>/recovery` and `@recovery`, `@genesis` (no
   mirrored key - it is the split-brain record), K `<uuid>`; the name grammar
   `[A-Za-z0-9_.:/-]{1,200}` never starting with `@`; and the scope rule that
   X, K and J are the catalog's alone, an X row in a users database refused on
   the origin (`dbreg::scope_refusal`), written-not-applied where it arrives,
   counted ignored at load. `ytserv/skv-secrets.md` §§Where the data lives,
   Scope

3. **The envelope, and the four substitutions its AAD refuses**
   `v1 ‖ ver:u32 ‖ nonce:12 ‖ ct ‖ tag`, AES-256-GCM under `MK_ver` with a
   random nonce, AAD = domain ‖ cluster uuid ‖ name ‖ version ‖ `term.seq`, so
   a row copied to another name, another cluster, another version or another
   position does not open; a truncated envelope and an unknown format version
   are rejected structurally, before any decryption; format 2 holds a
   rotation's payload sealed whole. `ytserv/skv-secrets.md` §§Crypto suite,
   Tests (unit: envelope round trip, wrong name/cluster/version/position),
   Rotating a secret's value

4. **"Readable only on approved nodes" is the wrap, not the mirror**
   The one rule this chapter needs from the chain chapters 02-04 own: the
   master key exists in memory on approved nodes and as wraps under node
   public keys, and a wrap is made only for a key whose SHA256 fingerprint is
   in that node's K row, taken from the leader's record of the request the
   operator approved - never from the KV plane, because a key read from a
   plaintext spoofable plane was the predecessor design's own exposure (D3,
   and the relay's third step). A follower holds nothing until it enrolls and
   is approved, and says so truthfully meanwhile. `ytserv/skv-secrets.md`
   §§The rules, Where I had to choose (D3), The relay;
   `topology/34_skv_store.sh` K3, K11

5. **`/secret/` is local, read-only, and never broadcast**
   The policy ytserv hands etcds - `local_prefix`, `local_only_prefix` and
   `readonly_prefix` all set to `/secret/` at once - and what it buys: every
   node fills its own mirror from its own config rows, so nothing under
   `/secret/` ever needs to cross the KV plane, and a local write under it
   changes only that node's mirror until the next refresh overwrites it. The
   mirror is derived, so losing it costs nothing: an empty or damaged mirror
   means consumers of it see nothing while values are unaffected, refreshed
   from the rows on the next config tick, and after a full restart each node
   opens its own wraps from its own database with nothing needed from the
   network. `ytserv/skv-secrets.md` §§The policy ytserv gives etcds, Failure
   and recovery; `etcd/agent.md` §The secret mirror; enforcement across range,
   watch and snapshot regression-checked by `topology/34_skv_store.sh` K9 (a
   remote get refused, a remote range over everything returning no `/secret/`
   key) with that script's own honest note that in the fixture "local" is
   in-process

6. **Where the plaintext is, place by place**
   The at-rest table read straight: the config table on every node, the
   cluster WAL in `fs_dir` and the etcds vault hold envelopes, wraps, public
   keys and canaries, with names in plaintext; `node.key` is encrypted under
   the app key when there is one; a value handed to an external process goes
   by a pipe or a `memfd`, never a file; plaintext exists in ytserv's memory
   alone - the live master-key versions and a value during use, in a zeroized
   buffer with `PR_SET_DUMPABLE` cleared. `ytserv/skv-secrets.md` §§Encryption
   at rest, Crypto suite (memory); `secrets.md` R18; tested by
   `topology/34_skv_store.sh` K6 (no plaintext in any config row on any node)
   and `36_skv_rppd.sh` R4 (not in the sink, not `rppd_function_log`, not the
   config table)

7. **Authorization is the path a value takes, because loopback is not
   identity**
   Why there is no ACL: a loopback connection carries no caller identity and
   etcds' Auth API is unimplemented, so v1 admits no generic plaintext read
   through etcd at all (D9) and authorization is by path (D10), the 0600 file
   standing in for the ACL as the cited design intended. The four admitted
   paths and who each really admits - ytserv's in-process `skv::open(name)`,
   rppd's `SECRET`, a pipe to an external process, `ytctl --skv get --to
   <path>` - and the fifth that returns nothing: SQL. `ytserv/skv-secrets.md`
   §Who may read

8. **A function's list of secret names is its grant**
   rppd's `SECRET.get`, `get_bytes`, `check` and `names`, open only for the
   names `rppd_function.secret_names` lists and raising `PermissionError` for
   any other; the value opened in the node's memory with the master key
   through an opener handle ytserv hands rppd, reaching that interpreter only;
   and the boundary rppd's own README states plainly - whoever may write
   `rppd_function` decides which function reads which secret, and because the
   table replicates its GRANTs are the boundary. With the reason rppd's own
   `ETCD` client is not the path: it dials `bind:port`, so a LAN bind is not
   loopback and `local_only` refuses it, and if it worked every local process
   would read the same values. `rppd/README.md` §Secrets `SECRET`;
   `ytserv/skv-secrets.md` §Who may read and Y2; `topology/36_skv_rppd.sh`
   R2-R4

9. **A consumer that is not a node: ytproxy enrolls through the KV**
   The one place the etcd KV is an interface rather than a mirror. ytproxy
   holds its own P-256 key sealed under a key derived from the cluster's
   secret, puts its enroll request on `/skv/enroll/<uuid>/req` with a MAC
   showing it holds that secret, reads the leader's challenge from `/ans` and
   answers a proof; the operator then approves it exactly as a node, `select
   yt_approve('<uuid>')`; the master key is wrapped for it and it opens only
   the store secrets its `secrets` list names, from the mirror on its own
   node, nothing opened travelling. The derivation key is stretched
   (PBKDF2-HMAC-SHA256, 600,000 rounds, one shared test vector on each side)
   because the MAC sits in etcd for its readers, and a random `SECRET` of 32
   characters or more, or a key file, is still the way. It must run on the
   node's own host, since the mirror answers loopback callers only, and it is
   retired as a node is. `ytproxy/README.md` §`[skv]`; `secrets.md` §R2 in
   detail and §Dependencies this work added (the rework to an etcd client
   only, sharing no cluster code)

10. **A secret named is not a secret set: the bridge's password**
    The pattern the whole platform now follows, and the two refusals that make
    it hold. `bridge_to_secret` and `bridge_listen_password_secret` name a
    store secret rather than carrying a password, ytserv opens it in-process
    when it builds the bridge's config - etcds cannot open
    `/secret/encrypted/`, only ytserv holds the master key - and the config
    rows that replicate hold names only; a password written into `bridge_to`
    is refused at its use with an error code, alone or beside the secret name.
    And `bridge_prefix` under `/secret/` is refused while the store is on, by
    the node's own `served_out` check before the bridge starts and again at
    every change it sends, because the bridge reads in-process and would
    otherwise send the `@meta` wraps and public keys to a broker.
    `ytserv/skv-secrets.md` §The etcds bridge in ytserv-all; `etcd/agent.md`
    §The bridge; `secrets.md` V2; end to end `topology/36b_skv_bridge.sh`

11. **Rotating a value while both of them are accepted**
    The part of rotation a consumer sees, as against chapter 15's rotation of
    the key that seals it: from the start `get` hands out the new value while
    `check` accepts the old and the new, the old one goes a configured
    interval after the first use seen on a member - a value taken in process,
    or a presented value matched - each member reporting that in its pings,
    and at the latest at the hard discard whether used or not; one rotation at
    a time, a put refused while one runs, the whole state one sealed format-2
    payload so the old value and the timers are as protected as the values;
    and the refusal that keeps a mixed cluster safe - a member that cannot
    open format 2 says so in its pings and the rotation is refused until every
    member has. `ytserv/skv-secrets.md` §Rotating a secret's value;
    `rppd/README.md` §Secrets `SECRET`; tested `topology/34_skv_store.sh` K15
    (hard discard, no value in any config row) and `36_skv_rppd.sh` R5-R10
    (the use-driven discard with a server function as the consumer)

12. **What the operator sees, and what no query returns**
    The read surface in full: `yt_info('X')` gives one row per secret - name,
    version, writer, byte count, and whether it is rotating - and never the
    value nor the ciphertext, with a line counting the keys under `/secret/`
    as the mirror's own health; `yt_info('J')` gives the versions held, the
    current version, the canary's verdict, the node key's fingerprint and
    whether it is sealed, the leader's wrap coverage, the rotation's progress
    and the backlog. `ytctl --skv put` reads from stdin without echo and never
    from argv, `--skv get` writes a 0600 file unless `--print` is asked for,
    and every changing call travels a unix-socket-only admin service MACed
    under the app key. `ytserv/skv-secrets.md` §§Operator surface, `yt_info`;
    tested `topology/34_skv_store.sh` K7 (names and versions, never a value)
    and K8 (a call without the MAC refused)

13. **Off unless configured, and mandatory in a hierarchy**
    The honest configuration story: `skv_secrets` defaults off and with it off
    nothing here runs - no key generated, no row written - it requires the
    join gate on and refuses to turn on at all unless the config table carries
    its sync trigger, because X and K rows written on the leader must reach
    every node; the store is optional for a flat cluster, for availability
    zones and for shards, which pass their suites without it; and it is
    mandatory for a hierarchy - an upper, lower or neighbour relation is
    refused unless the store and peer TLS are on in both clusters, a decision
    that also made the topology, resilience-under-change and hierarchy
    fixtures run on the store. `ytserv/skv-secrets.md` §§The rules, Config
    (module C), Hierarchy and the app key (H1, H2); `ytserv/skv.md` §The
    contract

14. **Where the argument fails**
    The real concessions: this is not a vault in the feature sense - no ACL
    over the namespace, no secret TTL, no per-secret policy, no dynamic
    secrets and no leases, since leases are unimplemented in the KV it
    mirrors; the floor of the threat model is stated by the design itself,
    that ytserv runs as the database superuser's OS user and nothing here
    keeps a node's secrets from that user or from root; the app key's
    derivation from a typed `SECRET` is still a single unsalted hash, left
    open after the work that stretched the consumer key, so a short `SECRET`
    is the weak link the design names; module K remains a second store under
    that app key, which cannot be taken back, so a retired node opens its K
    rows for good and the move of key material under the master key is marked
    later, not v1; and `/secret/` never travelling is what makes a consumer
    local - the price of "no separate vault" is no remote read at all, which
    is why names are plaintext and the mirror is a convenience rather than an
    API. Plus the test status said plainly: the store suites were green on a
    four-node fixture on a named date, and no dedicated store suite is in the
    nightly. `ytserv/skv-secrets.md` §§Threat model (Adversaries, Out of scope
    stated), Module K and the marg app key, Found on the way (E5, E6), Built;
    `secrets.md` A3, W1

15. **What follows**
    Hands over: identity and sessions next (chapter 06), the levels and groups
    that decide who may use a key (chapters 09-10), the column encryption
    whose keys are store secrets opened by the proxy this chapter enrolled
    (chapter 13), and the master key's own rotation, retirement and recovery
    (chapter 15) - naming for each what this chapter has already settled and
    what it deliberately left. Derived from the part's chapter list in
    `cap/PLAN.md` §4 Part 3 and the dependency ytproxy's and the design's own
    documents state (column encryption depends on the store for keys and on
    LABAC for who may use them)

## What no source provides

- No measured number exists anywhere for this subsystem. There is no latency
  for an in-process open, no cost for the envelope re-read the bridge does on
  its interval, no mirror refresh time, no throughput figure of any kind. R3
  wants conditions printed with every number and there are no numbers to
  print: the only figures in the sources are design constants and defaults. A
  chapter in a book whose Part 1 prints microsecond accounting will read
  thinner here, and should say so rather than borrow a number.
- No competitor baseline. R5 permits describing a competitor from its own
  public documentation, but no source in this tree does it, so the pillar's
  phrase "no separate vault to deploy" has nothing to be measured against -
  what a vault gives that this does not (an ACL language, dynamic secrets,
  leases, a transit engine, audit devices) would have to be written from the
  vendors' own public docs, which is outside the sources named here.
- Continuing test evidence is missing. The design document states that no
  store suite is in the nightly, and the green results it cites are a dated
  run on a four-node fixture (unit 57; three e2e scripts, 63/0, 32/0, 8/0).
  `yt-cluster-lite/tests/nightly/results.yaml` was not read to confirm which suites
  the badge covers, so every "tested" claim in this chapter rests on a dated
  run rather than a standing check. One reading of that file settles it.
- The mirror's refresh cadence is never stated in one place. The sources say
  "the next config tick" for the mirror and a 10-second look for the bridge's
  envelope; the interval the mirror itself is rewritten on is in the code, not
  in any document read.
- What a reader of the mirror sees during the master key's overlap window is
  documented only from ytserv's side (members confirm holding the new version
  before any re-seal). Nothing says what the `/secret/` keys look like to a
  local consumer mid-pass, which is exactly what ytproxy and a future consumer
  will meet.
- No figure exists for the one thing that needs drawing: the direction of the
  mapping - leader writes an X row, the cluster commit carries it, each node
  writes its own mirror, a local consumer reads. Step 4 has to invent it; no
  source is a diagram.
- Whether any published configuration reference still carries settings this
  design removed (the predecessor's storage-mode knob, since durability is no
  longer a choice) was not checked: `combined-config.md` is the book's single
  source of truth for configuration under R7 and was not read for this
  chapter.
- A disclosure decision is needed before this chapter is written, and it is
  narrower than PLAN.md R4's open item about internal identifiers. The policy
  defects found in the embedded KV while this was built are all fixed and
  shipped, and the house style says a fixed defect is content; but they are
  written down in an internal file, and R4 holds `secrets.md` §Findings to
  mechanisms only. The chapter as skeletoned describes the shipped policy and
  the checks that hold it, and names no attack path - the author should
  confirm that is the right line, or allow the Jepsen treatment (named, fixed,
  retested).

## In the contract, in no source read

- The plan's named sources do not support this chapter. `secrets.md` §etcds is
  a six-row table about etcds' own secrets - the peer token, bridge passwords,
  its client TLS key, its accounts - and says exactly one thing about this
  chapter's subject: that `/secret/` holds ytserv's envelopes, is served to a
  local caller only, and is encrypted under the store's chain. Pillar 14 is
  one sentence. The chapter above is written from `ytserv/skv-secrets.md` and
  `ytserv/skv.md`, which the plan names for no Part 3 chapter at all. That is
  a plan correction to make in the table, not a licence taken.
- "No separate vault" is a pillar's phrasing and the sources support only the
  deployment half of it: no second process, no second lifecycle. They
  explicitly do not support feature parity - an ACL over the namespace is
  deferred, secret TTL and per-secret rotation are deferred, there are no
  dynamic secrets, and leases are unimplemented in the KV being mirrored. The
  chapter has to make that distinction or it repeats a claim its own design
  document declines to make.
- The chapter's own title is contradicted by the sources. "SecretKV on the
  etcd KV" describes the predecessor design, in which the KV plane carried the
  secrets; the built system makes the config table authoritative and etcd a
  per-node mirror. The title can stand only if the first section corrects it;
  otherwise the plan's title is the thing to change.
- Nothing supports a remote or cross-language read of a secret through the
  etcd API. Because the namespace is local-only and read-only, every consumer
  must sit on the node - which is why the proxy enrolled as a store member has
  to run on the node's host. Any sentence shaped like pillar 12's "any
  language with an etcd client can use it" is false for `/secret/`.
- There is no evidence that the mirror is used by anything except the one
  enrolled proxy. ytserv opens values in process, rppd gets an opener handle,
  ytctl goes over the unix socket, and the bridge reads in process. The
  chapter cannot claim the mirror is the consumer interface; on the evidence
  it is one consumer's interface and otherwise an observability surface.
- The plan's part-level warning that "a substantial share of the LABAC
  enforcement story is Design" does not apply to this chapter and should not
  be repeated in its first paragraph as the part status note instructs. The
  store's phases are built and dated, with unit and end-to-end tests named;
  what is Design here is narrower and must be listed as such - the deferred
  namespace ACL, the deferred decrypt-on-read view, the linked-cluster storage
  mode, the proof transcript's channel binding, and the move of module K's
  material under the master key.

## On the sources

Read in full or in the relevant part, with absolute paths: cap/PLAN.md
(editorial rules R1-R7, §3 shape, §"Where the source material is", §4 Part 3
row 05); cap/p3/00-part.md and p3/05-secretkv-on-the-etcd-kv.md plus the
neighbouring stubs 02, 03, 04, 15 to fix the chapter's boundaries;
cap/p1/16-consistency-as-configuration.md (house style, 29.9 K, 15 content
H2s) and cap/p4/01-the-glue-moved-into-the-database.md (the
contract-publishing pattern this chapter inherits, and its four-contract
table); cap/ru/p1/16-consistency-as-configuration.md for the two standing
Russian closers, which I have used verbatim.  Named sources:
vkrinitsyn.github.io/yt/pillars.md pillar 14 exists, one sentence.
yt-cluster/secrets.md exists, 64 K; its §etcds is a six-row table whose single
relevant row is the `/secret/` line. Both named sources together are under 1 K
of material about this chapter's subject, which is why adequacy is reported
against the sources actually used rather than the ones named.  Sources
actually used, all present: yt-cluster/ytserv/skv-secrets.md (97.6 K, status
"built", the authoritative document - §§Where this comes from, Where I had to
choose, Scope, The rules, Today in the tree, Threat model, Key hierarchy,
Crypto suite, The /secret/ namespace in etcds with its four subsections and
the bridge subsection, Rotation, Rotating a secret's value, Module K and the
marg app key, Failure and recovery, Operator surface, Config, Found on the
way, Tests, Phases, Built, Hierarchy and the app key H1-H13);
yt-cluster/ytserv/skv.md (18.3 K, the join gate and the SQL approval, read for
the two sentences chapter 05 needs and otherwise left to chapters 03 and 04);
yt-cluster/secrets.md §§The rule, Roots, YT Cluster, etcds, R2 in detail,
Repos to modify, Implementation plan P3b, Dependencies this work added, Review
of the etcd-only rework, Release notes; etcd/agent.md §§The secret mirror, The
bridge, Auth - not adopted yet (and its `peer_token` row); rppd/README.md
§Secrets `SECRET`; ytproxy/README.md §`[skv]`. The etcd repo and rppd are
public per R4 and may be quoted; skv-secrets.md, skv.md and secrets.md are
internal, so the skeleton above uses them for mechanism and shipped behaviour
and reproduces no decision log, no owner attribution and no date-stamped
deliberation.  Test evidence, read as headers rather than inferred:
yt-cluster-lite/tests/topology/34_skv_store.sh (27 K; its header enumerates K1-K15,
including K6 no plaintext in any config row, K7 names and versions never
values, K8 no MAC no call, K9 the mirror with a remote get refused and a
remote range returning no /secret/ key, K12 rotation with no failing read, K15
the value rotation); 36_skv_rppd.sh (R1-R10, the SECRET consumer and the
use-driven discard); 36b_skv_bridge.sh; 35_skv_mtls.sh; 98_skv_join.sh;
skv_lib.sh. yt-cluster-lite/tests/skv/ does not exist: the fixture-B scripts
01_genesis through 05_tls named in skv-secrets.md §Tests, and the 97/99/93/94
scripts in yt-cluster-lite/tests/topology/PLAN.md, are proposals, and the built
coverage is the topology scripts above. Nothing in this skeleton cites a
proposed script as evidence.  Two things I did not verify and have listed as
gaps rather than asserted: which suites the nightly badge actually runs
(yt-cluster-lite/tests/nightly/results.yaml not read), and whether
yt-cluster/combined-config.md still lists any removed store setting. A
recursive find under yt-cluster timed out and was not needed; every file above
was reached by direct path.

## The Russian titles

Same order, for the mirrored chapter in `cap/ru/`.

1. «SecretKV» - имя зеркала; хранилище - это таблица конфигурации
2. Восемь видов строк, и одна из них никогда не покидает базу
3. Конверт и четыре подмены, которые отвергает его AAD
4. «Читается только на одобренных узлах» - это обёртка, а не зеркало
5. `/secret/` локален, доступен только для чтения и не рассылается
6. Где лежит открытый текст - место за местом
7. Авторизация - это путь значения, потому что loopback никого не удостоверяет
8. Список имён секретов функции и есть её права
9. Потребитель, который не является узлом: ytproxy вступает через KV
10. Названный секрет - не заданный секрет: пароль моста
11. Смена значения, пока принимаются оба
12. Что видит оператор и чего не вернёт ни один запрос
13. Выключено, пока не настроено, и обязательно в иерархии
14. Где довод не работает
15. Что дальше
