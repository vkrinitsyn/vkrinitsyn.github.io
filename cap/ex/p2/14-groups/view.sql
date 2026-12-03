-- The groups view, exactly as ytserv creates it.
--
-- Quoted from ytserv/src/state/sge_worker.rs, `check_view_sql`, with {schema}
-- and {table} filled in for the default history table. ytserv creates it with
-- CREATE OR REPLACE on every pass, and drops and recreates it when its columns
-- cannot be replaced in place. It is NOT run from this file: ytserv owns it,
-- and a hand-made copy that drifted from the product's would be worse than
-- none. The file is here to be read.

CREATE OR REPLACE VIEW public.sge_history_check_groups AS
SELECT history_id, kind, md5, count(*) AS count, array_agg(node ORDER BY node) AS nodes,
	bool_or(state LIKE 'same%') AS reference, max(body) AS body, count(DISTINCT body) AS texts
FROM public.sge_history_check WHERE md5 IS NOT NULL GROUP BY history_id, kind, md5;

-- Five things to read out of those three lines:
--
-- 1. the group key is `md5`, not `body`. Two nodes whose texts differ but whose
--    md5 matches land in ONE group - which is how a plan's excluded row counts
--    get folded away.
-- 2. `texts` is `count(DISTINCT body)`: how many texts that one group holds. It
--    is 1 for a snapshot or a dump and can be the node count for a plan.
-- 3. `body` is `max(body)`, so where `texts` > 1 the body shown is ONE of them,
--    picked by text order. The per-node texts are in the check table.
-- 4. `reference` is `bool_or(state LIKE 'same%')`. The view does not count: it
--    reads the state the worker already wrote, and the worker wrote `same` for
--    the nodes holding the reference md5.
-- 5. `WHERE md5 IS NOT NULL` drops every row that has no text - `no answer`,
--    `failed: ...` and `refused`. Those nodes are in the check table and in no
--    group at all.
