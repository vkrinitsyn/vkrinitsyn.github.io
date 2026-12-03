-- 15-version-check, steps 2 and 3 of 4: compare in SQL before the UPDATE,
-- then deploy with the test armed.
--
-- EVERYTHING IN THIS FILE IS THE DEPLOY'S OWN. rppd keeps
-- min_schema_version, schema_git_tag and required_version and reads none
-- of them: none of the three names is in either of the loader's column
-- lists (rppd/rppd/src/rd_fn.rs), and the row the loader builds has no
-- field for them. So there is no product ordering to inherit and no
-- product refusal to trigger - a deploy that wants the declaration
-- honoured writes the comparison itself, which is what this file is.
--
-- The ordering below is a port of sge's own rule, `semver_parse`
-- (sge/src/dbm_files.rs): no version is 0.0.0, a one-part version grows
-- `.0.0`, a two-part version grows `.0`, and anything else is parsed as
-- written. order.py in this directory runs the same rule and prints
-- where it disagrees with the text ordering a varchar(80) gives for
-- free. Copying a rule deliberately beats inheriting one by accident.
--
-- Inputs, set by the caller (gate.sh, or by hand):
--   :fn_id          the function being deployed
--   :cluster_lowest the LOWEST version any node has deployed, from step 1
--   :cluster_tag    the revision every node agrees on, from step 1,
--                   or the empty string when they do not agree
--   :code           the body, read from a file by \set
--   :level          the test level to arm
--
-- NOT RUN for the book: the authoring machine has no PostgreSQL, no
-- container runtime and no cluster. No output is shown in this file.

\set ON_ERROR_STOP on

-- -- step 2: the comparison, as one query -------------------------------
-- `want` is the row's declaration; `have` is what step 1 gathered. The
-- verdict names which half applied, so a refusal says why.
with grow(label, raw) as (
        select 'want', coalesce((select min_schema_version
                                   from rppd_function where id = :fn_id), '')
  union all
        select 'have', :'cluster_lowest'
),
expanded as (
    select label,
           raw,
           case
             when raw = '' then '0.0.0'
             when length(raw) - length(replace(raw, '.', '')) = 0
                  then raw || '.0.0'
             when length(raw) - length(replace(raw, '.', '')) = 1
                  then raw || '.0'
             else raw
           end as grown
      from grow
),
split as (
    select label,
           raw,
           grown,
           split_part(split_part(split_part(grown, '+', 1), '-', 1), '.', 1) as a,
           split_part(split_part(split_part(grown, '+', 1), '-', 1), '.', 2) as b,
           split_part(split_part(split_part(grown, '+', 1), '-', 1), '.', 3) as c,
           -- a pre-release is BELOW the same three numbers with none
           nullif(split_part(split_part(grown, '+', 1), '-', 2), '') as pre
      from expanded
),
keyed as (
    select label,
           raw,
           grown,
           pre,
           -- a part that is not a number is not a version, and sge errors
           -- rather than guessing: say so instead of comparing nonsense
           case when a ~ '^[0-9]+$' and b ~ '^[0-9]+$' and c ~ '^[0-9]+$'
                then array[a::int, b::int, c::int,
                           case when pre is null then 1 else 0 end]
           end as k
      from split
),
sides as (
    select max(k) filter (where label = 'want') as want_k,
           max(raw) filter (where label = 'want') as want_v,
           max(k) filter (where label = 'have') as have_k,
           max(raw) filter (where label = 'have') as have_v
      from keyed
)
select f.id,
       f.required_version,
       s.want_v                       as min_schema_version,
       s.have_v                       as cluster_lowest,
       f.schema_git_tag               as wants_tag,
       nullif(:'cluster_tag', '')     as cluster_tag,
       case
         when f.required_version is null                      then 'install'
         when f.required_version not in ('V', 'R', 'B')
              then 'refuse: required_version is not V, R, B or NULL'
         when f.required_version in ('V', 'B') and s.want_k is null
              then 'refuse: min_schema_version is not a version'
         when f.required_version in ('V', 'B') and s.have_k is null
              then 'refuse: the cluster lowest is not a version'
         when f.required_version in ('V', 'B') and s.have_k < s.want_k
              then 'refuse: V - the cluster is below ' || s.want_v
         when f.required_version in ('R', 'B')
              and coalesce(nullif(:'cluster_tag', ''), '') = ''
              then 'refuse: R - the nodes do not share one revision'
         when f.required_version in ('R', 'B')
              and coalesce(f.schema_git_tag, '') <> :'cluster_tag'
              then 'refuse: R - the nodes ran ' || :'cluster_tag'
         else 'install'
       end                            as verdict
  from rppd_function f, sides s
 where f.id = :fn_id;

