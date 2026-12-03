-- 06-comment-cut - the two objects S1_0__cut.yaml names and cannot declare.
--
-- A P file runs before the schema files of its version, which is the whole
-- reason P exists. Both of these exist to make one of the quoting cases a
-- real statement rather than a fragment:
--
--   "odd--name"()   a function whose NAME holds a -- , so that a default of
--                   "odd--name"() is the double-quoted form of the cut's
--                   three quoting rules against a real object
--   set_cut_at()    the trigger procedure S1_0__cut.yaml's trigger names
--
-- A P file always runs inside psql's --single-transaction: the opt-out is a V
-- file's only (ex/p2/06-single-transaction/).

CREATE OR REPLACE FUNCTION "odd--name"() RETURNS text AS $$
    SELECT 'from a function whose name holds a double dash'::text;
$$ LANGUAGE sql IMMUTABLE;

CREATE OR REPLACE FUNCTION set_cut_at() RETURNS trigger AS $$
BEGIN
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
