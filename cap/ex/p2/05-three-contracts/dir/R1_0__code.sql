-- R: re-runnable. Runs again whenever this file's checksum changes, and that
-- is the only thing that makes it run. The history row records the overwrite
-- and not the body, so the version below is the only place the body says
-- which code is installed.

CREATE OR REPLACE FUNCTION tc.lane_of(p_id int) RETURNS varchar AS $$
BEGIN
    -- 1.0#TC-1: the first body
    RETURN (select lane from tc.job where id = p_id);
END;
$$ LANGUAGE plpgsql;
