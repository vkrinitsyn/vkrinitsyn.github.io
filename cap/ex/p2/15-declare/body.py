# 15-declare: the body whose schema dependency is a string inside a row.
#
# This is the shape rppd's own documented sample has: the SQL is assembled
# as a Python string at call time and handed to cur.execute. So the columns
# this function depends on - `ref_code` and `settled_at` below - are named
# inside a string, inside the `code` column, inside a row of a table.
#
# Nothing in the deploy path records that dependency:
#   - sge_history keeps the checksum of the SCRIPT FILE that ran, not of a
#     function's body;
#   - a YAML snapshot covers tables and columns, their defaults, keys and
#     owners, and no functions or view queries at all;
#   - pg_dump --schema-only does see catalog functions, and does not see a
#     Python body held in a table row, because that is data.
#
# Which is why the row beside it carries min_schema_version,
# schema_git_tag and required_version by hand - and why nothing checks
# them: see README.md.
#
# The three lines below are a comment. rppd does not read them, no tool
# reads them, and they are here because a person will.
#
#   rppd-requires-schema-version: 1.4
#   rppd-requires-schema-tag:     v1.4-r7
#   rppd-requires:                B

MARK = "15-declare"


def test(level: int = 0) -> int:
    """The shape of the body, run on a deploy and never on an event.

    It selects exactly the columns the body selects, so a database that
    does not have them fails this and writes nothing: what a test leaves
    open in DB is rolled back. It still refuses nothing - rppd stamps
    test_timestamp whatever this returns - so the deploy has to read the
    log row. ex/p2/15-test-level/ is that half worked on its own.
    """
    cur = DB.cursor()
    cur.execute(
        "select ref_code, settled_at from {} where false".format(TABLE))
    cur.fetchall()
    print(MARK, "level", level, "columns present on", TABLE)
    return 0


# the body: the dependency is in the format string, not in any column list
cur = DB.cursor()
sql = "select ref_code, settled_at from {} where id = %s".format(TABLE)
cur.execute(sql, (PK,))
row = cur.fetchall()
if row:
    cur.execute("insert into dec_sink (data) values (%s)",
                ("{} saw {}".format(MARK, row[0][0]),))
    DB.commit()
