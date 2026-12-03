-- A versioned script: immutable, apply-once. Edit it after it has run and the
-- next migrate either refuses the run (checksum=true) or passes it over without
-- a word (the default). Clearing its history row's checksum changes neither.
create table if not exists app_t (id int primary key);
