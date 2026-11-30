-- 04-ambiguous-error/resubmit.sql - the user presses the button again.
--
-- Illustrative. The client cannot know whether its write applied, so it does
-- the only thing it can: it tries again. Whether that is safe is decided
-- entirely by the schema, not by the client.
set application_name = 'ambiguous-payer-retry';

-- Not wrapped in ON_ERROR_STOP: in round 2 the refusal IS the result.
begin;
insert into payment (intent, amount) values ('intent-0001', 4999);
commit;

select 'resubmitted' as state;
