#!/usr/bin/env python3
# 06-comment-cut - the two functions every SQL-bearing field passes through.
#
# A port of three functions of the crate, and of nothing else:
#
#   schema_guard/src/utils.rs  as_esc / comment_start / dollar_tag
#   schema_guard/src/utils.rs  safe_sql_name
#
# It has no database, no YAML parser and no part of the product in it.
#
#   python3 cut.py              # needs nothing, takes no arguments
#
# PART 1 is the port's own fidelity check: the pairs two named unit tests of
# the crate assert, re-run through the port. Those pairs are the authority
# here - `cargo test` runs both tests in CI under each of its feature sets -
# and if any line of part 1 says BAD, the port is wrong and nothing below
# it is worth reading.
#
# PARTS 2 to 5 are what no test covers, and they are evidence about an
# argument rather than about the crate's code.

# -------------------------------------------------------------- the port
# comment_start works on BYTES, as the Rust does. The quoting it honours is
# PostgreSQL's three forms: '...', "..." and $tag$...$tag$, the empty tag $$
# included.


def dollar_tag(b):
    """utils.rs dollar_tag: the length of a dollar-quote tag at b[0], if any"""
    close = b.find(b"$", 1)
    if close < 0:
        return None
    name = b[1:close]
    ok = all(chr(c).isalnum() and chr(c).isascii() or c == 0x5F for c in name) \
        and not (len(name) > 0 and chr(name[0]).isdigit())
    return close + 1 if ok else None


def comment_start(val):
    """utils.rs comment_start: the first `--` outside every quoted text"""
    b = val.encode("utf-8")
    i = 0
    while i < len(b):
        c = b[i]
        if c in (0x27, 0x22):          # ' and "
            i += 1
            while i < len(b) and b[i] != c:
                i += 1
        elif c == 0x24:                # $
            n = dollar_tag(b[i:])
            if n is not None:
                tag = b[i:i + n]
                end = b[i + n:].find(tag)
                if end < 0:
                    # never closed: all of the rest is its text
                    return None
                i += n + end + n - 1
        elif c == 0x2D and i + 1 < len(b) and b[i + 1] == 0x2D:
            return i
        i += 1
    return None


def as_esc(val):
    """utils.rs as_esc: a value as SQL text, the author's comment cut off"""
    i = comment_start(val)
    if i is None:
        return val
    return val.encode("utf-8")[0:i].decode("utf-8").strip()


def safe_sql_name(name):
    """utils.rs safe_sql_name: truncated at the first separator, not refused.

    NOTE the crate takes a CHARACTER position and then slices by BYTE; this
    model slices by character throughout, so the two agree on ASCII and may
    not on anything else. See the README."""
    for i, c in enumerate(name):
        if c in (" ", ".", ";", "\n", "\t"):
            return name[0:i]
    return name


# --------------------------------------------------- the asserted pairs
# Copied from schema_guard/src/utils.rs, the test
# `a_double_dash_inside_a_quoted_text_is_kept`, in its order. Its doc comment
# reads: "[2.3.1] a `--` starts the author's comment only outside a quoted
# text".
ESC_CASES = [
    ("now() -- when it was made", "now()", ""),
    ("-- all of it", "", "a value that BEGINS with -- is nothing at all"),
    ("plain", "plain", ""),
    ("", "", ""),
    ("a - b", "a - b", "one dash is no comment"),
    ("'a--b'::text", "'a--b'::text", ""),
    ("'a--b'::text -- the default", "'a--b'::text", ""),
    ("'it''s -- fine' -- cut here", "'it''s -- fine'",
     "a doubled quote stays inside"),
    ('"odd--name" -- c', '"odd--name"', ""),
    ("$$ a -- b $$ -- c", "$$ a -- b $$", ""),
    ("$fn$ x -- y $fn$::text -- c", "$fn$ x -- y $fn$::text", ""),
    ("price > $1 -- a parameter, no quote", "price > $1", ""),
    ("'never closed -- so it is its text",
     "'never closed -- so it is its text", ""),
    ("$$never closed -- text", "$$never closed -- text", ""),
    ("\u0442\u0435\u0441\u0442 '--' -- \u0434\u0430",
     "\u0442\u0435\u0441\u0442 '--'", "not cut inside a character"),
]

# Copied from schema_guard/src/utils.rs, the test `safe_test`, in its order.
NAME_CASES = [
    ("a;", "a"),
    ("a", "a"),
    ("a ", "a"),
    ("", ""),
    ("a. ", "a"),
    ("a\n ", "a"),
    ("a\t ", "a"),
]


def shown(s):
    """ascii() and not repr(): this tree is English only and its output is
    plain ASCII, so the one Cyrillic case of the test comes out escaped."""
    return ascii(s)


def part(n, title):
    print()
    print("=" * 70)
    print("PART %d - %s" % (n, title))
    print("=" * 70)
    print()


bad = 0

part(1, "the pairs the two CI tests assert, through the port")

print("  as_esc - 15 cases from a_double_dash_inside_a_quoted_text_is_kept")
print()
for src, want, note in ESC_CASES:
    got = as_esc(src)
    mark = "ok" if got == want else "BAD"
    if got != want:
        bad += 1
    print("   %-4s %-36s -> %s" % (mark, shown(src), shown(got)))
    if note:
        print("        %s" % note)
