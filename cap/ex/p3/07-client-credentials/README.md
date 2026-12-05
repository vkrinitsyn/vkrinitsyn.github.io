# 07-client-credentials - one row, a hashed secret, and a token the row outranks

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no server and no PostgreSQL: its database is an
in-memory SQLite that is gone when it ends. It was run on the authoring
machine on 2026-12-04, and the output shown is its real output from that run.
It models the mechanism as the chapter describes it; it does not exercise
`signon`, so it is evidence about the argument, not about the crate's code.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.07, *Authentication for machines*
**Supports:** the sections *Client credentials: RFC 6749 section 4.4, and
nothing above it* - the request in two shapes, the answer, the refusals that
all read `invalid_client`, a secret of 32 random bytes kept as its SHA-256;
*The token is a claim; the row is the authority* - the signature check
against the current check, a role changed in the row, a switch that ends
earlier tokens and a switch back that does not revive them; *An API key is
looked up by its hash, never compared*; and *Rotation and the switch are the
whole of revocation*.

## What it shows

The program keeps one service account as one row, with a secret column per
way in (two of the three: a client secret and an API key; the PostgreSQL
password is left out), a switch and one rotation stamp. Every secret is made
at run time from 32 random bytes and the row keeps only its SHA-256. A model
of the token endpoint takes the RFC 6749 section 4.4 grant with the client id
and secret as form fields or as HTTP Basic, and answers a signed token of type
`Bearer` with `Cache-Control: no-store`. A current check verifies the token,
then reads the row: switched on, and not stamped after the second the token
was issued in. The role it returns is the row's.

The names in the program - its table, its columns, the API key's prefix, the
token's lifetime and claims - are the model's own and not the crate's; the
chapter keeps the crate's in words. The model's token carries only the three
standard claims it needs (`sub`, `iat`, `exp`).

## The run

```
$ python model.py
1. one row, no way in until one is set
   name 'etl:x': a name may not contain ':'
   made 'etl'; a token asked for before a secret is set: 401 invalid_client
   secret made: 43 URL-safe chars from 32 random bytes; the row keeps 64 hex chars of SHA-256
   the secret is in the row: False
2. the token endpoint
   form fields: 200 token_type=Bearer access_token=[JWT, cut] expires_in=[cut] Cache-Control: no-store
   HTTP Basic:  200 token_type=Bearer access_token=[JWT, cut] expires_in=[cut] Cache-Control: no-store
   Basic 'etl:s3cr:et' splits at the first colon: id 'etl', secret 's3cr:et'
   another grant:   400 unsupported_grant_type
   no credentials:  401 invalid_client
   unknown name:    401 invalid_client
   wrong secret:    401 invalid_client
   switched off:    401 invalid_client
3. the token is a claim; the row is the authority
   claims in the model's token: ['exp', 'iat', 'sub']
   signature check, the right key: True | another key: False
   a header that names another algorithm: False
   current check: ('etl', 'app_ro')
   role changed in the row; current check: ('etl', 'app_rw')
   switched off: None
   switched on again, the old token: None
   a token issued after the switch: ('etl', 'app_rw')
4. an API key is looked up by its hash
   the API key rotated a second later; that token: None
   a string without the prefix: None | queries run: 0
   the key: ('6e85f2ff-271a-4973-8a46-aae0db88b070', 'etl', 'app_rw', '["loaders"]') | queries run: 1
5. rotation and the switch are the whole of revocation
   old secret: False | new secret: True
   switched off - secret: False | API key: False
```

The program cuts the token and its lifetime itself, before printing. The
account's id is a fresh uuid on every run; everything else prints the same.
The program sleeps a little over a second between some steps, because the
current check compares whole seconds, as JWT times are.

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **The row before the token.** In step 3 the token is unchanged throughout;
  what the current check answers changes with the row. That is what makes a
  bearer token revocable with no list of tokens.
- **The switch back.** Switching the account on again does not revive the
  token issued before it went off, because the switch stamps the row.
- **One stamp for every way.** In step 4 rotating the API key ends a token
  that came from the client secret: the stamp is one per row.
- **No answer names a name.** An unknown name, a wrong secret, an account
  switched off and no credentials at all read the same.
- **No query without the prefix.** A string that cannot be an API key costs
  no query; one that can is found by its hash or not at all.
- **The Basic split.** A colon in the secret survives, because the split is
  at the first colon; that is why a name may not contain one.

## What it cannot show

- **The crate.** The lookups, the token and the check are this program's;
  the crate's are its own code, and the chapter tags them **shipped**.
- **The PostgreSQL password.** The model leaves out the third way and its
  argon2.
- **The algorithm choice.** The model has one HS256 key; the crate's 1.2.0
  ES256 key is **shipped** and is not modelled.
- **Time and limits.** The token's lifetime, the clock leeway and the limit
  per client id are the crate's and are not printed; nothing here is timed.

## Source

The mechanism is the chapter's description of the crate; RFC 6749
section 4.4 for the grant and RFC 6750 for the bearer token type. The program
and its output are this directory's own.
