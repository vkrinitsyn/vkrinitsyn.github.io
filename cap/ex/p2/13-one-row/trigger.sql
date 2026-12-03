-- The trigger that wakes a node, as ytserv creates it.
--
-- This is the product's own SQL: ytserv/src/state/sge_worker.rs, trigger_sql(),
-- with its two parameters filled in - schema `public`, table `sge_history` -
-- and the message and channel constants of the same file substituted
-- (MSG_ROLL, MSG_PLAN, MSG_SNAPSHOT, MSG_DUMP, CHANNEL). Shipped. Nothing in
-- it was written for the book; the formatting is the format! template's.
--
-- Do NOT run this file. ytserv creates the function and the trigger itself,
-- in every database, once module M holds a row, and replaces them when it
-- must. It is here to be read.

CREATE OR REPLACE FUNCTION public.yt_sge_roll() RETURNS trigger LANGUAGE plpgsql AS $yt_sge$
BEGIN
	IF (NEW.msg = 'yt:roll' OR NEW.msg IN ('yt:plan', 'yt:snapshot', 'yt:dump')) AND coalesce(current_setting('sge.rolling', true), '') <> '1' THEN
		PERFORM pg_notify('yt_sge', NEW.id::text);
	END IF;
	RETURN NEW;
END
$yt_sge$;
DROP TRIGGER IF EXISTS yt_sge_roll ON public.sge_history;
CREATE TRIGGER yt_sge_roll AFTER INSERT ON public.sge_history FOR EACH ROW EXECUTE FUNCTION public.yt_sge_roll();

-- What to read out of it, line by line:
--
-- * AFTER INSERT ON ... FOR EACH ROW. It fires on a committed insert, not on
--   an update: a row set back by an operator is not a new roll, and is picked
--   up by the 5 s look instead.
-- * NEW.msg = 'yt:roll'. Only an operator's roll row, or one of the three
--   check rows, wakes anything. sge's own rows for its scripts never say
--   yt:roll, so a roll cannot fan out.
-- * current_setting('sge.rolling', true) <> '1'. A worker writing its own
--   rows sets sge.rolling, so its writes do not wake it again. The guard is
--   sge's, sge::dbm_yt::ROLLING_GUARD, and the test
--   the_trigger_wakes_for_an_operators_row_alone asserts the trigger text
--   contains it and that the constant says `sge.rolling`.
-- * pg_notify('yt_sge', NEW.id::text). The whole payload is the row's id. The
--   notification only saves time: each node also looks at its own rows every
--   5 s - TICK in sge_worker.rs - so a row written while its ytserv was down
--   is still found, and a notification sent while ytserv was away is not sent
--   again. Shipped, that comment is on the constant.
