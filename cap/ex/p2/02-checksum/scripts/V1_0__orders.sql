-- 02-checksum: the first body of the V script.
-- Copied over scripts/V1_0__orders.sql by decision.sh. It leaves a row
-- saying it ran, so which bodies were applied can be read off the table
-- rather than inferred from the log.
insert into cs_demo.marker (who) values ('V body 1');
