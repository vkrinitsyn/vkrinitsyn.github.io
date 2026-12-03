-- 02-checksum: the first body of the R script.
-- Copied over scripts/R1_0__view.sql by decision.sh.
create or replace view cs_demo.vw_marker as
select id, who, 'R body 1' as body from cs_demo.marker;
