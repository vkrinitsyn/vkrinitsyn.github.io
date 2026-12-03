-- A repeatable script: mutable, re-run whenever its checksum moves. This is the
-- type the clear-the-checksum practice is for - a function's body, edited in
-- place, with no new version number.
create or replace function app_answer() returns int
    language sql
as $$ select 1 $$;
