-- 06-lost-update/setup.sql - one counter at 100.
\set ON_ERROR_STOP on
create table if not exists counter (id int primary key, n bigint not null);
insert into counter (id, n) values (1, 100)
    on conflict (id) do update set n = 100;
select id, n, 'expected after two deductions of 70: one refusal, n = 30' as note
  from counter where id = 1;
