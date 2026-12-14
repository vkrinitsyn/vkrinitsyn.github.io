---
layout: book
book: cap
lang: en
kind: chapter
part: 3
chapter: "08"
order: 308
title: "SSO: OAuth2, SAML and the broker"
permalink: /cap/3/08-sso-oauth2-saml-and-the-broker/
---

# 08. SSO: OAuth2, SAML and the broker

> Chapter 06 gave a person an account and chapter 07 gave a program a way in.
> This chapter takes the person who proves who they are somewhere else: at a
> social provider, at a customer's own identity provider over OIDC or SAML, or
> through a separate SSO service that runs those protocols for every site of one
> product. `signon` carries all three shapes, each behind a feature, and each
> handler checks something specific before a provider's word becomes an account:
> a single-use state, a PKCE verifier, an `id_token` verified for this attempt,
> a SAML response narrowed until anything unusual is refused, a ticket only the
> starting browser can spend. Above them all is one rule: an address nobody
> vouched for never enters an existing account. The flows are shipped in the
> crate. The PKCE verifier derived from the host's key is in 1.2.0, published on
> crates.io on 2026-11-29. The SAML verifier is built, with fixture tests of its
> own, and its use waits on an external review. What a run read for this book
> tests is the crate's pure logic: the provider table, PKCE's transform, the
> `id_token` verifier, the domain helpers and the return path. The flows, the
> broker and SAML have tests no such run executed. No YT source runs an SSO
> service, and nothing here is measured. None of the three is a protocol of the
> cluster's own: each is a standard a customer's provider already runs, used as
> it is and narrowed where it is loose. The reader should finish able to say
> which identity may join which account, and what each refusal protects.

## Authentication is step one of four, and it ends at a subject

The crate's architecture lists four steps in order. Authentication is
`signon`'s: email and password, OAuth2 and OIDC sign-in, SAML 2.0. Authorization
is the services': `ytproxy` rewrites a statement, a database compares in its
row-level policies. Service accounts map to PostgreSQL roles, which is chapter
07. A guardrail for the LLM paths is **design**. Chapter 06
drew the line between the first two steps; this chapter is the provider half
of the first.

It has a precise end. The chapter is over when a provider's statement about a
person has become a row in the accounts table and a session. What the provider
also says - an OIDC `groups` claim, a SAML attribute - is carried through
unchanged and handed to the mapping rules of chapters 09 and 10, which turn
the account into a subject.

None of this happens at the cluster's own edge. `ytproxy` takes `signon`'s
LABAC token or a PostgreSQL password, chapter 07's, and never an assertion from
an identity provider. A sign-in through a provider happens in a site that
mounts `signon`, and what reaches the cluster is what that site hands on. A
reader looking for an OAuth2 setting on `ytserv` or `ytproxy` will not find
one. **Shipped**, as a boundary the sources draw.

## Three deployments in one crate, picked by a feature flag

The features split along one question: who runs the protocol.

- **In process.** The default feature: seven social providers - GitHub,
  LinkedIn, Google, Apple, Amazon, Facebook and Microsoft - signed in to by
  the site's own process. Credentials come from the environment, or from a
  live provider registry that a service may replace while running. A provider
  with no credentials is absent from the list the front end reads, so it gets
  no button and there is nothing to switch off.
- **Protocol libraries, with no routes.** A generic OIDC relying party, and a
  SAML 2.0 service provider on top of it. They are for a separate SSO service
  to drive. Customer connections - a customer's own identity provider - live
  in that service, so that one service holds every SSO secret.
- **The broker.** The site's half when a product federates. The provider
  list, the discovery of a customer's connection and the rule that a domain
  must use its connection all come from the SSO service, and the site redeems
  the service's tickets into sessions.
- **Test support.** Test signers for other crates' tests, an `id_token` and a
  signed SAML response, enabled from a crate's development dependencies only.
  Their keys are made by `openssl` on the machine that runs the tests and are
  never in the repository.

Federation is for several sites of one product. Single sign-on between two
products is not a goal: chapter 06 listed it as not built, because two
products have two sets of customers.

