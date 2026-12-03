-- 07-clean - the rows the files do not hold: what an operator did on a Friday.
--
-- NOT RUN for the book: no output of this file appears in this directory.
--
-- Three edits, and the clean rule treats each differently:
--
--   rate_card id 9    a row whose key the file does not carry. It is outside
--                     the NOT IN list and it goes, without being named in any
--                     generated statement.
--   rate_card id 2    a row whose key the file DOES carry, with a changed
--                     value. The upsert's DO UPDATE SET puts the file's value
--                     back over it, so the edit is lost rather than deleted.
--   note tag a        the same edit on the table with no primary key. Nothing
--                     can match it by key, the guard compares every column, so
--                     the file's version is inserted BESIDE it and the table
--                     ends with both.

insert into dict.rate_card (id, band, rate, note)
     values (9, 'friday', 99, 'added by hand, not in the file');

update dict.rate_card set rate = 999 where id = 2;

update dict.note set body = 'edited by hand' where tag = 'a';

select 'rate_card' as t, id::text as k, band || '/' || rate as v
  from dict.rate_card
 union all
select 'note', tag, body from dict.note
 order by 1, 2;
