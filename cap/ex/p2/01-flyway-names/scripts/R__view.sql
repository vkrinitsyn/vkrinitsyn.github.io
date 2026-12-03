-- No version in the name at all, which parses as 0.0.0 - and 0.0.0 is below
-- every target, so a --target never holds a repeatable script back.
create or replace view app_v as select id from app_t;