The deployment comes before the flows because it decides which invariants are
reachable at all. A federated site runs no provider protocol, receives no post
from an identity provider and has no mailed-code step. A site that signs in
in process has all three. **Shipped** in the crate.

<figure>
<img src="/cap/img/p3-08-three-shapes.svg" alt="the three shapes of sign-in through a provider in one crate - the site's own process with seven social providers, protocol libraries a separate SSO service drives for a customer's identity provider over OIDC or SAML, and the broker that redeems the service's one-time tickets - with what each site receives and what it does with an address nobody vouched for">
<figcaption><b>Figure 3.08.1.</b>
Three shapes, one question - who runs the protocol: the site's own process
for seven social providers; a separate SSO service, on the crate's OIDC and
SAML libraries, for a customer's identity provider; and on a federated site
the broker, which runs no protocol and only redeems the service's one-time
tickets.
</figcaption>
</figure>

## One authorization-code flow, and a table instead of a module per provider

Every social provider is the OAuth2 authorization-code flow of RFC 6749,
described by one entry in a table rather than a module of its own. An entry
names the authorize, token and profile endpoints, the scope, how the profile
is read, whether PKCE is sent, whether a `nonce` is sent and required back, and
whether the provider answers with a form post. A new provider is an entry and,
at most, a new way of reading a profile. There are six such ways.

- **OIDC userinfo**, for LinkedIn and Google: one call returns `sub`, the
  name, `email` and `email_verified`. LinkedIn is reached this way, as OIDC.
- **GitHub**, which is not OIDC. Its user object carries an address only if
  the person made one public, so the verified address is read from GitHub's
  list of the person's addresses instead.
- **Apple**, which has no userinfo endpoint. Everything comes from the
  `id_token` the token endpoint returns, verified against Apple's keys. The
  person's name arrives once, in the first authorization's form post, and
  never again. Apple's client secret is not a stored string but an ES256 JWT
  the crate mints for each exchange from the developer key, so it cannot
  expire underneath the site.
- **Amazon**, whose profile carries no verification claim of any kind.
- **Facebook**, whose profile carries no verification claim either, and no
  address at all for an account registered with a phone number.
- **Microsoft**, the endpoint for work, school and personal accounts alike,
  with OIDC userinfo at Graph. It is shaped like OIDC but never vouches: the
  `email` claim is whatever a tenant administrator typed into that user's mail
  attribute, unverified and mutable, and there is no `email_verified`. Trusting
  it would let any tenant sign in as any address, the takeover known as nOAuth.

The table records the consequence for the rest of the chapter. Three providers
never vouch for an address - Amazon, Facebook and Microsoft - and section 6
says what happens to the address they report.

A failure at the callback ends as a redirect back to the site's sign-in page
with a marker, not as a JSON body, because a browser is there and not an API
client. Each failure is recorded as an authentication event naming the
provider. A callback that arrives as a post from a provider that does not
answer by form post is refused before its body is read. **Shipped**; the
table's seven providers and its three that never vouch are **tested** by the
nightly's run of the crate's unit tests.

*Example: `ex/p3/08-provider-table/`.*

## `state` is single-use and server-side, and the PKCE verifier is kept nowhere

Starting a sign-in draws a fresh `state` and a fresh `nonce`, each from the
crate's 32-byte random secrets. The crate stores a row with the SHA-256 of the
state, the provider, the path to return to, the nonce, and the account of
whoever is already signed in, if anyone: present means connect this provider
to that account, absent means sign in or sign up. Chapter 06's table has the
row.

The callback deletes the row in the same statement that reads it. A replayed
callback finds nothing, a state older than a fixed window finds nothing, and a
state minted for one provider does not finish another provider's flow. The
callback is honoured only for an attempt this site started and has not yet
finished.

PKCE, RFC 7636 with the S256 method, does a different job. The crate derives
a challenge from a verifier, sends the challenge on the authorize request and
the verifier on the token request. For the OIDC providers it is what stops a
stolen authorization code from being redeemed by anyone but the party that
started the flow. It is off only where a provider is not documented to accept
it - Apple, Amazon and Facebook - because an unknown `code_verifier` on the
token request fails the sign-in at some providers, and the client secret
already binds the code to the site there. A customer's OIDC connection always
gets both PKCE and a nonce.

