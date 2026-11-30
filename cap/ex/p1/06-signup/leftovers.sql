-- 06-signup/leftovers.sql - what is left, and whether it can be recovered.
select 'account'     as tbl, count(*) from account
union all select 'profile',     count(*) from profile
union all select 'settings',    count(*) from settings
union all select 'audit_entry', count(*) from audit_entry
union all select 'welcome_job', count(*) from welcome_job
order by 1;

select case
         when (select count(*) from account) = 0
           then 'RECOVERABLE: the database holds nothing. A retry behaves like'
                ' a first attempt.'
         when (select count(*) from welcome_job) = 0
           then 'STUCK: the account exists, so the e-mail is taken and a retry'
                ' is refused - and nothing will ever send the verification,'
                ' so the account cannot be used either. A human has to fix it.'
         else 'complete'
       end as verdict;
