# 13-a-pdf-sealed-and-read-back - a file stored through the proxy, read back by another person, and an envelope on the node

**Class: Illustrative** - the public suite's LABAC demonstration,
`yt-cluster-lite/tests/demo/labac/`, is a scripted screen with no assertions, and
no run of it is recorded in the nightly or anywhere else read for the book.
So no output is shown. What follows is what its scripts do, read from them.
**Requires:** the test repository's hierarchy fixture with its store (two
clusters in containers), the LABAC fixture's identity provider, PostgreSQL
and etcd, `tmux`, a `ytproxy` built with its `colenc` feature, and the
`signon` build whose database holds the table of groups that encrypt
columns - `signon` 1.2, published on crates.io.

**Chapter:** 3.13, *Column encryption*
**Supports:** the sections *Encryption is declared by a group, not by a
table* - one access group of the demonstration names the encrypted column;
and *The declaration holds a secret's name, never a key* - the group's row
names a store secret, and the proxy opens it as an approved member of the
store on the node's host. It is the chapter's **demonstrated** path, end to
end, and evidence of nothing beyond a screen that was scripted to run.

## What it does

The setup, `prepare.sh`, does four things the chapter names.

1. **The column's key goes into the store.** The store's secrets are turned
   on in the upper cluster and a column key is put as a store secret, under
   a name.
2. **The group names the column.** One row in `signon`'s table of groups
   that encrypt columns: the demonstration's one access group, marked as
   encrypting, with a JSON entry for the table's file column by its full
   name - database, schema, table, column - naming that store secret and the
   type `bytea`. The mapping rules give each person an encryption level from
   the identity provider's groups, as they give the security access level.
3. **The proxy joins the store.** `ytproxy`, built with `colenc`, runs inside
   the node's container, enrolls with its own key pair, is approved by the
   operator on the leader, and reads the store's mirror from the etcd on its
   node over the loopback.
4. **The table is deployed.** A documents table with a department, a level,
   a title and a file column, under the rewrite mode, as chapter 12's
   examples deploy one.

The fifth scene of `director.sh` is the column encryption:

1. The operator stores a small PDF in the file column of a new row,
   through the proxy: the proxy seals it on the way in.
2. A second person, cleared for that row, selects the file through the proxy
   and pipes it to a PDF-to-text tool: its text comes back.
3. The second window queries the node's table directly, not through the
   proxy: the file column holds an envelope, not the PDF.

## How to run it

From a checkout of `yt-cluster-lite/tests`, with the proxy and the LABAC host
program built as `prepare.sh`'s header says, and the hierarchy fixture up:

```sh
demo/labac/prepare.sh
demo/labac/run.sh
```

`run.sh` opens the screens; `director.sh` plays the scenes in them.

## What to look for

- **Nothing in the application changed.** The second person's query is an
  ordinary SELECT of a column; the opening is the proxy's.
- **The node holds the envelope.** The direct query is the threat model's
  view: what a database backup or a node's role would hold.
- **No key in the group.** The group's JSON names the secret; the key is in
  the store, sealed under the master key.

## What it cannot show

- **That it passes.** It asserts nothing and has no recorded run.
- **The refusals.** No scene reads the column without the group or the
  level, or tampers with a stored value. Those are the proxy's unit tests,
  `ex/p3/13-the-proxys-own-tests/`, not in a run read.
- **The public LABAC environment.** `yt-cluster-lite/tests/labac/`, chapters 09 to
  12's, builds on the published `signon` 1.1 and seals no column.

## Source

`yt-cluster-lite/tests/demo/labac/` (PolyForm Noncommercial): the headers of
`prepare.sh`, `run.sh`, `director.sh` and `show.sh`, the table in
`schema.yaml`, the rules in `signon.json`. The group's row, the secret's name
and the proxy's settings are described in words, as the chapter describes
them.
