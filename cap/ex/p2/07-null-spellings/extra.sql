-- 07-null-spellings - the one value no CSV field can put in the table.
--
-- NOT RUN for the book: no output of this file appears in this directory.
--
-- The load direction maps a CSV field of \\NULL (six characters) down to the
-- text \NULL (five), so no CSV can produce a column holding the six. The
-- extract direction has no rung above \NULL, so it writes those six characters
-- through unchanged - and the next load reads them back down to five.
--
-- One insert, and after it a snapshot-and-reload loses a backslash with no
-- error and nothing in the log. After that one loss the value is stable.
--
-- E'' is used rather than a plain literal so the count is unambiguous
-- whatever standard_conforming_strings is set to: six characters, backslash
-- backslash N U L L.

insert into nul.spellings (t_null, t_notnull, n)
     values (E'\\\\NULL', E'\\\\NULL', 42);

-- Read the lengths, not the rendering: a backslash in psql's output is one
-- character and two look like two, which is exactly the confusion the
-- spellings exist to settle.
select id, t_null, length(t_null) as t_null_len,
       t_notnull, length(t_notnull) as t_notnull_len, n
  from nul.spellings
 order by id;
