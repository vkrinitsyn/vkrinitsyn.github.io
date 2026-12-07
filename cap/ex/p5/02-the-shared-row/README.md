# 02-the-shared-row - the bytes of `yui`'s configuration row, and the save that guards it

**Class: Illustrative** - read from `src/ytc/config.rs` and
`src/ytc/db.rs` at `f1f521f` (`yui` 0.4.1, MIT). The unit tests named
below are in the same file; no run of them was read for this book, so no
output is shown.
**Requires:** to run the tests: a checkout of `yui` and `cargo test`. The
test that starts `ytctl`'s console and `yui` on one row is `ytctl`'s, and
it is marked to be run by hand.

**Chapter:** 5.02, *`ytctl`: the console installer and operator*
**Supports:** the section *One configuration row, two programs* - the
row's layout, its seal, its binding to an instance and a version, the
checksum, and the compare-and-swap save.

## What it shows

The table, one row per instance:

```sql
CREATE TABLE IF NOT EXISTS public.ytcc_cfg (
  instance UUID PRIMARY KEY,
  config BYTEA NOT NULL,
  checksum BYTEA NOT NULL
);
```

(`tests/README.md` gives this statement for a test set-up; `yui` names
the table with `--config`.)

`config`, in the second format, which `ytctl` writes too:

| bytes | what |
|---|---|
| 4 | `YTC2` |
| 8 | the row's version, big-endian; each save raises it |
| 12 | a nonce from `/dev/urandom` |
| rest | AES-256-GCM of the JSON, with its 16-byte tag |

The cipher's key is `HKDF-SHA256(key file, info "ytcc-config/2
encryption")`. Its associated data is

```
"ytcc-config/2" 0x00 <instance id> 0x00 <version, 8 bytes big-endian>
```

so the row opens only for its own instance and only at the version it
carries. `checksum` is `HMAC-SHA256` of the JSON under a second key from
the same file (`"ytcc-config/2 checksum"`). The key file has other
purposes too, each its own HKDF key: the session token, the session cookie
and `signon`'s data key.

A version lower than one already read in the process is refused:

```
the stored config is version <n>, older than version <m> read before: an older copy put back - refused
```

The save, in one transaction, with one save at a time in the process:

```sql
update public.ytcc_cfg set config = $1, checksum = $2
 where instance = $3
   and ((length($4::bytea) < 8 and length(checksum) < 8) or checksum = $4)
```

`$4` is the checksum `yui` read. No row updated, and a row for the
instance there, is the error `check checksum wrong, if yes, then reload and
fail`; no row at all is an `insert`.

The unit tests that cover the format, by name:
`the_bytes_the_tui_stores_open_in_yui` (the shared test vector),
`a_row_is_bound_to_its_instance_and_its_version_goes_up`,
`the_second_format_is_ytctls_and_refuses_a_change`, `a_cut_row_is_refused`,
`each_purpose_has_its_own_key`,
`a_config_the_tui_saved_keeps_the_tui_fields_through_a_yui_save`,
`a_screened_node_leaves_the_tuis_fields_out` and
`a_config_the_tui_made_gets_a_certificate_an_address_and_a_port`.

## What to look for

- **Two binds.** The instance id in the associated data stops a row copied
  from another instance; the version stops this instance's older row put
  back, once a newer one has been read.
- **The checksum is the lock.** The `where` clause makes the save a
  compare-and-swap on what was read. The second writer is refused and has
  to reload; nothing merges.
- **One file opens it all.** Every key here comes from the one key file.

## What it cannot show

- **A run.** No result of these tests was read; the chapter tags the format
  **shipped**, not tested.
- **The two programs on one row.** That test is `ytctl`'s and manual.
- **A row's content.** Nothing here prints a real row; a row holds every
  node's URL and key.

## Source

`src/ytc/config.rs` (`ytcc2_seal_row`, `ytcc2_open_row`, `ytcc2_aad`,
`ytcc2_seen`, `ytcc2_checksum`, `purpose_key`, the tests named above) and
`src/ytc/db.rs` (the save) - `yui`, MIT, at `f1f521f`; `tests/README.md`
for the table statement.
