-- 02-checksum: the second body of the V script.
-- Under the default --checksum this is a refused migration. Under
-- --checksum=no it is silence: the script is passed over, this row is never
-- inserted, and the run reports success.
insert into cs_demo.marker (who) values ('V body 2');
