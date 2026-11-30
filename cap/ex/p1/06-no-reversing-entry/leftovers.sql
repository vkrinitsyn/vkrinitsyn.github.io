-- 06-no-reversing-entry/leftovers.sql - what survived the rollback.
select 'order'        as thing, count(*) from "order"
union all select 'outbox row',  count(*) from outbox
union all select 'sent mail',   count(*) from sent_mail
order by 1;

select case
         when (select count(*) from "order") = 0
          and (select count(*) from sent_mail) > 0
           then 'THE WORST STATE: no order, and a customer who has been told'
                ' there is one. Nothing in the database can undo that mail;'
                ' an apology is a new fact, not an undo.'
         when (select count(*) from "order") = 0
           then 'clean: nothing happened, and nothing was claimed to have'
                ' happened.'
         else 'the order stands'
       end as verdict;
