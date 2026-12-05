# 19-a-gate-that-fails-closed - a release built, gated and held until every step passes

**Class: Simulated** - `model.py` in this directory is a self-contained
Python program with no build, no scanner, no network and no registry. It was
run on the authoring machine on 2026-12-04, and the output shown is its real
output from that run. It models the rules the chapter states for a release:
a bill of materials per binary made at the build, a component that names no
license stopping the build, a gate of three checks that each run whatever
the others found, a check that cannot run failing the gate, and a publish
only after every suite, the build and the gate have passed. Its binaries,
crates, versions, scores and suites are its own, not the package's, and no
finding in it is a finding of any scan. It is evidence about the argument,
not about the nightly.
**Requires:** Python 3 and its standard library, nothing else. Run here with
Python 3.11.4 on Windows.

**Chapter:** 3.19, *Verified*
**Supports:** the sections *An SBOM is a build artifact, and a crate without
a license stops the run* - one bill of materials per binary, made where the
binary is made, and a component with no license as a stop rather than a
warning; and *What a release must pass before it is published, and what is
watched after* - the gate's three checks, each run whatever the others
found, red on a high or critical finding that has a fix, the own tree's
crates compiled with unsafe code forbidden, a check that cannot run failing
the gate, and a package built and gated but not published while a suite has
failed.

## What it shows

1. **Every step passes.** Three binaries, three SBOMs, the three checks
   pass, and the release is published.
2. **A suite fails.** The package is built and every check passes, and it
   is still not published. This is the shape of the nightly's runs of
   2026-12-04 that the chapter reads: a package built, its SBOMs read, and
   no publish because other suites failed.
3. **A component names no license.** The build stops at it, naming the
   binary and the component. With no package from the run, the image check
   cannot run, and so fails: nothing is left to publish by accident.
4. **A high finding with a fix.** The first check is red; the other two
   still run and report their own results.
5. **A high finding with no fix yet.** Not red by the rule, which fails only
   where a fix exists; the release is published.
6. **The scanner cannot run.** The check fails rather than passing.
7. **Unsafe code in an own crate.** The compiler, not a scan of the source,
   refuses it, and the second check is red.

## The run

```
$ python -I model.py

== every step passes
   suites: 3 passed, 0 failed
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: pass - nothing high with a fix
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: pass - nothing high with a fix
   gate: passed; PUBLISHED

== a suite fails: the package is built and gated, and held
   suites: 2 passed, 1 failed (suite-2)
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: pass - nothing high with a fix
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: pass - nothing high with a fix
   gate: passed; not published

== a component names no license
   suites: 3 passed, 0 failed
   build stopped: tool links crate-d 0.1.0, which names no license
   gate 1 the crates of the tested source: pass - nothing high with a fix
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: FAIL - no package from this run to build an image from
   gate: failed; not published

== a high finding with a fix, in the crates
   suites: 3 passed, 0 failed
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: FAIL - crate-c 2.0.1: score 8.1, a fix exists
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: pass - nothing high with a fix
   gate: failed; not published

== a high finding with no fix yet
   suites: 3 passed, 0 failed
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: pass - 1 high with no fix: not red by this rule
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: pass - nothing high with a fix
   gate: passed; PUBLISHED

== the scanner cannot run
   suites: 3 passed, 0 failed
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: FAIL - the scanner did not run
   gate 2 the own tree: pass - no high advisory; the own crates compile with unsafe code forbidden
   gate 3 the image: pass - nothing high with a fix
   gate: failed; not published

== unsafe code in an own crate
   suites: 3 passed, 0 failed
   built: 3 binaries, 3 SBOMs, every component with a license
   gate 1 the crates of the tested source: pass - nothing high with a fix
   gate 2 the own tree: FAIL - the compiler refused unsafe code in server-core
   gate 3 the image: pass - nothing high with a fix
   gate: failed; not published
```

The output is shown in full; the long lines are the program's own.

## What to look for

- **"gate: passed; not published"** in the second case. A gate that passes
  does not publish by itself: the suites and the build have to pass too.
- **"gate 3 the image: FAIL - no package from this run"** in the third. A
  check with nothing to check fails; it does not pass for want of input.
- **The other two checks still printed** wherever one is red. Each check
  runs whatever the others found, so one red result does not hide another.
- **"1 high with no fix: not red by this rule"** in the fifth. The rule is
  narrow on purpose, and a release can be published with such a finding
  known.

## What it cannot show

- **That the nightly behaves so.** The rules are the chapter's, read from
  the nightly's scripts; the record that the gate passed before the
  publishes of 1.21.7, 1.21.8 and 1.21.9 is the chapter's, from the
  nightly's results file, and is not reproduced here.
- **Which steps the nightly skips.** The model runs every step in every
  case so that each result shows; the order the nightly keeps and what it
  skips after a failure are not modelled.
- **Anything a scanner reports.** The findings are the model's own data.
  This book prints the gate's rule and its step results, and no result of a
  scan.
- **What is watched after a release.** The public workflows that scan YT
  Cluster lite, `sge` and the published image on a schedule are listed in
  the chapter, with no run of them read; nothing here models them.

## Source

`model.py` in this directory. The rules are the chapter's two sections on
the bill of materials and on the release gate.