Where the verifier lives depends on the release.

- **In 1.1.0** it is kept in the state's row until the callback spends it.
- **In 1.2.0**, with the host's data key of chapter 06, it is derived from
  that key and the state, kept nowhere, and made again at the callback from the
  state the provider hands back. Without a key the crate keeps the verifier in
  the row as before, and says once in its log that it runs unkeyed.

The state rule and PKCE are **shipped**. The S256 transform, and Apple's
request with a nonce and without PKCE, are **tested** by the nightly's run of
the crate's unit tests; the replayed-state test is in the crate's flow suite,
which needs a database that run does not have. The derived verifier is in
1.2.0, published on crates.io on 2026-11-29: **shipped** in this book's terms.

*Examples: `ex/p3/08-pkce-and-state/`, `ex/p3/08-provider-table/`,
`ex/p3/08-flow-suite/`.*

## What may join an existing account: a vouched address, and never a connection identity

The crate resolves a provider's identity to an account in a fixed order, and
the order is the security argument.

1. **An existing link wins.** An identity is keyed by the provider and the
   provider's own subject id, never by the address, as chapter 06 said. If
   that pair is linked, the person signs in to that account.
2. **A connect request comes next.** If a person was signed in when the flow
   started, the provider's identity joins that account, whatever address the
   provider reports. The person proved both ends in one browser.
3. **Only then the address, and only a vouched one.** A provider that vouches
   for addresses and did not vouch for this one is refused. A provider that
   never vouches goes to section 6's code step. A vouched address joins the
   account that has it, or makes a new account with no password.

When a vouched address joins an account that registered locally and never
confirmed its address, that account becomes confirmed: control of the address
was just proven. The reason for step 3 is the takeover the crate's own source
names. Matching an unvouched address against an existing account lets anyone
register at a provider with a victim's address, sign in, and be handed the
victim's account.

The broker keeps the same order with one asymmetry, and the crate's flow
suite has a test for each direction.

- **A social provider's identity** connects to whoever is signed in on the
  site, whatever address it reports. The SSO service cannot know who is signed
  in on this site; the browser can, and the ticket is bound to that browser.
- **A customer connection's identity** is placed by its own verified domain
  and never joins the account that happens to be signed in.
- **A connect is no way around enforcement.** When a domain must sign in
  through its customer connection, connecting a social provider to an account
  in that domain is refused, and so is signing in with a provider identity
  linked earlier.

**Shipped**. The flow suite's tests of the order and of the asymmetry need a
database, and the broker's are behind a feature the nightly does not build;
no run of them was read for this book.

*Example: `ex/p3/08-flow-suite/`.*

## Two answers to an address nobody vouches for: a mailed code, or an account with no email

The three providers that never vouch need an answer, and the two deployments
give different ones.

**In process, a mailed code.** A sign-in from Amazon, Facebook or Microsoft
that matches no linked identity is parked as a pending sign-in. The site asks
for an address if the provider gave none, mails a six-digit code to it, and
finishes when the code comes back. Wrong codes are capped, as chapter 06's are,
and a resend waits out a cooldown. Only after the code does the identity join
an existing account at that address. The code proves control of the inbox,
which is the thing the provider did not. How the code is stored is chapter
06's.

**Federated, no code at all.** A sign-in through the SSO service with no
vouched address makes an account with no address. The address the provider
reported is kept only on the identity row, for display. The reason is stated
in the design and again in the broker's source: an unvouched address on the
account would let a later sign-in vouched for that same address - Google, a
customer connection - merge into an account someone else created. Chapter 06
showed the other side of this rule, an address column allowed to be empty.

A provider that reports no address at all, as GitHub may, gets the same
treatment on a federated site: an account with no address. **Shipped**. The
crate's flow suite has tests of Amazon's code step, of wrong codes burning the
pending sign-in and of the federated accounts with no address; no run of them
was read for this book.

*Example: `ex/p3/08-flow-suite/`.*

