-- No PROJ- anywhere in this file's comments, on purpose: it is what the
-- `No ticket` group is for. With --jira_prefix the group comes last, after
-- every named ticket; without --jira_prefix there are no groups at all and
-- this script's line sits among the others under its table.
UPDATE page.customers SET name = upper(name) WHERE name IS NOT NULL;
