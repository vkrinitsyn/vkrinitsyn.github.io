-- 15-how-far-behind/write.sql - n transactions of a chosen size.
--
-- Illustrative: needs a cluster.
--
-- Two knobs, and they are the whole argument of this example:
--
--   rounds   how many TRANSACTIONS, which is how many subterms
--   blocks   how much DATA each one carries, in 32-byte blocks
--
-- The missing-subterm count a lagging node reports is a function of the
-- first and says nothing at all about the second. Run this twice with the
-- same `rounds` and a thousandfold difference in `blocks`, and the position
-- gap is identical both times while the bytes to be moved are not.
--
-- One transaction per row, via \gexec: each generated statement is sent as
-- its own simple query, so it is its own transaction and its own subterm. A
-- DO block loop would be one transaction and one subterm, which is the
-- opposite of what is wanted here.
--
-- The payload is random hex and not `repeat('x', n)`, which matters more
-- than it looks: a megabyte of one repeated character compresses to almost
-- nothing, so TOAST would store a few hundred bytes and every size column
-- below would be measuring compressibility instead of volume. 32 bytes of
-- md5 output per block is incompressible enough to measure.
--
-- Run: psql -f write.sql -v origin=node-a -v phase=before \
--                        -v rounds=100 -v blocks=1 -v base=0

\set ON_ERROR_STOP on
\if :{?origin} \else \echo 'STOP: -v origin=...' \quit \endif
\if :{?phase}  \else \echo 'STOP: -v phase=...'  \quit \endif
\if :{?rounds} \else \echo 'STOP: -v rounds=...' \quit \endif
\if :{?blocks} \else \echo 'STOP: -v blocks=...' \quit \endif
\if :{?base}   \else \set base 0 \endif

\echo ''
\echo '-- :rounds transaction(s) of :blocks block(s) as :origin, phase :phase'

select format(
         'insert into gap_rows (origin, seq, phase, payload)'
         || ' values (%L, %s, %L,'
         || ' (select string_agg(md5(random()::text), '''')'
         || '    from generate_series(1, %s)));',
         :'origin', :base + g, :'phase', :blocks)
  from generate_series(1, :rounds) as g;
\gexec

-- What this node now holds of what it just wrote. The same query on a node
-- that was not party to it returns no row at all.
select phase,
       count(*)                                              as rows_written,
       sum(octet_length(payload))                            as payload_bytes,
       pg_size_pretty(sum(octet_length(payload))::bigint)     as payload_pretty,
       pg_size_pretty(avg(octet_length(payload))::bigint)     as per_transaction
  from gap_rows
 where origin = :'origin' and phase = :'phase'
 group by 1;
