-- 04-ambiguous-error/count.sql - how many payments exist for one intent.
select intent,
       count(*) as payments,
       sum(amount) as charged,
       case when count(*) > 1
            then 'DOUBLE CHARGE - and every statement succeeded'
            else 'charged once' end as verdict
  from payment
 group by intent;
