# 04-classes - two populations, one query

**Class: Illustrative** - not run for the book, so no output is shown.
**Requires:** any PostgreSQL, and the privilege to read `pg_stat_activity` for
other sessions (superuser or `pg_read_all_stats`). Nothing cluster-specific.

**Chapter:** 1.04, *Availability is a service level, not a letter*
**Supports:** claim 18 - the service level belongs to the class of request, not
to the database - and the condition attached to it, that the long transaction
must not be able to take the short one's resources.

## What it shows

Every transaction currently open, grouped two ways at once: by **how long it has
been running** and by **where it came in from**. The two groupings together are
the diagnosis the chapter asks for.

A healthy picture has two clearly separated populations: user-facing work
measured in milliseconds, and analytical or maintenance work measured in
minutes, arriving from different applications or roles. An unhealthy picture has
a long transaction arriving on the *same* path as the short ones - a report run
from the application's own connection pool - and the chapter's position is that
this is an SLA breach rather than slowness, because it spends the user-facing
path's budget on work that has no user waiting.

The query also reports what each long transaction is **holding**: the locks and
the oldest snapshot. A reporting transaction that holds nothing is a different
problem from one that pins a snapshot and stops vacuum.

## How to run it

```sh
psql -f classes.sql                      # the two populations, now
psql -v secs=60 -f classes.sql           # change what counts as "long"
watch -n 5 'psql -qf classes.sql'        # while a load test runs
```

## What to look for

- **Is there a gap between the two populations?** A bimodal distribution is the
  healthy shape. A continuum means the classes are mixed, and no database setting
  will separate them - the separation is an application decision.
- **Does any long transaction share an `application_name` or a role with the
  short ones?** That is the breach. The fix is a separate pool, a separate role,
  or a separate node - chapter 28's analytical path exists so that the answer can
  be "a separate engine entirely".
- **`backend_xmin` on a long transaction.** A session holding the oldest snapshot
  is the one making the short path slower in a way that will not show up in that
  path's own metrics at all. That is what makes the condition on claim 18
  load-bearing rather than decorative.

## Source

The chapter's two populations and the service-level argument are its own, in
§Two populations, one database. The query is written for the book from standard
`pg_stat_activity`, `pg_locks` and `pg_blocking_pids` - documented engine
surfaces, nothing from the extension. The response-time thresholds the chapter
argues against (0.1, 1 and 10 seconds) are from the literature it cites.
