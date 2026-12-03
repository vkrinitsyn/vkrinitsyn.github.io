# 15-test-level: a test(level) that asks for the column the body will read.
#
# Deployed with test_level set and test_timestamp NULL, rppd runs this
# file's DEFINITIONS only - the import, the two constants, the def - never
# the body at the bottom, then test(level), on the master. 0 returned is
# passed; any other value is failed, with RPPD-E149 and the value in the
# log row. What this leaves open in DB is rolled back.
#
# And then nothing happens. rppd writes test_timestamp after updating the
# log row with no reference to the outcome, the function stays loaded, and
# the next event runs the body - against the same database that just
# failed the test. That non-event is what this directory is for.
#
# Two rules from rppd's README that shape the file:
#   - a constant is read with ast.literal_eval, so plain literals
#     assigned to plain names are available to test(); a computed value is
#     not;
#   - an import under a top-level `if` or `try` is NOT made on a check.
#     The import below is therefore plain and at the top.

import os

# the columns the body selects. A literal tuple, so test() can see it.
WANTED = ("ref_code", "settled_at")
MARK = "15-test-level"


def test(level: int = 0) -> int:
    """Select exactly what the body selects, and report what is missing.

    Returns 0 when every wanted column is there, otherwise the number of
    columns that are not - so the failure code in the log row says how
    far behind this database is. A code, not an exception, because a
    number is easier to read in rppd_function_log.error_msg than a
    traceback; the raising form is at the bottom of this docstring.

        cur.execute("select ref_code, settled_at from {} limit 0"
                    .format(TABLE))

    That one line is the chapter's version: on a database without the
    columns it raises, and the failure is the exception's text and
    traceback. Either way nothing is written: a test is handed DB and no
    event, and what it leaves open in DB is rolled back.
    """
    cur = DB.cursor()
    schema, _, table = TABLE.rpartition(".")
    missing = []
    for col in WANTED:
        cur.execute(
            "select count(*) from information_schema.columns"
            " where table_schema = %s and table_name = %s"
            " and column_name = %s",
            (schema or "public", table, col))
        if cur.fetchone()[0] == 0:
            missing.append(col)

    print(MARK, "level", level, "runtime", os.environ.get("RPPD_RUNTIME", "?"))
    print(MARK, "table", TABLE, "missing", ",".join(missing) or "nothing")

    if level >= 2 and not missing:
        # at the higher level, select them for real: a column that exists
        # with the wrong type fails here and not above
        cur.execute("select {} from {} limit 0"
                    .format(", ".join(WANTED), TABLE))
        cur.fetchall()

    # a write the test must not keep, to show the rollback
    cur.execute("insert into tl_sink (data) values (%s)",
                ("{} test wrote".format(MARK),))
    return len(missing)


# ---- the body: never run on a check, run on every event ------------------
# This is the half the test is a proxy for. On a database without the
# columns it fails at the next commit to the table, and the test that
# said so has already been stamped and forgotten.
cur = DB.cursor()
cur.execute("select {} from {} where id = %s"
            .format(", ".join(WANTED), TABLE), (PK,))
row = cur.fetchall()
cur.execute("insert into tl_sink (data) values (%s)",
            ("{} body ran: {}".format(MARK, row and row[0][0]),))
DB.commit()
