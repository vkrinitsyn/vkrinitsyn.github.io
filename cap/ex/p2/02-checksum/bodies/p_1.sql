-- 02-checksum: the first body of the P script.
-- Copied over scripts/P1_0__prepare.sql by decision.sh.
-- A P file runs BEFORE the schema file, so the schema it wants may not be
-- there yet on a first run. Hence the first statement.
create schema if not exists cs_demo;

create or replace function cs_demo.p_body() returns varchar as $$
begin
    return 'P body 1';
end;
$$ language plpgsql;
