-- Flyway's meaning of the letter: an SQL snapshot. The S filter here accepts a
-- .yaml name only, so this file matches no filter and is not loaded - not
-- refused, not run, not recorded. It is in this directory to be passed over.
create table if not exists app_snapshot (id int);
