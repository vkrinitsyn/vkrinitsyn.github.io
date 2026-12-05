# 10-two-mappings - a role onto key ranges, claims onto a subject, a token of a version

**Class: Simulated** - `model.py` in this directory is a self-contained Python
program with no database, no identity provider, no etcd server and no
`signon`. It was run on the authoring machine on 2026-12-04, and the output
shown is its real output from that run. It models the two mappings as the
chapter describes them; it does not exercise the crate, so it is evidence
about the argument, not about the crate's code. Its roles, keys, groups,
rules, people and level names are its own, and its token is its claims with
no signature, because the point is what a token carries.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.10, *Mapping roles to attributes*
**Supports:** the sections *Adjacent grants cover together: the decision on a
range*; *A mapping rule reads one claim and gives up to five things*; *The
subject is the result; the version is its identity*; *Named levels: the
highest rule, and a person's own row above it* - the highest rule counts and
a word gives nothing; *A ceiling caps actions, not levels; no rule means no
subject*; *The token carries an account, a version and the levels asked*; *A
level asked lives in the session, never in the shared ids* - the token's top
and the refusals; and *Groups change at the provider: three changes, two
modes, the old token refused* - the sequence, without a provider or a proxy.

## What it shows

1. **A role onto key ranges.** A decision on a range from a role's grants,
   with etcd's range convention: an empty end is the key alone, a zero byte
   every key from the key on, anything else the end, not included. Only
   grants that give the permission count; they are sorted and swept, and the
   first one past the covered stretch is a gap. A prefix grant `/app/` to
   `/app0` covers a key and the whole prefix and nothing past its end; two
   adjacent grants cover a range across both, listed in either order; a gap
   refuses the range that spans it; a read grant and a write grant side by
   side do not cover a read across both; a grant of 3 serves a read and a
   write; a longer key is another key; a grant from a key on covers any range
   starting within it, and a bounded grant never covers an unbounded range; a
   permission that is not 1, 2 or 3 is refused.
2. **Claims onto a subject.** Seven rules in id order, by regular
   expression, prefix, name and the provider's group id, giving an ABAC group,
   a label with its level, a ceiling, a PostgreSQL role and a named level from
   a capture. One person's claims make a subject: the groups and labels as
   sets, the roles once each, the lowest ceiling, the highest named level - a
   level that is not a number gives nothing - and the ids of the rules that
   fired. The same claims again keep version 1; a contractor claim lowers the
   ceiling to 2 and moves the version to 2, with the clearance left at 5. A
   person whose claims fire no rule has no subject and is refused a token.
3. **The token.** A token carries the account, the version and, only when
   asked, the levels it was minted at. Asking above one's own level is
   refused, and so is any level of a name the person holds none of. A token
   is current only while its version is the stored subject's: when the
   version moves, the token of the old version, and the one minted at a lower
   level, are both stale.
4. **A group change at the provider.** Until the next sign-in the token is
   still current, because the model has not been told. The next sign-in
   remaps the claims, the version moves, the new token is current and the one
   before is not. A person left with no group that any rule reads has no
   subject and is refused a token.

## The run

```
$ python model.py
1. a role onto key ranges: the grants together, not one of them
   a prefix grant /app/ read                  yes
     the same, a write                        no
     the whole prefix                         yes
     past its end                             no
   adjacent a..c + c..e, listed c..e first    yes
     the whole a..e                           yes
   a gap: a..c + d..f, asked b..e             no
     asked d..e, inside one                   yes
   read a..c + write c..e, read a..e          no
   a grant of 3 on k: read                    yes
     write                                    yes
     a longer key kk                          no
   every key from m on: z..                   yes
     a..: starts before it                    no
   a bounded a..m, asked a..                  no
   a want of 4                                no
2. a provider's claims onto a subject, by rules in id order
   pat: groups ['team-billing'], labels [('site', 'north', 3)]
        roles ['staff'], ceiling 4, levels {'clearance': 5}
        rules fired [1, 2, 3, 4, 7]; version 1
   the same claims again: version 1
   a token: {'sub': 'pat', 'ver': 1}; current: True
   asked clearance 3: {'sub': 'pat', 'ver': 1, 'lv': {'clearance': 3}}
   asked clearance 6: refused: clearance=6 is above your own (5)
   asked audit 1: refused: audit=1 is above your own (0)
   a contractor claim added: ceiling 2, version 2, clearance still 5
   the token of version 1: current False; the one at level 3: current False
   lee, claims of a group id g-7f3: ['auditors']
   kim, /teams alone: subject None; token page refused: no subject
3. a group change at the provider, seen at the next sign-in
   pat signs in: token {'sub': 'pat', 'ver': 2}
   the provider moves pat from /teams/billing to /teams/support
   until the next sign-in the token is current: True
   next sign-in: version 3, groups ['team-support']
   the new token {'sub': 'pat', 'ver': 3}: current True
   the token before: current False
   pat loses every group but a site: version 4, still a subject (rule 2 fired)
   pat loses every group: subject None; token page refused: no subject
   the token before: current False
```

The program draws nothing at random; it prints the same on every run.

## How to run it

From this directory:

```sh
python model.py
```

It opens no socket, reads no file and writes nothing.

## What to look for

- **Together, not one.** In section 1 neither `a..c` nor `c..e` covers
  `b..d` alone, and together they do; the order the grants are listed in does
  not matter. A grant of the other permission closes no gap.
- **The version is the access.** In section 2 the second mapping of the same
  claims keeps version 1, and the contractor claim moves it although the
  clearance did not change: a lower ceiling is a change of access.
- **Nothing in the token but a pointer.** The token has no groups, labels or
  roles; whoever checks it reads the stored subject, and a token of an older
  version answers nothing.
- **The provider is not `signon`.** In section 3 the move at the provider
  changes nothing until the next sign-in.

## What it cannot show

- **The crate.** The rules, the people and the levels are the model's own.
  The crate's tests of the same rules are
  `ex/p3/10-the-crates-mapping-tests/`, not in any run read.
- **What it leaves out.** No issue time or expiry, no signature, no SCIM
  change, no per-person level row, no one-mapping-at-a-time lock, no TOML
  file and no label cap applied to an entry; the label's level is carried and
  not used.
- **A consumer.** No etcd server decides a request here and no proxy filters
  a row. The consumers' own tests that ran are
  `ex/p3/10-etcds-ranges/` and `ex/p3/10-the-proxys-levels/`; the public
  fixture's group changes are `ex/p3/10-the-regroup/`.

## Source

The mechanism is the chapter's, read from `signon`'s key-range and LABAC
source, which is internal and is not reproduced.
