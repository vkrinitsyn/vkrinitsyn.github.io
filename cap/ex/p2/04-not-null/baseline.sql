-- 04-not-null: the two statements the CI test runs, verbatim.
--
-- schema_guard/tests/plan.rs, test each_table_comes_with_its_changes, line 1 of
-- its body:
--
--     c.batch_execute("CREATE TABLE public.t (id int primary key,
--         name varchar(10) not null);\nCREATE TABLE public.same
--         (id int primary key);").await.unwrap();
--
-- (one line there, folded here to fit the page)
--
-- Both tables are here because both matter: `t` is the one with something to
-- lose, `same` is the control the test uses to show that a table declared as it
-- already is produces no changes at all. The test asserts seen[2] is
-- (Some("public.same"), None, 5) - None where `t` has a Changes record.
--
-- The declarations beside this file are NOT the test's. The test widens the
-- column and moves the primary key in the same declaration, which needs
-- with_index_drop on; the pair here isolates nullability so that the defaults
-- are in force and nothing else is happening.

CREATE TABLE public.t (id int primary key, name varchar(10) not null);
CREATE TABLE public.same (id int primary key);

-- a row, so that what DROP NOT NULL permits is visible afterwards: with the
-- constraint gone, `update public.t set name = null where id = 1` succeeds.
INSERT INTO public.t (id, name) VALUES (1, 'a') ON CONFLICT DO NOTHING;