<figure>
<img src="/cap/img/p3-08-one-rule.svg" alt="how a provider's identity is resolved to an account in a fixed order - an existing link, then a connect request, then a vouched address only - and the two answers for an address nobody vouched for: a mailed code in process, an account with no address on a federated site">
<figcaption><b>Figure 3.08.2.</b>
The order is the argument: an existing link, then a connect by whoever was
signed in at the start, then only a vouched address. An address nobody
vouched for gets a mailed code in process and an account with no address on
a federated site, and never enters an existing account unproven.
</figcaption>
</figure>

## `id_token` verification is where "from this IdP, for us, for this attempt" is decided

One verifier serves Apple and every customer OIDC connection. Its rules are
the whole question of whether a token came from the identity provider, was
issued to this site, and belongs to this sign-in.

- **The key is fetched, never read from the token.** It comes from the
  provider's JWKS, fetched by the crate over TLS from a URL it was configured
  with, and is picked by the token's `kid`. A token with no `kid` is accepted
  only when the set holds exactly one key.
- **The algorithm is asymmetric, and must match the key.** The accepted list
  is RS256, RS384, RS512, PS256, PS384, PS512, ES256 and ES384. `none` and
  every HMAC algorithm are refused, which closes the confusion where a public
  key is used as an HMAC secret to sign a token. A key that pins its own
  algorithm must agree with the token's header.
- **The claims are required.** `iss`, `aud`, `exp` and `sub` must be present
  and right, `nbf` is checked, and a small clock leeway applies. An `azp`, when
  present, must name this site.
- **The nonce ties the token to the attempt.** Whenever the flow sent a
  nonce, the token's must match it. Every browser flow in the crate that
  reaches the verifier sends one.

Keys are cached for a time. A `kid` the cache has not seen triggers a fresh
fetch, because the provider may have rotated its keys, but only so often:
otherwise a stream of tokens with made-up `kid`s would become a stream of
requests to the provider.

The crate's own tests cover a good token, every bad claim, a tampered
signature, HMAC and `none` whatever the key, and an unknown `kid`. **Shipped**,
and **tested** by the nightly's run of the crate's unit tests.

*Example: `ex/p3/08-id-token-verifier/`.*

## A customer IdP is learned from discovery, pinned to the issuer named, and trusted only inside proved domains

The social providers are a table written by hand. A customer's identity
provider is whatever the customer pointed the service at, so the relying party
learns it from the provider's discovery document, and checks the document
against what the customer said.

- **The issuer is pinned.** The document's `issuer` must be byte for byte the
  one it was fetched for, as OIDC Discovery section 4.3 requires. A document
  that names another issuer is either a misconfiguration or an attempt to
  borrow someone else's.
- **Endpoints are https.** The authorize, token and key endpoints must be
  https, or plain http only to a loopback address, which is where the test
  suite's mock provider listens and which no customer can reach from outside.
- **The token endpoint is authenticated the way the document says.** HTTP
  Basic, unless the document offers only a form post of the secret.
- **A configuration check fetches fresh.** Where a customer sets up a
  connection, the document is fetched past the cache: an issuer that fails
  there can never sign anyone in.
- **Userinfo cannot change the person.** When the `id_token` carries no
  address, the relying party asks userinfo for one, and refuses an answer
  whose `sub` disagrees with the token's, per OIDC Core section 5.3.2.
  Otherwise userinfo could graft another person's address onto the sign-in.

The relying party also reads whether the provider advertises the `iss`
parameter of RFC 9207. The crate states the rule for it, that the callback must
then carry `iss` and it must match; the callback that applies it is the SSO
service's.

The domain half sits beside it. A connection's name is a path segment a
customer copies into their identity provider, so it is lowercase letters,
digits and single hyphens, to survive being typed, pasted and compared byte
for byte. The domain of an address is the part after its last `@`. Public
mailbox domains - the large free providers, including Apple's relay domain -
are refused as an SSO domain outright, verified or not, because claiming one
would hand the claimant every user of that provider. The list is not
exhaustive; the proof of domain ownership is what protects a domain, and the
list only closes the obvious mistakes before that check.

