# 12-one-file-three-modes - one declaration file, and what each mode of the deploy would make of it

**Class: Illustrative** - not run for the book, so no output is shown at all.
The file below is written for this chapter from the keys Schema Guard's
public README and its 2.5.0 release notes show, and nothing else; what a
deploy would make of it under each mode is worked out from the README's
section *Row access* by the chapter's rules, not read from a run. Every rule
it leans on is one the crate's tests check (`ex/p3/12-the-declaration-read/`,
`ex/p3/12-against-a-real-server/`), but this file has not been deployed
anywhere.
**Requires:** to run: Schema Guard 2.5 or later behind a program that sets the
deploy's mode - `sge` 2.5 or later with `security=lsr` or `security=rls` among
its migration options - and a PostgreSQL database it may create the three
tables in. The person's ids and levels come from `signon`, which this file
does not name.

**Chapter:** 3.12, *Declaring levels in the schema*
**Supports:** the sections *`schemaPath` is a path of joins, not a
predicate*; *Levels are named paths beside `dml`*; *The mode belongs to the
deploy, not to the table*; and *What the file is checked for before any DDL
runs* - one file, three outcomes, and the checks the stricter rewrite variant
makes first.

## The file

```yaml
database:
  - schema:
    schemaName: public
    tables:
      - table:
          tableName: projects
          security:
            schemaPath: {dml: [dept], clearance: [clearance]}
            alias: dept
          columns:
            - column: {name: id, type: int, constraint: {primaryKey: true, nullable: false}}
            - column: {name: dept, type: text}
            - column: {name: clearance, type: smallint}
      - table:
          tableName: docs
          security:
            schemaPath:
              dml: [public.docs.project_id, public.projects.dept]
              clearance: [public.docs.project_id, public.projects.clearance]
              review: [review_level]
            softDelete: deleted_at
          columns:
            - column: {name: id, type: int, constraint: {primaryKey: true, nullable: false}}
            - column:
                name: project_id
                type: int
                constraint: {foreignKey: {references: public.projects}}
            - column: {name: review_level, type: int}
            - column: {name: deleted_at, type: timestamptz}
      - table:
          tableName: tasks
          security: {schemaPath: [public.tasks.project_id, public.projects.dept]}
          columns:
            - column: {name: id, type: int, constraint: {primaryKey: true, nullable: false}}
            - column: {name: project_id, type: int}
```

`clearance` and `review` are this file's level names; the README's own example
uses its name for the security access level, and any name of the schema's own
is a level. Whatever names a file uses, a person is compared by the same
spelling in `signon`'s rules.

## What the file says

| table | `dml` path, and its entity | levels | alias |
|---|---|---|---|
| projects | its own `dept` - the entity `public.projects.dept` | `clearance`, its own column | `dept`, said here: the defining table |
| docs | one hop: `project_id` to the project, by the project's one-column key, to its `dept` | `clearance` through the same hop; `review`, its own column | taken from projects, not repeated |
| tasks | the same hop, `dept` alone | none | taken from projects |

A soft delete on a document sets `deleted_at`; an update that sets it, or
touches a row it already marks, needs the soft-delete values as well as the
update ones.

## What each mode would make of it

| the deploy's mode | what is made |
|---|---|
| off - not said, `off`, or a word that is no mode | the three tables and nothing else: no SQL part, no registry row, no policy; through `sge`, a word that is no mode is said in the log |
| `security=lsr` through `sge` - the rewrite mode, without the file's checks | the SQL part once, and three registry rows - each path as written, the alias `dept`, the entity, and for projects and docs their levels as a map; no policy, and any policy an earlier deploy made on these tables taken off |
| row-level security - `security=rls` | the same registry rows, then on each table row-level security enabled and forced and one policy per action: projects compare their own `dept` and `clearance`; docs an `EXISTS` over the hop to the project for the department and its `clearance`, and their own `review_level`; tasks the same `EXISTS` for the department alone - and because the projects' policies apply to it, a task of a project above the reader's clearance stays hidden |

The text of the policies is not shown here because it was not generated for
this file; what the crate generates for files of this shape is in chapter 11's
example `ex/p3/11-the-policies-text/` and in the tests cited above.

## What the checked rewrite variant would look at first

Text that names the rewrite mode to Schema Guard itself selects the variant
that checks the file before anything is changed:

- every step a column of a table of this file - `docs.project_id`,
  `projects.dept`, `projects.clearance`, `tasks.project_id`, each defined
  here;
- each hop's table, projects, with a one-column primary key - `id`;
- the foreign key the file declares on `docs.project_id` pointing at
  projects, the hop's next table; `tasks.project_id` declares none, so only
  the column and the key are checked;
- one alias for one entity - `dept` for `public.projects.dept` - and one
  entity for `dept`.

The file passes all four as written. Change the docs' level path to end at
another table's column, or the review level's column to `text`, and the deploy
says which level of which table is wrong before any DDL; give tasks
`alias: project` and it is refused under either mode as an alias against its
entity's.

## What to look for

- **No mode in the file.** Nothing in the file says how it is enforced.
  The same text deploys into one database for the proxy's rewrite and into
  another with policies, which is how the public fixture of chapters 09 to 11
  deploys its file.
- **A child inherits by following.** tasks declares no level and is still as
  hidden as its project under row-level security.

## What it cannot show

- **A result.** Nothing here was deployed. That a deploy of a file like this
  makes what the table above says is **tested** for the crate's own files,
  not for this one.
- **Who sees what.** That depends on the ids and levels `signon` gives a
  person, which this file does not and cannot say.

## Source

Schema Guard's `README.md` (MIT), section *Row access*, and
`release-notes/2.5.0.md`, for every key and rule used here; `sge/README.md`
(MIT), section *YT Cluster*, for the migration options. The file is this
book's own.