-- -- step 3: the UPDATE, and only where the comparison passed -----------
-- The documented deploy statement is `update rppd_function set code =
-- :'code', test_level = 1, test_timestamp = null where id = 12`
-- (rppd/README.md). The WHERE below is the same statement with the
-- comparison added to it, so a refusal is zero rows updated rather than
-- a message nobody reads. `test_timestamp = null` with `test_level` set
-- is what makes the master run the code's test(level) on this deploy -
-- and nothing more than run it: the stamp is written whatever the
-- outcome (rppd/rppd/src/rd_test.rs), so the log row below is the only
-- place the result lives.
--
-- Note what this gate is NOT. It is one UPDATE on one node. Where
-- rppd_function replicates, this lands on every node at commit,
-- including nodes the roll has not reached; where it does not - and both
-- public cluster checks say it is a plain local table there - it is one
-- UPDATE per node in whatever order the operator issues them. The
-- comparison is against the cluster's LOWEST node for exactly that
-- reason.

begin;

update rppd_function
   set code           = :'code',
       checksum       = encode(sha256(:'code'::bytea), 'hex'),
       test_level     = :level,
       test_timestamp = null
 where id = :fn_id
   and (required_version is null
        or (required_version in ('V', 'B')
            and min_schema_version is not null
            and :'cluster_lowest' <> ''
            -- the same ordering as the verdict above, inline
            and (string_to_array(
                   split_part(case
                     when length(:'cluster_lowest')
                          - length(replace(:'cluster_lowest', '.', '')) = 0
                          then :'cluster_lowest' || '.0.0'
                     when length(:'cluster_lowest')
                          - length(replace(:'cluster_lowest', '.', '')) = 1
                          then :'cluster_lowest' || '.0'
                     else :'cluster_lowest' end, '-', 1), '.')::int[]
                 >= string_to_array(
                   split_part(case
                     when length(min_schema_version)
                          - length(replace(min_schema_version, '.', '')) = 0
                          then min_schema_version || '.0.0'
                     when length(min_schema_version)
                          - length(replace(min_schema_version, '.', '')) = 1
                          then min_schema_version || '.0'
                     else min_schema_version end, '-', 1), '.')::int[]))
        or (required_version = 'R'
            and schema_git_tag is not null
            and schema_git_tag = :'cluster_tag'));

-- zero rows is the refusal. Read it before committing.
select 'rows updated: ' || (select count(*)
                              from rppd_function
                             where id = :fn_id
                               and test_timestamp is null) as armed;

commit;

-- -- step 3b: read the result, which nothing else reads -----------------
-- A deploy-triggered test is run on the master, and rppd writes
-- test_timestamp after updating the log row with NO reference to the
-- outcome. The function stays loaded and the next event runs its body.
-- So treating the deploy as done means reading this row, and deciding
-- here: a non-null error_msg is a mismatch the product will not act on.
select took_ms, output, error_msg
  from rppd_function_log
 where fn_id = :fn_id
   and test_level is not null
 order by id desc
 limit 1;

-- and the stamp, which says the test ran and nothing about how it went
select test_level, test_timestamp, error
  from rppd_function
 where id = :fn_id;

-- -- step 4: the boundary, which is a GRANT and not a procedure ---------
-- Whoever may write rppd_function decides which code runs and which
-- secrets it may open; rppd's own column descriptions state that as the
-- boundary rather than as advice. Everything above is one role's SQL, so
-- the gate is only as good as who holds that role.
select grantee, privilege_type
  from information_schema.role_table_grants
 where table_name = 'rppd_function'
 order by grantee, privilege_type;