What reaches a site carries the result. The SSO service issues a ticket for a
customer connection's address only when the address is inside one of the
connection's verified domains. When the provider reported no address, the
ticket carries the one the person typed on the connection's button, marked as
typed: inside a verified domain, but typed rather than asserted. A typed
address may create an account at that address and never enter an existing one.
The relying party and the site's handling of a typed address are **shipped**
in the crate. The domain helpers - the connection name, the domain of an
address, the public mailbox domains - are **tested** by the nightly's run of
its unit tests; the relying party's tests are behind a feature that run does
not build. The domain proof, and the use of the issuer rule at a callback, are
the SSO service's, and no source this book read shows them: **asserted**.

*Examples: `ex/p3/08-provider-table/`, `ex/p3/08-saml-and-oidc-tests/`.*

## SAML: every narrowing is a refusal, and a review gates its use

The SAML 2.0 service provider sends the request by the HTTP-Redirect binding
and verifies the response by the HTTP-POST binding. Its verifier is narrow on
purpose, and every narrowing is a refusal rather than a fallback.

- **Accepted:** a signed `Assertion`, or a signed `Response` holding exactly
  one; RSA-SHA256 or RSA-SHA512 over exclusive canonicalization; SHA-256 or
  SHA-512 digests; exactly one `Reference`, pointing at the signed element's
  own `ID`, with the enveloped-signature and exclusive-canonicalization
  transforms and no others.
- **Refused:** a `DOCTYPE`, an `EncryptedAssertion`, more than one `Assertion`
  anywhere in the document, a duplicate `ID`, SHA-1, any other transform, and
  a response the identity provider sent unasked, with no `InResponseTo`.
- **The key is configured, never read from the document.** The signature
  must verify under one of the certificates the customer configured; more than
  one only during the provider's own certificate rollover. `KeyInfo` in the
  document is ignored.
- **Values come from inside the signature.** Every value the caller gets is
  read from inside the element the signature covers, located by structure -
  the one `Assertion`, a direct child of the root - and never by following an
  `ID` the document chooses. That, with the single-assertion and unique-ID
  rules, is the defence against signature wrapping.

Around the signature, the response must report success, its destination must
be this service provider's assertion consumer URL, and its issuer and the
assertion's must be the configured provider. There must be a bearer subject
confirmation for this request, this recipient and this time; the conditions
must carry an expiry and name this service provider as the audience; and
times are checked with a small skew. A response over a size cap is refused
before it is parsed.

Canonicalization is written by hand, and the crate says why and why that is
acceptable. The host it ships on has no `xmlsec1` headers, so the SAML crates
backed by C cannot build. The input is narrowed before canonicalization runs:
a `DOCTYPE` is refused, so the only references are the five predefined
entities and character references; line endings and attribute values are
normalised as an XML parser must, before the tree is built, so the canonical
form is computed from the values the caller later reads; size and depth are
capped. Comments are dropped and the text around them merged into one node,
so the text a caller reads is exactly the text that was signed. That rule
closes the class of bug where a comment inside an address, invisible to the
digest, lets a reader that takes only the first text node see a shorter,
different address.

The status is in the crate's own words: the verifier needs an external
security review before a customer connection is switched to SAML. Its tests
run against responses signed by an independent XML-DSig implementation over
libxml2, with the attack variants derived from them after signing: unsigned,
signed by an unconfigured key, a name changed after signing, SHA-1, another
audience, another recipient, another request, another issuer, two forms of
signature wrapping, a `DOCTYPE` and an encrypted assertion. The canonical form
is compared with libxml2's own. Where that signed set is absent, the tests make
an equivalent set with the crate's own signer, which checks the verifier's
rules but not its canonicalization against another implementation. The
crate says customer connections are tested end to end in the SSO service. The
verifier is **shipped**. Its tests are behind a feature the nightly's run of
the crate does not build, and no run of them was read for this book. Its use
for a customer connection waits on the review.

*Example: `ex/p3/08-saml-and-oidc-tests/`.*

## The broker: a ticket only the starting browser can spend, on the site it was minted for

A federated site runs no sign-in protocol itself. Its SSO paths are forwarded
to the SSO service, which talks to the social providers and to customers'
identity providers, and ends every sign-in by sending the browser back to the
site with a one-time ticket.

