# Examples

Not part of the book's prose. This tree is step 3 of the plan: one directory per
example, named `pN/CC-slug/`, where `CC` is the chapter that references it. Each
directory carries a `README.md` saying what the example shows, **how it was run
and on what**, and what to look for in the result.

The directories are shared by both editions, like `img/`. Code, comments and
these READMEs are in English only; the chapters that cite them are in both.

## The four classes

Every example declares its class on its first line, and the class says one thing
only: **where its output came from.** The first three are the plan's; the third
was added when the examples were built, for the reason given below.

- **Verified** - lifted from a repository test or example directory that runs in
  CI, with its path cited. Preferred everywhere.
- **Reproduced** - run against a real cluster, with the output pasted as it came
  back.
- **Simulated** - a self-contained program with no database. It runs as printed,
  and any output shown under it is the real output of that program - but it
  models a mechanism rather than exercising the product, so it is evidence about
  an argument and never about the code.
- **Illustrative** - not run for the book, so no output is shown at all.

What an example *needs* in order to run is a separate line, `Requires:`, because
it is a different question from where the output came from. An example can be
perfectly runnable on a plain PostgreSQL and still be **Illustrative** here,
which is simply the honest statement that nobody has run it yet.

**No output in this tree is invented.** Where an example cannot be run from the
machine the book was written on, its README says so and shows no output at all,
rather than a plausible transcript. Where a figure is already in the book, the
README cites the chapter and the conditions instead of reprinting a number as if
this example had produced it.

A **Reproduced** example is the only class that may show cluster output, and at
the time of writing there are none: the authoring machine has no cluster, no
container runtime and no local PostgreSQL. Examples written to be run on a lab
are marked **Illustrative** with their run instructions intact, so that running
them is a matter of having the lab rather than of writing anything new.

## The lab the illustrative examples assume

Unless a README says otherwise, "the three-node lab" means three PostgreSQL 18
instances, each with the cluster extension installed and the service running,
reachable from one another, with `max_prepared_transactions` raised. The test
repository's own initialisation file is the reference for the configuration rows
a fresh node needs: `yt-cluster-lite/tests/it_init.sql`. The public Docker guide's
compose file brings up the same shape without the repository.

Three conventions the examples follow, because the product does:

- A node is named by its own uuid, and the service refuses any other name.
- Configuration is rows in one table, so an example that changes behaviour is an
  `insert` or an `update`, not a file edit and a restart.
- `yt_info(...)` answers in the same row shape as that table, so an example that
  checks state is a `select`.

## Running them at all

Nothing here installs anything or writes outside its own directory. The scripts
take node addresses from the environment and refuse to guess:

```sh
export NODE1=... NODE2=... NODE3=...
```

Each script says in its header which of the three it must run on, and none of
them assumes shell access to the other two unless it says so.

## Part 5: the suites' lab run

Part 5's **Verified** examples quote the end-to-end suites of `yui` itself,
as one run of them logged its results: `tests/run.sh` on the project's lab
docker host, 2026-12-06 23:50 to 2026-12-07 00:03 UTC, read from the
runner's `target/suites/` files. Those suites are the repository's own tests
and the output is theirs, but they are run by hand, not in CI; the one
workflow every push runs is the four login tests, quoted in
`p5/14-what-ci-runs/`. Each README names its run, the tree it was made on
(`8a808fd` with uncommitted changes, committed as `263e232`), and the
published commit `f1f521f` its code is quoted from. One of them,
`p5/08-the-first-no-code-suite/`, is a failing run, and says so.
