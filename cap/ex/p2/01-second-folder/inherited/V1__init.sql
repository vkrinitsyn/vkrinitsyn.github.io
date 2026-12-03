-- The inherited folder: what the other tool created and has already applied.
-- sge never reads this directory - source_dir points at ../new - and nothing
-- here is in sge history, so nothing here can be run twice by it.
create table users (id serial primary key);
