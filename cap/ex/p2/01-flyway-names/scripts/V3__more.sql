-- One number only, so the minor and patch are zero: version 3.0.0.
alter table app_t add column if not exists note varchar(80);
