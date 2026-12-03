-- PROJ-12
-- Two jobs. First, everything here belongs to no table, so the whole of it
-- lands in the `other` bucket: a schema, a function, a lone sequence, a type.
-- Second, its ticket is PROJ-12, which must be ordered AFTER PROJ-2 on the
-- page and not before it: ticket_key() parses the number and sorts on
-- (prefix, number), so a string sort would get this wrong (shipped,
-- sge/src/dbm_digest.rs, ticket_key; tested, the_collector_keeps_what_it_is_handed
-- asserts ticket_key("plain") == ("plain", 0)).
CREATE SCHEMA IF NOT EXISTS page_aux;

CREATE SEQUENCE IF NOT EXISTS page_aux.ticket_no;

CREATE OR REPLACE FUNCTION page_aux.touch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RETURN NEW; END $$;

DROP TYPE IF EXISTS page_aux.gone_type;

-- And one statement that cannot be read at all, for the unread count: psql's
-- own backslash commands are not SQL.
\echo the plan counts this rather than reading it
