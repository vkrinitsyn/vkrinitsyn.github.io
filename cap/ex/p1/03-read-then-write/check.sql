-- 03-read-then-write/check.sql - what the row holds now.
select id, balance,
       case when balance < 0 then 'INVARIANT BROKEN - and nothing errored'
            else 'ok' end as verdict
  from account where id = 1;
