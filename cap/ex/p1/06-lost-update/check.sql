-- 06-lost-update/check.sql - the counter, and the verdict.
--
-- 100, two sessions, each deducting 70. The three outcomes mean different
-- things, and only one of them is correct.
select n,
       case n
         when 30  then 'n = 30. If BOTH sessions reported success, one'
                       ' deduction is LOST - acknowledged and gone, with no'
                       ' error anywhere. If one reported 40001 or refused,'
                       ' this is the correct outcome.'
         when -40 then 'n = -40. Both deductions applied: nothing was lost,'
                       ' and the invariant is broken instead. The lock fixes'
                       ' the lost update; only a check fixes this.'
         when 100 then 'n = 100. Neither applied.'
         else 'n = ' || n || ', unexpected'
       end as verdict
  from counter where id = 1;
