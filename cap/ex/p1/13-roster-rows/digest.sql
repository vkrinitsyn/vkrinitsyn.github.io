-- 13-roster-rows/digest.sql - one line, for comparing nodes.
--
-- Illustrative: needs a cluster. Split out of roster.sql so walk.sh can put
-- one line per node side by side without the rest of the output.

select current_setting('yt.node', true) || '  rows=' || count(*)
       || '  majority<=' || (count(*) / 2 + 1)
       || '  ' || md5(string_agg(x.name || '=' || split_part(x.value, ';', 1),
                                 ',' order by x.name))
  from json_to_recordset(yt_info('N'))
       as x(name text, module text, value text);
