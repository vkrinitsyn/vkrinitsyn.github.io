# 08-pkce-and-state - a single-use state and a verifier only one party holds

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server, no provider and no database: its state table
is a dictionary that is gone when it ends. It was run on the authoring
machine on 2026-12-04, and the output shown is its real output from that run.
It models the mechanism as the chapter describes it; it does not exercise
`signon`, so it is evidence about the argument, not about the crate's code.
The one fixed input is RFC 7636's own test vector; every other value is drawn
at run time and thrown away.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.08, *SSO: OAuth2, SAML and the broker*
**Supports:** the section *`state` is single-use and server-side, and the
PKCE verifier is kept nowhere* - a state and a nonce drawn from 32 random
bytes per attempt, a row that keeps the state's SHA-256 rather than the
state, a callback that spends the row by the read that finds it, a replayed,
expired or other-provider state refused, and PKCE with the S256 method, under
which a code is worth nothing without the verifier that made its challenge.

## What it shows

1. **The standard's own vector.** The 32 octets of RFC 7636 Appendix B encode
   to the appendix's verifier, and the S256 transform of section 4.2 -
   BASE64URL of the SHA-256 of the verifier - gives the appendix's challenge
   exactly. That is the transform the chapter's crate applies; the vector
   fixes that the model applies it too.
2. **A fresh pair per attempt.** A verifier from 32 random bytes is 43
   URL-safe characters, its challenge is another 43, and the next attempt
   gets another verifier.
3. **What PKCE stops.** A model provider keeps the challenge beside the code
   it issues. The code with no verifier, or with another one, is refused; the
   code with the right verifier is redeemed once, and the same code again
   finds nothing. A party that took the code from the redirect has the code
   and not the verifier.
4. **The state row.** Starting an attempt stores a row under the state's
   SHA-256 with the provider, the return path, a nonce and the signed-in
   account, if any; the state itself is in no row. The callback takes the row
   and deletes it in one step. A replay finds nothing; a state finished at
   another provider is refused, and because the read spent it, the right
   provider then finds nothing too; a row past the window is refused; a state
   that was never minted is refused; a row made while someone was signed in
   comes back as a connect. No row is left.

## The run

```
$ python model.py
1. RFC 7636 Appendix B, the S256 test vector
   verifier from the 32 octets equals the RFC's: True
   S256 of it: E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM
   equals the RFC's challenge: True
2. a fresh pair for one attempt
   verifier: 43 URL-safe chars from 32 random bytes; challenge: 43 chars
   the challenge is not the verifier: True
   a second attempt gets another verifier: True
3. the token request: a code is redeemed only with its verifier
   the code, with no verifier:    400 invalid_grant
   the code, another verifier:    400 invalid_grant
   the code, the right verifier:  200 tokens
   the same code again:           400 invalid_grant (no such code)
4. the state: kept as its SHA-256, spent by the read that finds it
   the row holds the state itself: False
   first callback:           accepted (sign in or sign up)
   the same callback again:  refused: no such attempt
   finished at provider-b:   refused: minted for another provider
   ...and then at provider-a: refused: no such attempt
   signed in when started:   accepted (connect)
   past the window:          refused: older than the window
   a state never minted:     refused: no such attempt
   rows left: 0
```

Every line prints the same on every run: the random values themselves are
never printed, only what is compared.

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **Two different jobs.** The state ties the callback to an attempt this
  site started; PKCE ties the code to the party that started it. Section 4
  of the output is the first, section 3 the second.
- **Spent by the read.** There is no window between finding the row and
  deleting it in which a second callback could find it too: the model's
  `take` is one step, as one delete that returns the row is.
- **A hash, not the state.** A reader of the table learns nothing a callback
  could use.

## What it cannot show

- **The crate.** The table, its columns, the provider names and the window
  are the model's own; the crate's window is the code's and is not printed.
  The crate's own unit test of the S256 transform is in
  `ex/p3/08-provider-table/`.
- **1.2.0's derived verifier.** In 1.2.0, with the host's data key, the
  verifier is derived from the key and the state and kept nowhere. The model
  keeps it nowhere either, because it keeps no verifier row at all; it does
  not model the derivation, which is the crate's, in the published
  1.2.0. Its unit test is chapter 06's `ex/p3/06-keyed-code/`.
- **A provider.** No real authorization server is reached; which providers
  take PKCE is the chapter's table.

## Source

RFC 7636 (PKCE), section 4.2 and Appendix B, for the transform and the test
vector. The mechanism is the chapter's, read from the crate's source, which
is internal and is not reproduced.
