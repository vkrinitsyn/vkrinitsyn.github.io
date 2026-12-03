-- The removal, done the way a removal has to be done: an explicit script. The
-- declaration cannot drop anything, under any option, and chapter 2.04 is
-- where that is established.
--
-- This script is the whole of the change as its author wrote it, and it is
-- half of the change as the directory needs it: the S file beside it still
-- names the table.

DROP TABLE IF EXISTS rt.audit;
