-- The SAME FILE, edited after it ran. The edit is the deployment: the
-- checksum changed, so this body is installed on the next migration, at
-- whatever version the run is otherwise doing.

CREATE OR REPLACE FUNCTION tc.lane_of(p_id int) RETURNS varchar AS $$
BEGIN
    -- 1.1#TC-2: the second body, upper case now
    RETURN upper((select lane from tc.job where id = p_id));
END;
$$ LANGUAGE plpgsql;
