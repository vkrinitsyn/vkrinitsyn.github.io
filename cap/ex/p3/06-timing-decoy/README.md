# 06-timing-decoy - a wrong password and a name with no account take as long

**Class: Simulated** - `src/main.rs` in this directory is a self-contained
Rust program with no database and no socket. It was run on the authoring
machine on 2026-12-04, and the output shown is its real output from that run.
It models the decoy as the chapter describes it, with the same `argon2`
crate at its defaults; it does not exercise `signon`, so it is evidence
that the decoy evens out the time, not a measurement of the product.
**Requires:** Rust and `cargo`, and the `argon2` crate 0.5.3 (the version the
nightly's build of `signon` compiles). Run here with rustc 1.94.0, a release
build, on Windows.

**Chapter:** 3.06, *Identity: `signon`*
**Supports:** the section *One answer for every rejection* - its second
bullet, that when no account matches, sign-in still runs argon2 against a
real hash computed once per process and never matched, so that an
unregistered address does not answer measurably faster than a wrong password
on a real account. And, from the section before it, that a password is kept
as a PHC string with a fresh salt.

## What it shows

The program keeps one account, with a password hashed by
`Argon2::default()` under a random salt. At start it also hashes a random
value nobody knows: the decoy. A sign-in looks the name up; with an account it
verifies the password against the account's hash, and with none it verifies
the password against the decoy and refuses. It then times three sign-ins, 51
times each, and prints the median and the range.

## The run

```
$ cargo run --release
stored:          $argon2id$v=19$[parameters cut]$[salt, 22 chars]$[hash, 43 chars]
same password, hashed again, same string: false

sign-in                    answer    median, ms       range, ms
the right password             in          64.1   55.3 to 77.5
a wrong password          refused          66.0   53.8 to 82.7
a name with no account    refused          65.4   55.0 to 148.9
```

The program cuts the PHC string's parameter field itself, before printing:
the chapter prints no cost parameter, because they are the dependency's. The
salt and the hash are new on every run; the times move from run to run with
what else the machine is doing, and the three medians stay together.

## How to run it

From this directory:

```sh
cargo run --release
```

It opens no socket, reads no file and writes nothing but its build.

## What to look for

- **The refusals cost the same.** A wrong password and a name with no
  account each run one argon2 verification, so their medians sit within the
  noise of each other and of the right password. Without the decoy, the third
  row would do no argon2 work at all, and that difference is what would name
  the registered addresses.
- **The decoy is never matched.** It is a hash of a random value made at
  start and thrown away, so no password a caller sends can sign in through
  it.
- **The salt.** The same password hashed twice gives two different strings.

## What it cannot show

- **The product's timing.** The program is a model with the same crate at
  the same defaults; the times are this machine's, in this program, and the
  chapter states that nothing about `signon` is measured.
- **The rest of the request.** A real sign-in also reads the database and
  writes an event. This program has neither, so it shows only that the
  argon2 work is the same in the two refusals.
- **The cost parameters.** They are cut from the output on purpose.

## Source

The decoy and the hashing are the chapter's description of the crate. The
program and its output are this directory's own.