When the sign-in starts, the service sets a browser-binding cookie. It sets it
through the site's own forward, so it is the site's cookie. To finish, the
site redeems the ticket over the service's internal API with two things: its
own key, which names the site, and that cookie, which names the browser. The
cookie is cleared once used. A ticket minted for another site or another
browser is worthless here, and so is one already spent or expired. Every
refusal comes back in one shape, and the site answers it with chapter 06's
single `401`. A ticket whose identity the site cannot use gets the same answer.

The finish has four answers.

- **Signed in**, with a session and the path to return to.
- **No profile**, with a token for the question of section 11 and the address
  the account would be created with, or none.
- **`409`**, when a typed address already has an account here. There is no
  session and no link; the person signs in to that account another way and
  can connect the identity provider from there.
- **`403`**, naming the connection, when the address's domain must sign in
  through its customer connection. It is decided from the domain alone, so it
  reads the same whether or not an account exists, and chapter 06's single
  answer holds.

Finishing and creating an account are limited per client address. The path to
return to, which travels inside the ticket, is held to the same site-relative
rule as section 12's. The site asks the service which connection an address
belongs to by its domain only, never by an account. **Shipped**. The crate's
flow suite has tests of the binding, a ticket spent twice and the enforcement
answer against a mock SSO service; they are behind a feature the nightly does
not build, and no run of them was read for this book.

*Example: `ex/p3/08-flow-suite/`.*

<figure>
<img src="/cap/img/p3-08-checks.svg" alt="what each of four handlers checks before a provider's word reaches the account rules - a social provider's callback, a customer's OIDC connection, a SAML response and a broker's ticket - each check marked shipped, tested or asserted">
<figcaption><b>Figure 3.08.3.</b>
Four doors, each with its own checks before a provider's word reaches the
account rules: a state spent once and a PKCE pair at a social callback; a
pinned issuer and the `id_token` verifier for a customer's OIDC; a configured
certificate and a structural read for SAML; the site's key and the browser's
cookie for a broker's ticket.
</figcaption>
</figure>

## A federated site drops the providers it loaded itself, and nobody gets an account they did not ask for

Once a broker is set, the providers the site's process loaded from its own
environment are dropped. No in-process provider path then runs beside the
service and around its switches; the crate's flow suite names that check. The
buttons a federated site shows come from the service, cached, and a recent
answer is served while the service is away. In either deployment the live
provider list is a snapshot replaced whole and never patched, so one request
sees one coherent configuration from start to finish.

A sign-in that matches no account does not make one. The site asks first, and
nothing is created until the answer is yes.

- **The question stays answerable for a bounded window**, held as a pending
  row whose token is stored as its SHA-256, as chapter 06's are.
- **The second-account question comes first.** Chapter 06's browser mark is
  read before the token is spent, so a person who chooses to create another
  account anyway comes back with the same token.
- **Two tabs make one account.** The same sign-in answered twice finds its
  identity linked by the first answer and signs in to that account.
- **Someone else may have been faster.** If an account appeared at the address
  meanwhile, a vouched address links to it and a typed one is refused.

A new account gets the site's default roles. A customer connection may carry
a limit on how long its sessions last, and the site gives the session that
lifetime. After every brokered sign-in a site may run a policy of its own
through a hook; an error there is logged and never undoes the sign-in.
**Shipped**. The flow suite's tests of all of this are the broker's, and no
run of them was read for this book.

*Example: `ex/p3/08-flow-suite/`.*

## Cross-site POSTs: two exemptions by exact path, and the return path stays site-relative

Chapter 06 introduced the origin guard: a state-changing request from an origin
the site does not claim is refused, as a belt to `SameSite=Lax` and an API that
takes only JSON. Two details belong here.

A request with no `Origin` header is allowed. That is a same-origin navigation
or a client that is not a browser, and neither is the attack the guard is for.

Exactly two paths are exempt, each matched by its exact shape.

- **Apple's callback.** The path must end with Apple's callback path and
  nothing else. It is safe without the guard because the body carries the
  single-use state this site minted, which a forged cross-site post cannot
  know. The crate's source says the match must never widen to anything under
  the OAuth paths.
