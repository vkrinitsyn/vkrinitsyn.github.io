-- 10-cluster-plan, step 5: roll the commit that was planned, and the refusals
-- that make a CI's wait finite.
--
-- Run on the SAME node the plan was written on, naming the SAME commit. That
-- is the whole of the tie between a plan and the roll that follows it: there
-- is no plan id on the roll's row, and nothing is tracked in between. A
-- database changed after the plan is rolled as any roll is, and halts at the
-- first failure.

-- -------------------------------------------------------------------------
-- the roll
-- -------------------------------------------------------------------------
select public.yt_sge_request('yt:roll', '1.4', '3fa9c1e...the whole hash...');

-- Poll it as step 2 polls a plan. It ends yt:done, or yt:failed with a reason.
-- A roll has no deadline of its own: a migration can take hours, so the only
-- limit is the CI job's own timeout.

-- -------------------------------------------------------------------------
-- every refusal has its reason on the row, so a CI never waits for nothing
-- and a row is never marked done for what did not run.
-- -------------------------------------------------------------------------
--
--   a version done on every node AT the commit named, or with no commit:
--       marked yt:done - the one case where a request succeeds by doing nothing
--   a version done on every node at ANOTHER commit:
--       yt:failed ... done on every node at <commit>   - name a later version
--   another commit of a version some node runs or ran:
--       yt:failed ... in progress                       - on another node
--       yt:failed ... is done at <commit>               - on the origin, when
--                                                         the roll ends
--   a new row of a version halted:
--       yt:failed ... is halted   - retry or abandon the halt first; the
--                                   waiting row is neither halted with the
--                                   roll nor finished with it
--   a kind outside the four:            refused at the statement
--   no version:                         refused at the statement
--   a commit git cannot fetch:          refused on the origin, before any node
--   a version sge cannot read:          refused on the origin, before any node
--   a branch name as the commit:        "not a whole commit"
--   a commit with a folder source:      "not git"
--
-- Rows waiting their turn go oldest first, and a row that waits keeps none
-- behind it from theirs.

-- -------------------------------------------------------------------------
-- what each node says about the version, afterwards
-- -------------------------------------------------------------------------
select target, source, version, msg, script_tag, executed_on
  from public.sge_history
 where version = '1.4'
 order by id;

-- Every node's row should carry the same commit in script_tag. If one carries
-- another, the plan and the roll did not read the same scripts, which is the
-- one thing naming the commit twice exists to prevent.

-- And what the worker says it is doing, from any node:
select yt_info('E');
