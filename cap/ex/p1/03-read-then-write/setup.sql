-- 03-read-then-write/setup.sql - one row, holding 100.
-- Illustrative: plain PostgreSQL, no cluster. Run before each form.
\set ON_ERROR_STOP on

create table if not exists account (
    id      int primary key,
    balance bigint not null
);

-- Deliberately WITHOUT a check constraint. The point of form A is that the
-- application's own check passes twice; adding a database constraint here would
-- hide the lesson behind an error message. Chapter 07 is where the constraint
-- comes back, and says why it belongs in the schema.
insert into account (id, balance) values (1, 100)
    on conflict (id) do update set balance = 100;

select id, balance from account where id = 1;