- **One-click unsubscribe**, RFC 8058: the unsubscribe path followed by a
  non-empty token. A forged post there needs the account's token, and all it
  could do is turn that account's non-essential mail off.

A federated site receives no posts from identity providers at all, and the
SAML assertion consumer is the SSO service's, not a site's.

The path a sign-in returns to is the other cross-site edge. It is accepted
only as a site-relative path: it must start with one slash, not two and not a
slash and a backslash, and it is bounded in length. The crate gives the reason
here specifically: without the rule, a return path naming another site makes
the callback an open redirect, and an open redirect on an endpoint that has
just set a session cookie is a way to leak the credential. The rule applies
where a flow starts and to the path a broker's ticket carries. **Shipped**.
The return-path rule is **tested** by the nightly's run of the crate's unit
tests; Apple's form post and the guard elsewhere have tests in the flow suite,
which no run read for this book has executed with a database.

*Examples: `ex/p3/08-provider-table/`, `ex/p3/08-flow-suite/`.*

## What the cluster's own suite checks, and what it does not

The public suite for the leveled access path is written to sign a person in
at a real identity provider. An open-source OIDC provider, FerrisKey, runs in
containers beside PostgreSQL and `ytproxy`, and a small host program of the
suite is the smallest possible site that mounts `signon`, built on 1.1 from
the public registry.

- **The verifier is the crate's.** The host checks each `id_token` with the
  crate's verifier of section 7, against the provider's keys, its issuer and
  this client as the audience.
- **The address rule is applied.** The host refuses an address the provider
  has not verified, and refuses an account at that address whose address
  `signon` has not verified, rather than hand it the provider's groups.
- **Three refusals in one shape.** Text that is no token, a good token of
  another realm of the same provider, and a person's own token with one
  character of its signature changed all get `401` with one error.

The suite has a stated limit. The sign-in is scripted with the provider's
password grant, so there is no browser and no attempt to bind a nonce to, and
the host asks for none. The redirect flow, the state, PKCE and the nonce are
covered only by the crate's flow suite, which drives the real router against a
mock provider and a scratch PostgreSQL and is skipped where there is none. The
SAML verifier is covered by the crate's fixture tests; no source records a run
against a real SAML identity provider.

No run of this suite is recorded: the nightly does not run it, and no result
of it was read for this book. What its host checks is **asserted**, read from
its scripts. What a run read here does test is the crate's pure logic, in the
nightly's run of its unit tests: the provider table, the S256 transform, the
`id_token` verifier, the domain helpers and the return path. The flows, the
broker and the SAML verifier have tests of their own that this run does not
execute: the flows need a database it does not have, and the broker and SAML
are features it does not build.

*Example: `ex/p3/08-flow-suite/`.*

## Where the argument fails

**No second factor.** MFA and TOTP are not built, for chapter 06's reason: no
site asks for it yet, and the schema leaves room for one.

**SAML waits on a review.** The verifier is built, with tests against
fixtures, and the crate holds it back from customer connections until an
external security review. The sources state that gate, not its outcome.

**The flows have no run.** The crate's flow suite, its SAML tests and its
relying party's tests exist, and no run read for this book executed them;
the nightly runs the crate's unit tests without a database and without those
features, and the public suite has no recorded run.

**The policies live in another service.** Which domains must use their
connection, the session limit per connection, and provisioning and
deprovisioning by SCIM are the SSO service's. `signon` asks and applies; a site
that mounts only the broker inherits none of them by itself.

**No YT deployment.** Nothing in the YT sources describes a cluster running an
SSO service, a broker or a ticket. For YT today this is a library with one test
host, not an operated sign-in, and the cluster's own edge takes no identity
provider's assertion at all.

**No operator guidance.** No source says which providers a cluster operator
would register, or where a provider's client secret lives in a cluster;
chapter 05's store is never connected to them.

**Nothing is measured.** No source times a sign-in, a key fetch, a discovery
fetch or a ticket's redemption.

**The standards are named, not read.** The code cites clauses of OAuth2, PKCE,
OIDC Core and Discovery, RFC 9207 and XML-DSig; this chapter took the clauses
from the code and did not read the standards themselves.

## What follows

