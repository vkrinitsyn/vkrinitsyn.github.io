-- Reading a halt. Every statement is from yt-cluster/sge_worker.md sections 7
-- and 8, and each is run on ONE node: the point of this file is that you run
-- it on every node in turn and the answers are not the same.
--
-- The halt is written in three places, and the duplication is the design:
--
--   the failed node's own row    yt:failed <reason>
--   the operator's request row   yt:failed halted <node>: <reason>
--   a row on EVERY OTHER NODE    yt:failed halted <node>: <reason>
--
-- Two reasons, both shipped (section 5): nothing moves on if the failed node
-- then goes down and takes its own evidence with it, and a roll of another
-- version is refused by any node holding the halt.

-- 1. anything blocking the next migration, on this node. Run it everywhere.
--    On the failed node this returns its own row with the reason; on every
--    other node it returns the halted row with no target.
select target, msg from public.sge_history where msg like 'yt:failed%';

-- 2. this node's own row for the version. On a node the roll never reached -
--    the leader, in a serial roll that halted - this returns NOTHING, and
--    that empty result is the serial roll's whole value as a query.
--    Tested: W4b asserts it is empty for the leader at version 2.0, and W4f
--    asserts it is still empty after the failed node has been stopped.
select msg, executed_on
  from public.sge_history
 where target = (select value from json_to_recordset(yt_info('E'))
                   as x(name text, module text, value text)
                  where name = 'self')
   and version = '2.0'
 order by id desc limit 1;

-- 3. the operator's request row. W4e asserts it begins `yt:failed halted`,
--    and W4g asserts the LEADER's copy of it says the same after the failed
--    node is stopped.
select id, version, msg
  from public.sge_history
 where coalesce(target, '') = ''
   and msg like 'yt:%'
 order by id;

-- 4. the halt's own row. Beside the request row, the halt leaves a row of its
--    own with source `halt` (shipped, section 7). It is what a node holds
--    even when it never saw the failure itself.
select id, source, target, version, msg
  from public.sge_history
 where source = 'halt'
 order by id;

-- 5. the live view. On the node whose worker held the roll this reads
--    `halted ...`.
select value
  from json_to_recordset(yt_info('E'))
    as x(name text, module text, value text)
 where name = 'sge';

-- 6. how many nodes carry the new schema. In a serial roll this number is
--    KNOWN rather than arbitrary, and it is the number recovery is decided
--    from (shipped, section 5).
select count(*)
  from public.sge_history
 where version = '2.0' and msg = 'yt:done'
   and coalesce(target, '') <> '';
-- Run on every node and add up what each says about itself: a node's own
-- table holds that node's part only, so no single node can answer this for
-- the cluster. Report it as "3 of 6 nodes migrated, halted on <node> with
-- <reason>".

-- 7. recovery, which is chapter 14's and not this example's. Two moves,
--    shipped, section 8. RETRY, on the failed node:
--
--     update public.sge_history set msg = 'yt:pending', ok = false
--      where target = <that node's uuid> and version = '2.0';
--
--    A leader takes it up within 15 s, and at its end the halted rows say
--    yt:done - W4d and W4h. ABANDON, on every node holding rows of that
--    version:
--
--     update public.sge_history set msg = 'yt:abandoned', ok = false
--      where msg like 'yt:%' and version = '2.0';
--
--    then fix the migration and roll a LATER version. W15 asserts that an
--    abandoned version is finished by no leader and that a later version
--    still goes. Deleting the rows is no abandon - nodes that have the
--    version would disagree with those that do not, and a leader would
--    finish it - which is shipped (section 8) and asserted by nothing.
--
-- Never mark a row yt:done that did not apply. The history is the only record
-- of which nodes carry which schema, and a false entry is worse than the
-- failure it hides. Never clear a yt:failed row to unblock yourself: it is
-- blocking on purpose.

-- 8. for the case of a node that could not write its row at all (version
--    80.0), the set-back is on the OPERATOR's row rather than a node's,
--    because the node has none:
--
--     update public.sge_history set msg = 'yt:roll', ok = false
--      where id = <the operator's row id>;
--
--    W16c does that and asserts the roll then finishes on every node.
