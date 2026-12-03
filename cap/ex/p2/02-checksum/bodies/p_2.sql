-- 02-checksum: the second body of the P script.
-- A P takes the same column of the decision table as a V: changed with the
-- check on it fails the migration, changed with the check off it is passed
-- over. It runs BEFORE the schema file, so its refusal stops the run
-- earlier than a V's does.
-- A P file runs BEFORE the schema file, so the schema it wants may not be
-- there yet on a first run. Hence the first statement.
create schema if not exists cs_demo;

create or replace function cs_demo.p_body() returns varchar as $$
begin
    return 'P body 2';
end;
$$ language plpgsql;