print()
print("  safe_sql_name - 7 cases from safe_test")
print()
for src, want in NAME_CASES:
    got = safe_sql_name(src)
    mark = "ok" if got == want else "BAD"
    if got != want:
        bad += 1
    print("   %-4s %-36s -> %s" % (mark, shown(src), shown(got)))
print()
print("  %d of %d cases agree with what CI asserts."
      % (len(ESC_CASES) + len(NAME_CASES) - bad, len(ESC_CASES) + len(NAME_CASES)))

part(2, "the documentation's own declaration, read through as_esc")

# The values of the YAML block printed in schema_guard/README.md, under
# "Merging YAML defined schema and data into PostgreSQL database", in the
# order the file has them. Every one of these is a placeholder - and the shape
# they teach is the shape that vanishes.
DOC = [
    ("table", "constraint", "-- some SQL as table constraint"),
    ("table", "sql", "-- some SQL suffix on table create"),
    ("column id", "foreignKey.references", "--fk_table"),
    ("column id", "foreignKey.sql",
     "-- some SQL suffix on new FK create, like- on delete no action on update no action"),
    ("column id", "sql", "-- some SQL suffix on new column create"),
]
print("  %-10s %-22s %s" % ("on", "field", "what the parse keeps"))
print("  " + "-" * 66)
for where, field, val in DOC:
    print("  %-10s %-22s %s" % (where, field, shown(as_esc(val))))
print()
print("  Five values, five empty strings. Four of them are of the form")
print("  `-- some SQL suffix on ...` and the chapter counts those four; the")
print("  fifth, `references: --fk_table`, is a different shape with a")
print("  sharper consequence than a missing suffix:")
print()
print("    references is read with as_esc and nothing else, and")
print("    `if references.len() == 0 { (None, false) }` follows it")
print("    (schema_guard/src/column.rs, Column::new). So the empty string")
print("    does not make a foreign key to nowhere - it makes NO FOREIGN KEY")
print("    AT ALL, and clears fk_set with it, which is one of the three")
print("    things that decide whether the column gets a constraint object.")
print()
print("  They are placeholders, and a reader is meant to replace them. The")
print("  trouble is what they teach: a value whose first two characters are")
print("  `--` is not a commented-out example of a suffix, it is the absence")
print("  of one, silently.")

part(3, "the one SQL-bearing field that is exempt, and the one that is not")

print("  description  as_str      - whole, `--` and all: it goes into the")
print("               (no as_esc)   COMMENT as one literal, so a `--` in it")
print("                             is text and not the start of a comment")
print("                             (schema_guard/src/column.rs, with its")
print("                             [2.3.1] note; table.rs the same)")
print()
print("  defaultValue as_esc      - cut like any other SQL")
print()
for val in ["'a--b'", "-- to be decided", "now() -- on insert"]:
    print("    defaultValue: %-22s -> %s" % (shown(val), shown(as_esc(val))))
    print("    description:  %-22s -> %s (unchanged)" % (shown(val), shown(val)))
print()
print("  Since 2.3.1 the quoting is honoured, so a default of 'a--b' is the")
print("  whole string where before 2.3.1 it was 'a - a statement that does")
print("  not parse. That is the fix the first test above pins.")

part(4, "an identifier is truncated rather than refused")

print("  The separators are space, dot, semicolon, newline and tab, and the")
print("  name is cut at the first one of them. Nothing warns.")
print()
print("  %-24s %-14s %s" % ("written", "the object", "and so"))
print("  " + "-" * 66)
for written, note in [
    ("order id", "the column `order`, and `id` is gone"),
    ("a;b", "the column `a`"),
    ("public.orders", "the column `public`"),
    (" leading", "the empty string"),
    (";", "the empty string"),
    ("ok_name", "itself - nothing here is wrong"),
]:
    print("  %-24s %-14s %s" % (shown(written), shown(safe_sql_name(written)), note))
print()
print("  The statement that comes out is VALID SQL for the wrong object,")
print("  which is the worst of the three possible outcomes: not a refusal,")
print("  not a syntax error from PostgreSQL, but a different column.")
print()
print("  Which names go through it: a column's, a trigger's, every grantee")
print("  of a grant block, labelAdmin and a versionColumn. Which do NOT:")
print("  type, defaultValue, sql, constraint and a trigger's proc - those")
print("  are passed through as_esc and then written verbatim.")

part(5, "the two functions on one declaration")

print("  A column declared")
print()
print("      - column:")
print("          name: order id")
print("          type: integer")
print("          sql: -- not null for now")
print()
print("  is the column %s with no suffix at all." % shown(safe_sql_name("order id")))
print("  Both halves are silent, and between them the file says one thing")
print("  and the database gets another. This is why the crate's own guidance")
print("  reads as it does: a schema file is code, to be reviewed as code,")
print("  and never built from user input.")

# ----------------------------------------------------------------- the gate
for src, want, _ in ESC_CASES:
    assert as_esc(src) == want, src
for src, want in NAME_CASES:
    assert safe_sql_name(src) == want, src
assert all(as_esc(v) == "" for _, _, v in DOC), "every placeholder is empty"
assert as_esc("'a--b'::text") == "'a--b'::text"
assert safe_sql_name("order id") == "order"
assert safe_sql_name("a;b") == "a"
assert safe_sql_name(";") == ""
assert bad == 0
print()
print("all assertions passed")
