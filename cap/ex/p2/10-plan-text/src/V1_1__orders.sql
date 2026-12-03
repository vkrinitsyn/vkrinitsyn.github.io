-- PROJ-2
-- The imperative half. Not one line of this file reaches the dry run's SQL
-- file: a V script is not read at all for it. The file gets the include line
--
--     \i [<source_dir>]V1_1__orders.sql
--
-- and nothing else (shipped, sge/src/dbm_log.rs, dry_write; tested, the exact
-- text asserted by a_dry_run_deploy_writes_the_script_it_would_run).
--
-- The Markdown digest is the other matter. dry_write calls
-- dbm_digest::script() before it writes the include line, so sqlparser reads
-- this file for the plan page even though its SQL never lands in the SQL file.
-- The two artifacts of one plan disagree on purpose, and the chapter's second
-- section is that disagreement.
--
-- Everything below is therefore deliberately visible in the page and invisible
-- in the file.
ALTER TABLE plan.orders ADD COLUMN note text;

UPDATE plan.orders SET total = 0 WHERE total IS NULL;

INSERT INTO plan.customers (id, name) VALUES (4, 'Umbrella'), (5, 'Soylent')
  ON CONFLICT (id) DO NOTHING;

-- A shape the digest counts rather than reads: it reports as one of
-- "statements not read: N" (shipped, sge/src/dbm_digest.rs, statements/chunk).
COPY plan.customers (id, name) FROM stdin;
6	Tyrell
\.
