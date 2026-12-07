# 03-a-unit-yui-writes - the systemd unit `yui` writes for itself

**Class: Illustrative** - read from `src/main.rs` at `f1f521f` (`yui`
0.4.1, MIT): the unit's text (`unit_text`), the quoting of each argument
(`unit_arg`) and the file's mode (`write_unit_file`), and the unit tests
beside them. No run of those tests was read, and no unit was written for
this book, so no output is shown.
**Requires:** to see one: a `yui` started without `--uuid`, answering yes
to the last question of its first start, on a host with systemd.

**Chapter:** 5.03, *The web UI, built in*
**Supports:** the section *Running as a service* - the unit's shape, the
arguments carried into `ExecStart`, `--sso` among them, the quoting and the
mode.

## What it shows

The unit, as `unit_text` builds it; the placeholders are this README's:

```ini
[Unit]
Description=YT Cluster Control Utility
After=network.target

[Service]
Type=simple
ExecStart=<path of yui> --uuid <instance id> --key '<key file>' --db '<database URL>' --config '<schema.table>' ['--sso=<whole path of the file>']
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

Each argument is single-quoted, a backslash and a quote inside escaped, and
`%` doubled. The unit tests fix it with these two values among others:

| value | in `ExecStart` |
|---|---|
| `postgresql://u:p%40ss@h/db` | `'postgresql://u:p%%40ss@h/db'` |
| an `--sso` file named `/etc/yui/it's 100%.toml` | `'--sso=/etc/yui/it\'s 100%%.toml'` |

A percent-encoded password is the case the doubling is for: systemd
expands `%x` specifiers even inside quotes, and the code's comment records
that such a password once broke the unit.

The file goes to `/usr/lib/systemd/system/<name>.service`, written mode
`0640`; without the permission, it goes to the working directory and
`yui` prints the commands to move it and enable the service.

## What to look for

- **The URL is in the unit.** `--db` carries the database URL with its
  password, which is why the file is `0640` and not world-readable.
- **`--sso` travels.** A start with `--sso` writes a unit with `--sso`;
  the unit test for it says why - otherwise the service would come up on
  `yui`'s own login.

## What it cannot show

- **A unit `ytctl --ui` writes.** That is `ytctl`'s, described in `yui`'s
  README and not read here.
- **The service running.** Nothing here starts it.

## Source

`src/main.rs` (`unit_text`, `unit_arg`, `create_systemd_service`,
`write_unit_file`, and the tests `the_systemd_unit_file_is_mode_0640` and
`a_unit_arg_is_quoted_with_its_quotes_backslashes_and_specifiers_escaped`)
- `yui`, MIT, at `f1f521f`.
