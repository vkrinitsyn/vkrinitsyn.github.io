-- 02-checksum: the second body of the R script.
-- The same comparison that refuses a changed V falls through for an R, so
-- this runs: the view's `body` column is how to tell which body is in the
-- database now.
create or replace view cs_demo.vw_marker as
select id, who, 'R body 2' as body from cs_demo.marker;
