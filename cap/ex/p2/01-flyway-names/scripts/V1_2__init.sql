-- Flyway spells 1.2 with an underscore, and so does this: version 1.2.0.
-- Versioned, immutable, apply-once.
create table if not exists app_t (id int primary key);
