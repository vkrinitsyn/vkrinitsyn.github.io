-- scripts/R1_0__view.sql - a repeatable script at the same version, for the
-- other contrast: gated by the history too, and a changed body makes it run
-- again. That is the rollback-like lever the third article grants a
-- repeatable, and the lever a schema file does not have.
create or replace view app.orders_v as select id, total from app.orders;
