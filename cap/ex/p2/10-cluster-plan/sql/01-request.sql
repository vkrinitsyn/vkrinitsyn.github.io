-- 10-cluster-plan, step 1: ask every node what a roll to one version of one
-- commit would do.
--
-- Two ways in, and they are not equivalent.
--
-- Run on ONE node, and remember which: the texts stay on the node the row was
-- written on, local as the history is. A CI therefore names one node's host,
-- never the cluster's DNS alias, and polls the row it wrote there.

-- -------------------------------------------------------------------------
-- (a) as an operator, by hand: a row in the history table.
-- -------------------------------------------------------------------------
-- source_type 'Y', source 'check', the version a roll would go to, and the
-- kind in msg. The row has no target and is never applied.
insert into public.sge_history (source, source_type, version, msg)
values ('check', 'Y', '1.4', 'yt:plan')
returning id;

-- The same with a commit named, so that the plan and the roll that follows it
-- read the same scripts even if the branch moves between them. script_tag
-- carries a WHOLE commit hash: a branch name is refused as "not a whole
-- commit", and a commit against a folder source as "not git".
insert into public.sge_history (source, source_type, version, msg, script_tag)
values ('ci', 'Y', '1.4', 'yt:plan', '3fa9c1e...the whole hash...')
returning id;

-- -------------------------------------------------------------------------
-- (b) as a CI, through the function: the only way a CI's role has.
-- -------------------------------------------------------------------------
-- yt_sge_request(kind, version, script_tag, source) lives in the history's
-- schema, adds an operator's row and returns its id. kind is one of
-- 'yt:roll', 'yt:plan', 'yt:snapshot', 'yt:dump'; the commit is kept lower
-- case and trimmed; the source 'halt' is ytserv's own and is refused.
--
-- The role named by the C configuration row sge_role is granted, on every
-- node and on a node that joins later, execute on this function and on
-- yt_sge_rows(), and SELECT on the check table and its groups - and NOTHING
-- on the history table itself, because sge redeploys that table before each
-- run and would fail on a grant its definition does not carry.
select public.yt_sge_request('yt:plan', '1.4', '3fa9c1e...the whole hash...');

-- A plan given no commit records the one it resolved - the branch's head at
-- that moment, and not a promise.
select public.yt_sge_request('yt:plan', '1.4');

-- What a CI's role is refused, each with its reason on the row or at the
-- statement. Run these as that role to see them:
--
--   set role <the role sge_role names>;
--
-- select public.yt_sge_request('yt:done', '1');   -- not a row a CI may add
-- select public.yt_sge_request('yt:roll', '');    -- no version
-- insert into public.sge_history (source, source_type, version, msg)
--   values ('x', 'Y', '1', 'yt:roll');            -- permission denied
-- update public.sge_history set msg = 'yt:done' where msg like 'yt:%';
-- select count(*) from public.sge_history;        -- permission denied
-- delete from public.sge_history_check;           -- permission denied