The crate already marks the handoff. The `groups` claim of an `id_token` and
the attributes of a SAML assertion are read for LABAC, and the 1.1.0 release
notes say what consumes them: mapping rules that turn what an identity
provider says of a person into the account's subject, run at each sign-in.
Chapter 09 defines the levels those rules produce, and chapter 10 the mapping
and the subject's version. Chapter 11 takes the subject to the places
enforcement lives, and chapter 19 is the end-to-end check of which this
chapter borrowed only the sign-in.

## Examples

Two are **verified**: the crate's own unit tests, as the nightly's run of them
logged them on the run read for chapter 19, trimmed where marked. One is
**simulated**: a program run on the machine this book was written on, and its
real output. Two are **illustrative**: the crate's flow suite and its protocol
libraries' tests, described with no output, because no run of them was read.
`ex/README.md` defines the classes.

- `ex/p3/08-pkce-and-state/` - the S256 transform checked against RFC 7636's
  own test vector, a fresh pair per attempt, a model provider that redeems a
  code only with its verifier and only once, and a state kept as its SHA-256
  and spent by the read that finds it: a replay, another provider, an old
  state and one never minted all refused. It marks that the table and the
  window are the model's, not the crate's.
- `ex/p3/08-provider-table/` - the crate's tests of the provider table: seven
  providers, exactly three that never vouch, a vouch that is `true` and
  nothing looser, the S256 challenge, GitHub's request with PKCE and Apple's
  with a nonce and a form post and none; then the connection name, the domain
  of an address, the public mailbox domains and the return path that keeps
  one slash.
- `ex/p3/08-id-token-verifier/` - the crate's tests of the `id_token`
  verifier: a good token, each bad claim, a tampered signature, HMAC and
  `none`, an unknown `kid`, and Apple's minted client secret. It marks that
  the key set is served by the test, not fetched from a provider.
- `ex/p3/08-flow-suite/` - the flow suite's tests, in process and through the
  broker, what each checks and what each needs. It marks that the nightly runs
  the in-process ones without a database, so they pass by returning early, and
  does not build the broker's at all, which is why the flows stay **shipped**.
- `ex/p3/08-saml-and-oidc-tests/` - the SAML verifier's attack table and
  conditions, the canonicalization's tests against libxml2, and the relying
  party's https and PKCE tests. It marks that no run of them was read, and
  which fixture set a run would use.

## Sources

Public, quotable with attribution:

- the public suite for the leveled access path in `yt-cluster-lite/tests`
  (PolyForm Noncommercial): its README (the sign-in scripted with the password
  grant, the host checking the `id_token` against the provider's keys, issuer
  and audience), its sign-in script (the three refusals), and its host
  program (the address rule, and why no nonce is asked).

Release notes: `signon/release-notes/1.1.0.md` (2026-11-22: groups and
attributes added to the verified claims and assertions, mapping rules run at
each sign-in) and `signon/release-notes/1.2.0.md` (published on crates.io
2026-11-29, though the note still says "Not published yet": the PKCE verifier
derived, not stored).

Internal, read for mechanism and not reproduced: `signon/README.md` on the
architecture, the endpoints, keys and what the tables keep, the tests and SSO;
`signon/DESIGN.md` on decisions, what the crate adds, OAuth2 and SSO, and what
is not built; the crate's features; the crate's source for the provider table
and its profile shapes, the state and PKCE, account resolution and the pending
sign-in, the `id_token` verifier, the OIDC relying party, the domain helpers
and the provider registry, the SAML verifier and its canonicalization, the
broker, the origin guard and the return-path rule; the crate's flow, SAML and
verifier tests, by name.

External, cited by the code and not read here: RFC 6749, RFC 7636 (PKCE),
RFC 9207, RFC 8058, OpenID Connect Core 1.0 (section 5.3.2) and Discovery 1.0
(section 4.3), SAML 2.0 Core and Bindings, XML Signature and Exclusive XML
Canonicalization 1.0.

<!-- nav -->
*[&larr; 3.07 Authentication for machines](07-authentication-for-machines.md) &middot; [up: Part 3](00-part.md) &middot; [3.09 LABAC defined &rarr;](09-labac-defined.md)*
<!-- /nav -->
